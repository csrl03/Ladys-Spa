# API Contract & Data Dictionary — Lady's Spa

This document is the contract shared by the web app, the Flutter app and the
Supabase project. Snake_case is used in SQL/JSON; front ends map to camelCase.

## 1. Enumerations

- `appointment_status`: `pending`, `confirmed`, `completed`, `cancelled`, `no_show`
- `appointment_source`: `web`, `android`, `admin`
- `service_category`: `manos`, `pies`, `combo`, `cejas`
- `user_role`: `customer`, `admin`

## 2. Tables

### services
`id uuid pk`, `slug text unique`, `name text`, `description text`,
`category text`, `duration_min int (15..480)`, `price_cop int (>=0)`,
`icon text`, `is_active bool default true`, `sort_order int`, `created_at timestamptz`.

Seed (7): `manicura-spa` (45 min, $35.000), `semipermanente` (75, $65.000),
`acrilicas` (120, $95.000), `pedicura-spa` (60, $50.000), `pedicura-semi` (75, $65.000),
`combo-manos-pies` (150, $110.000), `cejas` (30, $25.000).

### business_hours
`id uuid pk`, `weekday int 0..6` (0 = Sunday), `start_time time`, `end_time time`,
unique `(weekday, start_time)`, check `end_time > start_time`.

Seed: weekdays 1–5 `09:00–13:00` and `14:00–18:00`; Saturday `09:00–14:00`; Sunday none.

### profiles
`id uuid pk references auth.users`, `full_name text`, `phone text`,
`role user_role default 'customer'`, `created_at timestamptz`.
Trigger `handle_new_user` creates a profile on signup.

### appointments
| Column | Type | Notes |
|---|---|---|
| `id` | uuid pk | `gen_random_uuid()` |
| `user_id` | uuid null | `auth.uid()` when present, otherwise null (guest) |
| `service_id` | uuid | fk services |
| `customer_name` | text | 3..80 chars |
| `customer_phone` | text | normalized digits, 10 digits (CO) |
| `customer_email` | text null | validated if present, max 120 |
| `appointment_date` | date | Bogotá date |
| `start_time`, `end_time` | time | `end_time = start + duration` |
| `status` | appointment_status | default `pending` |
| `notes` | text | ≤ 500 chars |
| `source` | appointment_source | `web` / `android` / `admin` |
| `cancelled_by` | text null | `customer` or `admin` (set by `cancel_appointment` / admin update); drives which cancellation email is sent |
| `recommendation_key` | text null | design id from Style Finder |
| `during` | tsrange generated | `tsrange(appointment_date + start_time, appointment_date + end_time)` |
| `created_at`, `updated_at` | timestamptz | |

Constraint `appointments_no_overlap`: `EXCLUDE USING gist (during WITH &&) WHERE (status IN ('pending','confirmed'))`.
Indexes: `(appointment_date, start_time)`, `(customer_phone)`, `(status)`.

### appointment_references
`id uuid pk`, `appointment_id uuid fk on delete cascade`, `storage_path text`,
`file_name text`, `mime_type text`, `size_bytes int`, `created_at`.
Max 3 per appointment (enforced in RPC).

### schedule_blocks
`id uuid pk`, `block_date date`, `start_time time`, `end_time time`, `reason text`,
`created_by uuid null`, `created_at`. Check `end_time > start_time`.
Blocks apply to any service overlapping `[start_time, end_time)`.

### calendar_occupancy
`appointment_id uuid pk`, `appointment_date date`, `start_time time`,
`end_time time`, `updated_at timestamptz`. No PII. Maintained by trigger
`sync_calendar_occupancy` after insert/update/delete on appointments: rows exist
only for `pending` and `confirmed`. Granted `SELECT` to `anon, authenticated`;
published to `supabase_realtime`; RLS allows public read.

### quiz_submissions
`id uuid pk`, `answers jsonb`, `result_keys text[]`, `top_key text`,
`source text`, `created_at`. Insert via `save_quiz_submission`; read only admin.

### email_events (added by `20261218000100_email_notifications.sql`)
`id uuid pk`, `appointment_id uuid fk on delete cascade`, `event_type text`
(`created` | `confirmed` | `cancelled_by_admin` | `cancelled_by_customer` |
`no_show`), `recipient_email text`, `status` (`pending` | `sent` | `failed` |
`skipped`), `attempts int`, `provider_message_id text`, `last_error text`,
`payload jsonb` (snapshot used to render the email), `created_at`, `sent_at`.
Unique `(appointment_id, event_type)`. RLS: admin `SELECT` only; writes by the
Edge Function with the service role. Enqueue trigger
`appointments_enqueue_email_events` inserts one event per lifecycle transition
when `customer.email` is valid. Dispatch trigger (cloud file) calls the
`send-appointment-email` Edge Function through pg_net. Full contract and
provider setup: `docs/EMAIL_NOTIFICATIONS.md`.

## 3. RPC functions

All are `SECURITY DEFINER SET search_path = public, pg_temp` and validate inputs.

### `get_availability(p_date date, p_service_id uuid)`
Returns table `(slot_time time, end_time time, available boolean, reason text)`.

- `reason` ∈ `available`, `booked`, `blocked`, `past`, `horizon`.
- Candidate slots: every 30 min inside each open business-hours block where the
  service fits (`start + duration <= block end`). Duplicate candidate times
  across blocks are removed.
- `end_time = slot_time + duration`.
- `past`: timestamp Bogotá `(p_date + slot_time) < now() + 1 hour`.
- `horizon`: `p_date > (now() Bogotá)::date + 60`.
- `booked`: overlaps a `pending`/`confirmed` appointment.
- `blocked`: overlaps `schedule_blocks`.
- Priority of reasons: past → horizon → booked → blocked → available.
- If the date has no business hours, returns zero rows.

### `get_month_availability(p_month date, p_service_id uuid)`
Returns `(day date, available_count int)` for every date of the month
(`date_trunc('month', p_month)::date`), counting slots with reason `available`.
Used to paint the month calendar.

### `create_appointment(...)`
Parameters:
```
p_service_id uuid,
p_date date,
p_start_time time,
p_customer_name text,
p_customer_phone text,
p_customer_email text,
p_notes text,
p_reference_paths text[],
p_source text,
p_recommendation_key text
```
Returns `jsonb`:
```
{ "id": "...", "service_id": "...", "appointment_date": "YYYY-MM-DD", "start_time": "HH:MM:SS",
  "end_time": "HH:MM:SS", "status": "pending", "customer_name": "...", ...,
  "service": { "name": "...", "price_cop": 65000, "duration_min": 75, "slug": "..." },
  "references": [ { "id": "...", "storage_path": "...", "file_name": "..." } ] }
```
Validation/errors (SQLSTATE `22023` with Spanish message unless noted):
- service exists and active;
- name 3..80, phone 10 digits (spaces/+/hyphens stripped), email regex or empty;
- notes ≤ 500;
- date within `[today, today + 60]`, start_time aligns to 30 min and is inside a
  business block with enough duration; more than 1 hour from now;
- references: array null/empty or ≤ 3 items, each path ≤ 300 chars and starting
  with `references/`;
- source sanity (`web`/`android`/`admin`).
Concurrency: `pg_advisory_xact_lock(hashtext('appointment:' || p_date::text))`;
overlap is re-checked inside the lock. Exclusion constraint is the last guard.
Conflict: SQLSTATE `P0001`, message `Ese horario ya fue reservado. Elige otro disponible.`

### `lookup_appointments(p_phone text)`
Returns `jsonb` array of appointments for the exact normalized phone, ordered by
date/time descending, each with service info and a `can_cancel` boolean
(`status in ('pending','confirmed') and (appointment_date + start_time) > now() + 2 hours`).
Does not include reference image URLs.

### `cancel_appointment(p_id uuid, p_phone text)`
Cancels when phone matches and `can_cancel` is true; sets
`status='cancelled'`, `cancelled_by='customer'` and returns the updated
appointment as `jsonb` (includes `cancelled_by`). The DB trigger queues the
`cancelled_by_customer` email. Errors: not found / not cancellable (`P0001`).

### Admin status update (PostgREST `PATCH appointments`)
Admin clients must send `{ "status": <status>, "cancelled_by": "admin" }` when
status is `cancelled`; for any other status send `cancelled_by: null`. Older
clients that omit `cancelled_by` still produce a `cancelled_by_admin` email
(trigger treats null as admin). Status changes trigger the corresponding email
event automatically.

### `send-appointment-email` Edge Function (Deno)
- `GET` → `{ ok, service, provider, configured }` health.
- `POST { "event_id": "<uuid>" }` (also accepts `{ "record": { "id": "<uuid>" } }`)
  → reads the event with the service role; if already `sent` returns
  `{ ok: true, status: "already_sent" }`; otherwise renders and sends via Resend
  or Brevo, updates `email_events` and returns `{ ok, status }`.
- Deployed with `--no-verify-jwt`; optional `EMAIL_WEBHOOK_SECRET` can require
  `x-webhook-secret`. Full provider/secrets reference: `docs/EMAIL_NOTIFICATIONS.md`.

### `save_quiz_submission(p_answers jsonb, p_result_keys text[], p_top_key text, p_source text)`
Inserts a quiz submission (top_key validated to exist in the known list by
length ≤ 60), returns `uuid`. Used for analytics; failure must not block showing
results on the client.

### `is_admin()` (helper, stable)
Returns `true` when `auth.uid()` has a profile with `role = 'admin'`.

## 4. RLS summary

| Table | anon / authenticated SELECT | INSERT/UPDATE/DELETE |
|---|---|---|
| services | active rows (all for admin) | admin only |
| business_hours | all | admin only |
| schedule_blocks | all | admin only |
| calendar_occupancy | all | trigger only (no direct grant) |
| appointments | own (auth uid) or admin | admin update/delete; insert only via RPC |
| appointment_references | admin only (and via RPC result) | admin only |
| quiz_submissions | none | admin read; insert via RPC |
| profiles | own row (admin all) | own update; role change blocked for non-admin by trigger/policy |

## 5. Storage

Bucket `appointment-references`: private, 5 MB limit, MIME `image/jpeg`,
`image/png`, `image/webp`. Policies:
- `INSERT` for `anon, authenticated`: bucket matches and `name LIKE 'references/%'`.
- `SELECT` for authenticated: `public.is_admin()`.
- No public update/delete.

Upload path: `references/{YYYY-MM-DD}/{uuid}.{ext}`. Admin UI resolves signed
URLs (1 hour) on demand.

## 6. Realtime

Publication `supabase_realtime` includes `calendar_occupancy` and
`schedule_blocks`. Clients subscribe to `postgres_changes` (`*`) and refetch the
availability / admin list. Appointments themselves are not broadcast publicly.

## 7. Front-end backend interface (TypeScript)

```ts
type Slot = { time: string; endTime: string; available: boolean; reason: 'available'|'booked'|'blocked'|'past'|'horizon' };
type AppointmentReference = { id: string; name: string; path?: string; url?: string; mimeType?: string; sizeBytes?: number };
type Appointment = {
  id: string; serviceId: string; serviceName: string; servicePriceCop: number; serviceDurationMin: number;
  date: string; startTime: string; endTime: string;
  customerName: string; customerPhone: string; customerEmail: string;
  notes: string; status: AppointmentStatus; source: 'web'|'android'|'admin';
  recommendationKey?: string | null; createdAt: string; references: AppointmentReference[];
  canCancel?: boolean;
};
type CreateAppointmentInput = {
  serviceId: string; date: string; startTime: string;
  customerName: string; customerPhone: string; customerEmail: string; notes: string;
  recommendationKey?: string | null; referenceFiles: File[];
};
interface Backend {
  mode: 'demo' | 'supabase';
  listServices(): Promise<Service[]>;
  getAvailability(date: string, serviceId: string): Promise<Slot[]>;
  getMonthAvailability(month: string, serviceId: string): Promise<{ date: string; availableCount: number }[]>;
  createAppointment(input: CreateAppointmentInput): Promise<Appointment>;
  lookupAppointments(phone: string): Promise<Appointment[]>;
  cancelAppointment(id: string, phone: string): Promise<Appointment>;
  saveQuizSubmission(answers: Record<string,string>, resultKeys: string[], topKey: string, source: string): Promise<void>;
  subscribeAvailability(cb: () => void): () => void;
  adminSignIn(credential: { passcode?: string; email?: string; password?: string }): Promise<void>;
  adminSignOut(): Promise<void>;
  adminHasSession(): Promise<boolean>;
  adminListAppointments(from: string, to: string): Promise<Appointment[]>;
  adminUpdateStatus(id: string, status: AppointmentStatus): Promise<Appointment>;
  adminListBlocks(from: string, to: string): Promise<ScheduleBlock[]>;
  adminAddBlock(input: { date: string; startTime: string; endTime: string; reason: string }): Promise<ScheduleBlock>;
  adminDeleteBlock(id: string): Promise<void>;
  adminSubscribe(cb: () => void): () => void;
}
```

## 8. Error handling in clients

- All backend errors are mapped to friendly Spanish messages.
- `23P01`/conflict → `Ese horario acaba de ocuparse. Actualizamos la disponibilidad para que elijas otro.`
- Validation errors from RPC are shown inline / in a toast.
- Network failures show retry buttons; forms keep entered data.
- Quiz analytics failures never block results.
