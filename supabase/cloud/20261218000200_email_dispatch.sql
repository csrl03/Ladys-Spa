-- ============================================================================
-- Lady's Spa — live cloud dispatch for email_events (project-specific)
-- File: supabase/cloud/20261218000200_email_dispatch.sql
-- ============================================================================
-- NOT a portable migration: it contains this project's public URL and
-- publishable (client-safe) key. Apply it AFTER the schema migration and AFTER
-- deploying the `send-appointment-email` Edge Function (with JWT verification
-- disabled in supabase/config.toml, or adjust the Authorization header).
--
-- What it does: every new email_events row triggers an asynchronous pg_net
-- POST to the Edge Function with { "event_id": "<uuid>" }. The Edge Function
-- re-reads the event with the service role, renders the email and calls the
-- configured provider. The UUID is not exposed publicly and the function is
-- idempotent (events already sent are skipped).
-- ============================================================================

create extension if not exists pg_net with schema extensions;

create or replace function public.dispatch_email_event()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_url text := 'https://fomwqnaoegjspigbqxys.supabase.co/functions/v1/send-appointment-email';
  v_key text := 'sb_publishable_3PI8jQ3KKeNRn7ypfH_m4Q_P4jB1Zvu';
begin
  begin
    perform net.http_post(
      url := v_url,
      body := jsonb_build_object('event_id', new.id),
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'apikey', v_key,
        'Authorization', 'Bearer ' || v_key
      ),
      timeout_milliseconds := 5000
    );
  exception when others then
    -- Never roll back the appointment because a notification could not be queued.
    -- The event remains 'pending' for a manual/retry dispatch.
    raise warning 'dispatch_email_event failed for %: %', new.id, sqlerrm;
  end;
  return new;
end;
$$;

revoke all on function public.dispatch_email_event() from public;

drop trigger if exists email_events_dispatch on public.email_events;
create trigger email_events_dispatch
  after insert on public.email_events
  for each row execute function public.dispatch_email_event();
