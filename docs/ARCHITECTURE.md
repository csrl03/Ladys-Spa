# Architecture — Lady's Spa

## 1. Overview

```
┌────────────────────────┐        ┌────────────────────────┐
│  Web (React + Vite)    │        │ Android (Flutter)      │
│  Vercel                │        │ APK                    │
└───────────┬────────────┘        └───────────┬────────────┘
            │  HTTPS (supabase-js)             │ HTTPS (supabase_flutter)
            └───────────────┬─────────────────┘
                            ▼
              ┌─────────────────────────────┐
              │        Supabase             │
              │  Auth · PostgREST · Realtime│
              │  Storage · PostgreSQL 15+   │
              │  RPC (SECURITY DEFINER)     │
              └─────────────────────────────┘
```

- **One database, one API, one storage bucket** shared by web and Android.
- Clients never write appointments directly. Public booking goes through
  `create_appointment`; availability through `get_availability` and
  `get_month_availability`; lookup/cancel through `lookup_appointments` and
  `cancel_appointment`.
- A sanitized `calendar_occupancy` table (no PII) is readable publicly and
  published to Realtime so both front ends know when to refetch availability.
- **Demo adapter:** each front end implements the same backend interface locally
  (web: `localStorage` + `BroadcastChannel`; Flutter: `shared_preferences`), so
  the full product can be reviewed, graded and tested without cloud accounts.

## 2. Repository layout

```
LADYSPA/
├── README.md
├── CREDITS.md                  # image sources/licenses
├── docs/                       # brief, requirements, architecture, design, QA, ops
├── supabase/
│   ├── migrations/20261217000100_init.sql
│   ├── seed.sql
│   └── README.md
├── tools/                      # asset generation (design cards, QA screenshots)
└── apps/
    ├── web/                    # React + Vite + TypeScript
    │   ├── public/images/      # logo, photos, generated design cards
    │   └── src/
    │       ├── components/  pages/  lib/  styles/
    └── mobile/                 # Flutter app (Android)
```

## 3. Web architecture

- React 18 + React Router 6 + TypeScript strict.
- Vite build, deployed to Vercel (`vercel.json` SPA rewrite to `index.html`).
- No heavy UI kit: a small in-repo design system (`styles/global.css` + tokens).
- **Backend interface** in `src/lib/backend.ts`; implementations:
  - `DemoBackend` — seeded state, schedule logic, compression of references to
    data URLs, `BroadcastChannel` + `storage` events for real-time.
  - `SupabaseBackend` — RPCs, Storage uploads, Auth for admin, Realtime channels.
- Backend selection: `VITE_DATA_MODE` (`demo` | `supabase` | unset = auto).
  Auto uses Supabase only when `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`
  are present.
- Shared pure modules: `schedule.ts` (availability), `recommendation.ts`
  (quiz scoring + library), `site.ts` (business contact/hours display).

### Routes

| Route | Purpose |
|---|---|
| `/` | Landing |
| `/recomendador` | Style Finder quiz + results |
| `/agenda` | 3-step booking (`?service=slug&look=id`) |
| `/mis-citas` | Phone lookup + cancel |
| `/admin` | Admin login + agenda dashboard |

## 4. Mobile architecture (Flutter)

- Features by screen: Home, Style Finder, Agenda (service → date/time → details),
  My appointments, optional Admin summary (read-only/status via same backend
  when an admin user signs in; v1 mobile focuses on customer flow).
- `lib/core/`: theme, config, backend interface, demo backend, Supabase backend.
- `lib/features/`: home, quiz, booking, appointments.
- The quiz visual background uses a `CustomPainter` with animated halftone dots,
  ripples and palette shifts mirroring the web canvas.
- Build modes: `--dart-define=DATA_MODE=demo` (default) or `supabase` plus
  `SUPABASE_URL` / `SUPABASE_ANON_KEY`.
- Android manifest: INTERNET permission; app label `Lady's Spa`; circular
  adaptive icon from the supplied logo.

## 5. Data model (summary)

| Table | Key fields | Access |
|---|---|---|
| `services` | `id`, `slug`, `name`, `category`, `duration_min`, `price_cop`, `is_active`, `sort_order` | public read |
| `profiles` | `id` (=auth.users), `full_name`, `phone`, `role` (`customer`/`admin`) | own read/update; admin read all |
| `business_hours` | `weekday` 0–6, `start_time`, `end_time` | public read |
| `appointments` | `id`, `service_id`, `customer_name/phone/email`, `appointment_date`, `start_time`, `end_time`, `status`, `cancelled_by` (`customer`/`admin`), `notes`, `source`, `recommendation_key`, `during` (generated `tsrange`), `created_at` | select own/admin; writes via RPC/admin; exclusion constraint |
| `appointment_references` | `id`, `appointment_id`, `storage_path`, `file_name`, `mime_type`, `size_bytes` | via RPC/admin |
| `schedule_blocks` | `id`, `block_date`, `start_time`, `end_time`, `reason` | public read; admin write |
| `calendar_occupancy` | `appointment_id`, `appointment_date`, `start_time`, `end_time` | public read; synced by trigger; Realtime |
| `quiz_submissions` | `id`, `answers`, `result_keys`, `top_key`, `source`, `created_at` | insert via RPC; admin read |
| `email_events` | `id`, `appointment_id`, `event_type` (`created`, `confirmed`, `cancelled_by_admin`, `cancelled_by_customer`, `no_show`), `recipient_email`, `status` (`pending`/`sent`/`failed`/`skipped`), `attempts`, `provider_message_id`, `last_error`, `payload` snapshot, `created_at`, `sent_at` | admin read only; enqueued by trigger; updated by Edge Function (service role); unique `(appointment_id, event_type)` |

Full DDL, indexes, RLS and function logic: `supabase/migrations/20261217000100_init.sql`.
Detailed field dictionary and API payloads: `docs/API_CONTRACT.md`.

## 6. Key flows

### 6.1 Availability
1. Client picks a service and date.
2. `get_availability(date, service_id)` generates 30-min slots inside each open
   block, checks overlapping active appointments and blocks, and returns
   `(slot_time, end_time, available, reason)`.
3. Client listens to `calendar_occupancy` / `schedule_blocks` changes (or demo
   BroadcastChannel) and refetches when notified.

### 6.2 Booking (cloud)
1. Client uploads up to 3 validated images to
   `appointment-references/references/{date}/{uuid}.{ext}` (private bucket).
2. Client calls `create_appointment(...)` with storage paths.
3. RPC takes a per-date transaction advisory lock, re-validates the slot
   (business hours, lead time, horizon, overlap, max 3 references), inserts the
   appointment and references, returns the created record.
4. Exclusion constraint `appointments_no_overlap` is the final guarantee against
   double booking. A conflict raises SQLSTATE `23P01` / `P0001` with a Spanish
   message; the UI refreshes availability and asks for another slot.
5. Trigger syncs `calendar_occupancy`; Realtime notifies connected clients.

### 6.3 Demo booking
Same validation using `computeSlots()` in TypeScript before writing to
`localStorage`; state changes broadcast to other tabs. The same seeded
appointments, services, blocks and quiz data are used by Flutter's demo backend.

### 6.4 Email notifications (added 2026-12-18)
1. `appointment` insert/update trigger calls `enqueue_appointment_email_event`:
   queues `created` (pending insert), `confirmed`, `cancelled_by_admin`,
   `cancelled_by_customer`, or `no_show` when the customer supplied an email.
2. A second trigger after insert on `email_events` calls the
   `send-appointment-email` Edge Function asynchronously through pg_net with
   `{ event_id }`.
3. The Deno function reads the event with the service role, renders branded
   HTML/plain-text Spanish email, sends it via Resend or Brevo, and updates
   status/attempts/provider id/error. Already-sent events are not resent.
4. Provider credentials live only in Supabase function secrets. Full reference:
   `docs/EMAIL_NOTIFICATIONS.md`.

## 7. Security model

- RLS enabled on all tables. `anon` can select only public catalog data,
  occupancy and blocks; no direct inserts into `appointments`.
- `create_appointment`, `lookup_appointments`, `cancel_appointment`,
  `get_availability`, `get_month_availability`, `save_quiz_submission` are
  `SECURITY DEFINER` with `search_path = public, pg_temp` and strict input
  validation.
- Admin check: `public.is_admin()` reads `profiles.role = 'admin'` for `auth.uid()`.
- Storage bucket is private, limited to 5 MB and JPEG/PNG/WebP; public upload
  allowed only under `references/` prefix; downloads only for admins via signed
  URLs. Orphan cleanup is documented as a scheduled task.
- `email_events` is admin-read only with RLS; the email Edge Function uses
  service-role secrets, validates event UUIDs, is idempotent and escapes all
  dynamic HTML fields. Provider API keys exist only as Supabase function secrets.
- Rate limiting: Supabase built-in limits + recommended Cloudflare/Vercel edge
  limits; client throttling and 1h lead time reduce abuse. No secrets in repo;
  only the anon key is exposed to clients (safe with RLS).
- Personal data: phone/email stored only for appointment management; no public
  read; demo data is fictional.

## 8. Deployment

- **Database:** Supabase project → run migration + seed via SQL editor or CLI.
- **Web:** Vercel project with root `apps/web`, build `npm run build`, output
  `dist`, env vars `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`,
  `VITE_DATA_MODE=supabase`. SPA rewrite included.
- **Android:** `flutter build apk --release --dart-define=...`.
- Step-by-step runbook: `docs/DEPLOYMENT.md`.

## 9. Technology decisions

See `docs/DECISIONS.md` (ADR-001..ADR-008).
