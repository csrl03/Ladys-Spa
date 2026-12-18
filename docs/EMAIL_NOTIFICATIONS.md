# Email Notifications — Lady's Spa

Five automatic emails keep the client informed while an appointment moves
through its lifecycle. Emails are sent **only when the customer entered an
email address** in the booking form. The whole pipeline lives in the shared
Supabase backend, so bookings made from the web and the Android app behave the
same.

## 1. Events

| # | `event_type` | Trigger in `appointments` | Email intent |
|---|---|---|---|
| 1 | `created` | `INSERT` with `status = 'pending'` | "Tu cita fue creada con éxito"; explains it is awaiting Lady's Spa confirmation. |
| 2 | `confirmed` | `UPDATE` → `status = 'confirmed'` (admin, web or app) | "Tu cita está confirmada por Lady's Spa". |
| 3 | `cancelled_by_admin` | `UPDATE` → `status = 'cancelled'` with `cancelled_by = 'admin'` (or unknown/null for backward compatibility) | "Tu cita fue cancelada por Lady's Spa"; apologies and rebook CTA. |
| 4 | `cancelled_by_customer` | `UPDATE` → `status = 'cancelled'` with `cancelled_by = 'customer'` (set by `cancel_appointment` RPC) | "Cancelaste tu cita"; confirms the slot was released. |
| 5 | `no_show` | `UPDATE` → `status = 'no_show'` (admin marks no-show) | "Registramos que no pudiste asistir"; invites to rebook or write on WhatsApp. |

No email is sent when there is no email or the stored email is invalid. Other
transitions (`completed`, re-opening a cancelled appointment to `pending`) do
not generate emails. Each `(appointment_id, event_type)` is queued at most once,
so repeated status toggling never spams the client.

## 2. Architecture

```text
Web admin / Android admin ──update status + cancelled_by──┐
Client cancel RPC ──status='cancelled', cancelled_by='customer'──┤
Guest booking RPC ──insert pending──┐                        │
                                    ▼                        ▼
                             public.appointments (trigger)
                                    │ after insert/update
                                    ▼
                     public.email_events (snapshot + queue)
                     unique (appointment_id, event_type)
                                    │ after insert
                                    ▼
              public.dispatch_email_event()  [pg_net async POST]
                     { "event_id": "<uuid>" }
                                    ▼
            Edge Function send-appointment-email (Deno)
              ├─ reads email_events with service role
              ├─ renders branded HTML + plain text (es-CO)
              ├─ sends via Resend or Brevo
              └─ marks sent / failed / skipped + attempts + error
```

Files:

- `supabase/migrations/20261218000100_email_notifications.sql` — `cancelled_by`
  column + constraint, `email_events` table/RLS, enqueue trigger, updated
  `cancel_appointment` RPC.
- `supabase/cloud/20261218000200_email_dispatch.sql` — project-specific pg_net
  dispatch trigger (public project URL + publishable key; apply after deploying
  the function).
- `supabase/functions/send-appointment-email/index.ts` — the Edge Function
  (rendering, providers, idempotency, status updates, health GET).
- `supabase/functions/tests/email_function.test.mjs` — offline tests: template
  content for all 5 events, escaping, Resend/Brevo payloads, retries, idempotency,
  auth/validation (134 checks).

## 3. Roles in cancellation

| Action | Code path | `cancelled_by` |
|---|---|---|
| Client cancels in "Mis citas" (web or Flutter) | `cancel_appointment` RPC | `'customer'` |
| Admin cancels in web panel | `SupabaseBackend.adminUpdateStatus` sends `cancelled_by: 'admin'` | `'admin'` |
| Admin cancels in Flutter app | `adminUpdateStatus` sends `'cancelled_by': 'admin'` | `'admin'` |
| Older client that does not send `cancelled_by` | DB trigger treats null as admin cancellation | enqueues `cancelled_by_admin` |

Any non-cancelled status clears `cancelled_by` to `null`.

## 4. Edge Function configuration (secrets)

Set secrets with the Supabase CLI (or Dashboard → Edge Functions → Secrets).
Secrets are stored by Supabase, never in the repository.

| Secret | Required | Notes |
|---|---|---|
| `EMAIL_PROVIDER` | optional | `brevo` or `resend`; auto-detected from which API key exists (defaults to `resend`). |
| `BREVO_API_KEY` or `RESEND_API_KEY` (or generic `EMAIL_API_KEY`) | **yes** | Provider API key. |
| `EMAIL_FROM` | **yes** for real delivery | e.g. `Lady's Spa <reservas@tudominio.com>`. Resend requires a verified domain; Brevo requires a verified sender email. |
| `EMAIL_REPLY_TO` | recommended | Real inbox for replies (defaults to the sender email). |
| `APP_URL` | optional | Defaults to `https://ladys-spa.vercel.app`. |
| `WHATSAPP_NUMBER` | optional | Defaults to `573001234567` (replace with the real number). |
| `EMAIL_API_URL` | optional | Override provider endpoint (tests/proxy). |
| `EMAIL_WEBHOOK_SECRET` | optional | If set, requests must include `x-webhook-secret`; the dispatch trigger would need the matching header. |

Deploy (from repo root, CLI ≥ 2.0; we used 3.7.0):

```powershell
$env:SUPABASE_ACCESS_TOKEN = '<personal-access-token>'   # never commit this
npx supabase functions deploy send-appointment-email `
  --remote=fomwqnaoegjspigbqxys --use-api --no-verify-jwt --yes

npx supabase secrets set `
  --remote=fomwqnaoegjspigbqxys `
  EMAIL_PROVIDER=brevo `
  BREVO_API_KEY='xkeysib-...' `
  EMAIL_FROM="Lady's Spa <tu-correo-verificado@example.com>" `
  EMAIL_REPLY_TO='tu-correo@example.com' `
  APP_URL='https://ladys-spa.vercel.app' `
  WHATSAPP_NUMBER='573001234567'
```

`--no-verify-jwt` is used because the database dispatch sends the public
`sb_publishable_…` key (not a legacy JWT) and the function only accepts a random
event UUID, is idempotent and returns no personal data. If you prefer a shared
secret, set `EMAIL_WEBHOOK_SECRET` and add the same `x-webhook-secret` header to
`public.dispatch_email_event()` in `supabase/cloud/20261218000200_email_dispatch.sql`.

### Provider notes

- **Brevo** (used live; recommended when there is no own domain): create a free
  account, verify a sender email in *Senders & IP → Senders* (a verification
  code is emailed to that address), create an API key (`xkeysib-…`), and use that
  verified address in `EMAIL_FROM`. Free tier: 300 email credits. **Important:**
  in *Security → Authorised IPs*, API-key IP blocking must be **off** (as of
  2026-12-18 it is off on the live account) because Supabase Edge Functions use
  dynamic egress IPs; if it is re-enabled, provider calls fail with HTTP 401
  ("unrecognised IP address"). The statistics API is limited to 2 requests/second.
  Also, if `EMAIL_PROVIDER` is omitted the function auto-detects the provider
  from the secret names; `EMAIL_PROVIDER=brevo` is set explicitly on the live project.
- **Resend**: create an API key (`re_…`) and verify a domain (DNS records). For
  a quick test without a domain, `onboarding@resend.dev` only delivers to the
  Resend account owner's email; it cannot email arbitrary clients.
- Both providers return a message id stored in `email_events.provider_message_id`.

## 5. Delivery lifecycle & retries

- Trigger writes one `email_events` row with `status='pending'` and a snapshot of
  the appointment (service, date, times, price, notes, customer name/phone,
  actor). Snapshot means later edits do not change a queued email.
- `dispatch_email_event` calls the Edge Function asynchronously through pg_net.
  If queuing fails, the appointment transaction still succeeds and the row stays
  `pending`.
- The function sets `status='sent'`, `attempts`, `provider_message_id`, `sent_at`;
  on failure it sets `status='failed'`, `attempts`, `last_error` and returns
  HTTP 502. Recipient invalid → `skipped`.
- Already-sent events are never re-sent; a failed or pending event can be retried
  by invoking the function again with its `event_id`:
  ```powershell
  curl.exe -X POST "https://fomwqnaoegjspigbqxys.supabase.co/functions/v1/send-appointment-email" `
    -H "Content-Type: application/json" -H "apikey: sb_publishable_3PI8jQ3KKeNRn7ypfH_m4Q_P4jB1Zvu" `
    -d '{"event_id":"<EMAIL_EVENT_UUID>"}'
  ```
- Health check: `GET /functions/v1/send-appointment-email` with the publishable
  key returns `{ ok, service, provider, configured }`.

Monitoring SQL (SQL Editor):

```sql
-- recent notification activity
select created_at, event_type, recipient_email, status, attempts,
       provider_message_id, left(last_error, 120) as error, sent_at
from public.email_events order by created_at desc limit 50;

-- retryable events
select id, appointment_id, event_type, attempts, left(last_error, 160)
from public.email_events where status in ('pending', 'failed') order by created_at;
```

## 6. Security & privacy

- `email_events` has RLS; only `is_admin()` authenticated users can `SELECT`.
  `anon`/clients cannot read or insert; the Edge Function uses the service role.
- `cancelled_by` is constrained to `customer`/`admin`/null.
- HTML output escapes all dynamic fields (names, service, notes) — covered by
  tests with `<script>` / `<img onerror>` payloads.
- Emails include only the data needed for the appointment; no passwords/tokens.
- Admin-only logs may contain customer email/phone and provider errors; treat
  accordingly and prune old rows if desired.
- The provider API key lives only in Supabase function secrets.

## 7. Status (2026-12-18)

| Item | State |
|---|---|
| Migration applied on live project (`cancelled_by`, `email_events`, triggers, RPC) | **Done** |
| pg_net enabled + dispatch trigger applied | **Done** |
| Edge Function deployed (`--no-verify-jwt --use-api`) | **Done**; health returns `{ ok:true, provider:"brevo", configured:true }` |
| Web/Android admin send `cancelled_by='admin'`; client cancel RPC sets `'customer'`; confirmation UI mentions email notices | **Done** |
| Offline verification | SQL **101/101** (includes email checks), Edge Function **134/134** |
| Live pipeline check (booking → event → pg_net → function) | **Passed** (first run before provider key: event reached function and was marked `failed` with `Proveedor de correo sin configurar…`, `attempts=1`; test booking/event deleted) |
| Provider secrets configured | **Done** (Brevo verified sender active; secrets set via Supabase CLI: `EMAIL_PROVIDER=brevo`, `BREVO_API_KEY`, `EMAIL_FROM`, `EMAIL_REPLY_TO`, `APP_URL`; values only in Supabase, not in repo) |
| Real email delivery (all 5 events, Brevo) | **Passed 2026-12-18**: live QA appointment through `created → confirmed → cancelled_by_customer → cancelled_by_admin → no_show` produced 5 `email_events` rows with `status='sent'`, `attempts=1`, provider message ids and `last_error=null`; Brevo logged `requests` + `delivered` for every message (`docs/evidence/email-delivery-live.txt`). QA appointment/events deleted afterwards. |
