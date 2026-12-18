-- ============================================================================
-- Lady's Spa — appointment email notification events
-- Migration: 20261218000100_email_notifications.sql
-- ============================================================================
-- Adds:
--   * appointments.cancelled_by ('customer' | 'admin') so the database can tell
--     who cancelled and choose the right email.
--   * email_events queue/audit table (one row per appointment + event type).
--   * Trigger that snapshots the appointment into email_events on the five
--     lifecycle transitions. Delivery is done by the Edge Function
--     `send-appointment-email` (see supabase/functions/).
--   * Updated cancel_appointment RPC marking cancelled_by = 'customer'.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 1. Appointment cancellation actor
-- ---------------------------------------------------------------------------
alter table public.appointments
  add column if not exists cancelled_by text;

do $$ begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'appointments_cancelled_by_check'
      and conrelid = 'public.appointments'::regclass
  ) then
    alter table public.appointments
      add constraint appointments_cancelled_by_check
      check (cancelled_by is null or cancelled_by in ('customer', 'admin'));
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 2. Email events queue / audit log
-- ---------------------------------------------------------------------------
create table if not exists public.email_events (
  id uuid primary key default gen_random_uuid(),
  appointment_id uuid not null references public.appointments(id) on delete cascade,
  event_type text not null check (event_type in (
    'created',
    'confirmed',
    'cancelled_by_admin',
    'cancelled_by_customer',
    'no_show'
  )),
  recipient_email text not null check (char_length(recipient_email) <= 254),
  status text not null default 'pending' check (status in ('pending', 'sent', 'failed', 'skipped')),
  attempts int not null default 0 check (attempts >= 0),
  provider_message_id text,
  last_error text,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  sent_at timestamptz,
  unique (appointment_id, event_type)
);

create index if not exists email_events_status_created_idx
  on public.email_events (status, created_at);
create index if not exists email_events_appointment_idx
  on public.email_events (appointment_id);

alter table public.email_events enable row level security;

drop policy if exists "email_events_admin_read" on public.email_events;
create policy "email_events_admin_read" on public.email_events
  for select to authenticated
  using (public.is_admin());

revoke all on public.email_events from anon, authenticated;
grant select on public.email_events to authenticated; -- rows limited to admins by RLS

-- ---------------------------------------------------------------------------
-- 3. Enqueue trigger on appointment lifecycle changes
-- ---------------------------------------------------------------------------
create or replace function public.enqueue_appointment_email_event()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_event text;
  v_email text := nullif(btrim(lower(coalesce(new.customer_email, ''))), '');
  v_payload jsonb;
begin
  -- Only send when the customer actually registered a valid email.
  if v_email is null
     or char_length(v_email) > 254
     or v_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.status = 'pending'::public.appointment_status then
      v_event := 'created';
    end if;
  elsif tg_op = 'UPDATE' then
    if new.status is distinct from old.status then
      if new.status = 'confirmed'::public.appointment_status then
        v_event := 'confirmed';
      elsif new.status = 'cancelled'::public.appointment_status then
        if new.cancelled_by = 'customer' then
          v_event := 'cancelled_by_customer';
        else
          v_event := 'cancelled_by_admin';
        end if;
      elsif new.status = 'no_show'::public.appointment_status then
        v_event := 'no_show';
      end if;
    end if;
  end if;

  if v_event is null then
    return new;
  end if;

  -- Snapshot at event time so later edits cannot change an already-queued email.
  v_payload := jsonb_build_object(
    'event_type', v_event,
    'appointment_id', new.id,
    'customer_name', new.customer_name,
    'customer_email', v_email,
    'customer_phone', new.customer_phone,
    'service_name', (select s.name from public.services s where s.id = new.service_id),
    'service_duration_min', (select s.duration_min from public.services s where s.id = new.service_id),
    'service_price_cop', (select s.price_cop from public.services s where s.id = new.service_id),
    'appointment_date', to_char(new.appointment_date, 'YYYY-MM-DD'),
    'start_time', to_char(new.start_time, 'HH24:MI'),
    'end_time', to_char(new.end_time, 'HH24:MI'),
    'notes', coalesce(new.notes, ''),
    'recommendation_key', new.recommendation_key,
    'source', new.source,
    'status', new.status::text,
    'cancelled_by', new.cancelled_by
  );

  -- One notification per (appointment, event type); retries reuse the same row.
  insert into public.email_events (appointment_id, event_type, recipient_email, payload)
  values (new.id, v_event, v_email, v_payload)
  on conflict (appointment_id, event_type) do nothing;

  return new;
end;
$$;

drop trigger if exists appointments_enqueue_email_events on public.appointments;
create trigger appointments_enqueue_email_events
  after insert or update on public.appointments
  for each row execute function public.enqueue_appointment_email_event();

revoke all on function public.enqueue_appointment_email_event() from public;

-- ---------------------------------------------------------------------------
-- 4. cancel_appointment: mark who cancelled (customer)
-- ---------------------------------------------------------------------------
create or replace function public.cancel_appointment(p_id uuid, p_phone text)
returns jsonb
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_phone text := regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
  v_now timestamp := (now() at time zone 'America/Bogota');
  v_appt public.appointments%rowtype;
  v_result jsonb;
begin
  select * into v_appt
  from public.appointments a
  where a.id = p_id and a.customer_phone = v_phone
  for update;

  if not found then
    raise exception 'No encontramos una cita con esos datos.' using errcode = 'P0001';
  end if;

  if v_appt.status not in ('pending'::public.appointment_status, 'confirmed'::public.appointment_status) then
    raise exception 'Esta cita ya no se puede cancelar.' using errcode = 'P0001';
  end if;

  if (v_appt.appointment_date + v_appt.start_time) <= v_now + interval '2 hours' then
    raise exception 'Solo puedes cancelar con al menos 2 horas de anticipación. Escríbenos por WhatsApp.' using errcode = 'P0001';
  end if;

  update public.appointments
  set status = 'cancelled'::public.appointment_status,
      cancelled_by = 'customer',
      updated_at = now()
  where id = p_id;

  select jsonb_build_object(
    'id', a.id,
    'service_id', a.service_id,
    'appointment_date', to_char(a.appointment_date, 'YYYY-MM-DD'),
    'start_time', to_char(a.start_time, 'HH24:MI'),
    'end_time', to_char(a.end_time, 'HH24:MI'),
    'status', a.status,
    'cancelled_by', a.cancelled_by,
    'customer_name', a.customer_name,
    'customer_phone', a.customer_phone,
    'customer_email', a.customer_email,
    'notes', a.notes,
    'source', a.source,
    'recommendation_key', a.recommendation_key,
    'created_at', a.created_at,
    'can_cancel', false,
    'service', jsonb_build_object(
      'id', s.id, 'slug', s.slug, 'name', s.name, 'category', s.category,
      'duration_min', s.duration_min, 'price_cop', s.price_cop, 'icon', s.icon
    ),
    'references', '[]'::jsonb
  )
  into v_result
  from public.appointments a
  join public.services s on s.id = a.service_id
  where a.id = p_id;

  return v_result;
end;
$$;

revoke all on function public.cancel_appointment(uuid, text) from public;
grant execute on function public.cancel_appointment(uuid, text) to anon, authenticated;
