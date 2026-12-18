# Supabase — Lady's Spa backend

Everything the web app and the Android app need lives in one Supabase project:
PostgreSQL schema, RLS, booking/availability RPCs, a private storage bucket,
auth-based admin access and realtime invalidation.

## Files

| File | Purpose |
|---|---|
| `migrations/20261217000100_init.sql` | Full schema, enums, triggers, RPCs, RLS, grants, storage bucket/policies, realtime publication. |
| `migrations/20261218000100_email_notifications.sql` | `cancelled_by` column, `email_events` queue/audit table, enqueue trigger for the 5 lifecycle emails, updated `cancel_appointment` RPC (`cancelled_by='customer'`). |
| `seed.sql` | 7 services and the business hours (Mon–Fri 8h split + Sat 5h, Sun closed). Idempotent. |
| `cloud/20261218000200_email_dispatch.sql` | Live-project pg_net trigger posting `{event_id}` to the `send-appointment-email` Edge Function. |
| `functions/send-appointment-email/index.ts` | Deno Edge Function: renders 5 Spanish HTML/text emails and sends via Resend or Brevo; idempotent, logs attempts/errors. |
| `functions/tests/email_function.test.mjs` | 134 offline checks for templates, escaping, providers, retries, auth and handler flow. |
| `tests/00_local_stubs.sql` | **Local verification only** — stubs for Supabase roles/auth/storage/publication. Never run on a real project. |
| `tests/verify_local.py` | Optional automated SQL verification against a local PostgreSQL (101 checks). |

## Current cloud state (2026-12-18)

- Project ref `fomwqnaoegjspigbqxys` (`https://fomwqnaoegjspigbqxys.supabase.co`).
- `migrations/20261217000100_init.sql`, `migrations/20261218000100_email_notifications.sql`
  and `seed.sql` applied through the SQL Editor. REST check: 7 services, 11
  business-hour rows, `get_availability` for `semipermanente` returns 12 slots
  on a future weekday. `pg_net` enabled and `email_events_dispatch` trigger
  applied from `cloud/20261218000200_email_dispatch.sql`.
- Edge Function `send-appointment-email` deployed with `--no-verify-jwt --use-api`;
  health GET returns `{ ok: true, provider: "brevo", configured: true }`.
  Brevo secrets are set in Supabase (`EMAIL_PROVIDER=brevo`, API key, verified
  sender, reply-to, app URL); API-key IP blocking is disabled because Edge
  Function egress IPs are dynamic. A live QA appointment produced 5 `sent`
  events (`created`, `confirmed`, `cancelled_by_customer`, `cancelled_by_admin`,
  `no_show`) and Brevo logged `requests` + `delivered` for all five; QA data was
  deleted. See `docs/EMAIL_NOTIFICATIONS.md` and
  `docs/evidence/email-delivery-live.txt`.
- Admin account `admin@ladysspa.com` created, email confirmed and promoted to
  `profiles.role='admin'` (password delivered separately; change it after first
  login).
- Private bucket `appointment-references` in use by production; realtime
  publication and RLS were exercised by the live smoke test (booking +
  reference upload, admin signed URL, confirm, cancel). Test row and object
  removed after the check — see `docs/evidence/cloud-smoke.txt`.

## Apply to a new Supabase project

1. Create the project at https://supabase.com/dashboard (save the database
   password). Wait until it is healthy.
2. Open **SQL Editor** and run, in order:
   1. `migrations/20261217000100_init.sql`
   2. `seed.sql`
   Both are safe to re-run (idempotent guards). If you prefer the CLI:
   `supabase link --project-ref <ref>` then `supabase db push` (seed with
   `psql "$DATABASE_URL" -f supabase/seed.sql` or paste it in the SQL Editor).
3. Create the administrator:
   - **Authentication → Users → Add user** with email + password (enable
     “Auto Confirm User”).
   - Copy the user UUID and run:
     ```sql
     update public.profiles
     set role = 'admin', full_name = 'Administradora Lady''s Spa'
     where id = '<USER_UUID>';
     ```
   - Optionally insert the profile explicitly if the trigger did not run.
4. Verify the essentials in SQL Editor:
   ```sql
   -- 11 rows expected
   select * from public.business_hours order by weekday, start_time;
   -- Bucket should be private with 5 MB / jpeg,png,webp limits
   select id, public, file_size_limit, allowed_mime_types
   from storage.buckets where id = 'appointment-references';
   -- RPC works for a future weekday
   select * from public.get_availability(
     (now() at time zone 'America/Bogota')::date + 7,
     (select id from public.services where slug = 'semipermanente')
   );
   ```
5. Confirm realtime: **Database → Publications → `supabase_realtime`** should
   include `calendar_occupancy` and `schedule_blocks`. The migration adds them
   inside a safe `DO` block.
6. Configure the clients with the project URL and **anon** key
   (`Project Settings → API`). Never expose the `service_role` key.

## Security model (implemented and locally verified)

- RLS enabled on all eight tables. `anon` reads catalog, hours, blocks and the
  PII-free `calendar_occupancy`; no direct writes to appointments.
- Booking only through `create_appointment`: validates service, date range
  (today … +60 days), 1h lead time, 30-min alignment, business hours, name,
  phone, email, notes, reference paths; serializes per date with
  `pg_advisory_xact_lock`; re-checks overlaps; inserts appointment + references
  atomically. The GiST exclusion constraint `appointments_no_overlap`
  (partial on `pending`/`confirmed`) is the final guarantee.
- `lookup_appointments` / `cancel_appointment` work with the normalized phone;
  cancellation requires ≥ 2h notice; lookup never returns storage paths.
- Admin privileges come from `profiles.role = 'admin'` and `public.is_admin()`;
  role changes from the API are blocked by a trigger.
- Storage: bucket `appointment-references` is private; uploads limited to
  `references/%`, 5 MB, JPEG/PNG/WebP; reads/deletes only for admins.
- `quiz_submissions` insert only through `save_quiz_submission`, readable only
  by admins.

### Operational notes

- **Orphan uploads:** clients upload references before calling the booking RPC.
  If the RPC fails, unlinked objects remain under `references/`. Add a scheduled
  cleanup (e.g. `pg_cron` or Edge Function) removing objects older than 24h with
  no row in `appointment_references`.
- **Rate limiting:** Supabase Auth/PostgREST built-in limits apply. For a public
  launch add edge rate limiting (Cloudflare/Vercel) or turnstile on the booking
  endpoint; `lookup_appointments` relies on the phone being the secret.
- **Backups:** enable Point-in-Time Recovery if available on the plan; take a
  manual backup before schema changes.
- **Free tier:** projects pause after a week of inactivity; open the dashboard
  or hit an endpoint before a demo.
- **Migrations:** append new timestamped files; do not edit an applied migration
  that already ran on a shared project.

## Local verification (optional)

We ran the migration against a throwaway local PostgreSQL 18 cluster that
mimics Supabase's roles/auth/storage/publication:

```powershell
# one-time throwaway cluster (example port 55432)
& "C:\Program Files\PostgreSQL\18\bin\initdb.exe" -D "$env:TEMP\pgdata_ladys" -U postgres --auth=trust
& "C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe" -D "$env:TEMP\pgdata_ladys" -o "-p 55432" start
python supabase/tests/verify_local.py --port 55432
```

Last run: **101 checks passed, 0 failed** (covers seed, availability, 10+
validation rejects, booking, double-booking, occupancy, RLS for anon/customer/
admin, role-escalation block, blocks, lookup, cancel, quiz submissions, storage
policies, realtime publication, `cancelled_by` constraint, all five email
enqueue transitions, snapshot contents, no-email skip, idempotent duplicates
and `email_events` admin-only RLS). The script runs inside a transaction and
rolls back, so it leaves no data behind.

Edge Function offline tests: `node supabase/functions/tests/email_function.test.mjs`
→ **134 checks passed** (templates for the 5 emails, HTML escaping,
Resend/Brevo request payloads, handler success/idempotency/401/400/404/502/
retry/skip paths).
