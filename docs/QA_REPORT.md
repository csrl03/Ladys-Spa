# QA Report — Lady's Spa

**Date:** 2026-12-17 (updated 2026-12-18 for the cloud go-live and email notifications) · **Environment:** Windows 11, Node 25.4 / npm 11.8,
Flutter 3.29.3 / Dart 3.7, PostgreSQL 18 (throwaway local cluster on port
55432), Microsoft Edge via Playwright-core, in-app browser Lighthouse.
Local demo mode was verified end-to-end and SQL was verified locally on
2026-12-17. On 2026-12-18 the stack was provisioned: Supabase project
`fomwqnaoegjspigbqxys`, GitHub `csrl03/Ladys-Spa` and Vercel production
https://ladys-spa.vercel.app; cloud smoke tests are recorded in §8.

## 1. Summary

| Area | Result | Evidence |
|---|---|---|
| Web unit tests (Vitest) | **24 / 24 passed** | `docs/evidence/web-unit-tests.txt` |
| Web production build (`tsc -b && vite build`) | **Passed** | `docs/evidence/web-build.txt` |
| SQL verification | **101 / 101 passed** (includes 18 email-event checks) | `docs/evidence/sql-verification.txt` |
| Email Edge Function offline tests | **134 / 134 checks passed** (5 templates, escaping, Resend/Brevo, retries, idempotency, handler) | `docs/evidence/email-function-tests.txt` |
| Browser E2E desktop 1440×900 | **Passed**, 0 console/page errors, no horizontal overflow | `docs/screenshots/desktop-*.jpg` |
| Browser E2E mobile 390×844 (DPR 2) | **Passed**, 0 console/page errors, no horizontal overflow | `docs/screenshots/mobile-*.jpg` |
| Lighthouse landing page | **Accessibility 100 · Best Practices 100 · SEO 100**, 0 failed audits | in-app browser Lighthouse JSON |
| Flutter analyze / tests / APK | **0 analyze issues ? 55/55 tests passed ? cloud-configured debug APK rebuilt (116.3 MiB)** | `docs/evidence/flutter-analyze.txt`, `flutter-test.txt`, `flutter-apk.txt` |
| Cloud production (Vercel + Supabase) | **Deployed**; live smoke passed (booking + image, realtime admin, signed URLs, confirm, lookup, cancel), 0 console errors | §8, `docs/evidence/cloud-smoke.txt` |
| Email notifications pipeline | **Deployed and delivering** via Brevo: live QA appointment through all 5 transitions produced 5 `sent` events with provider ids and Brevo `delivered` logs; test data removed | §9, `docs/evidence/email-delivery-live.txt` |
| Real email delivery (5 types) | **Passed** (`created`, `confirmed`, `cancelled_by_admin`, `cancelled_by_customer`, `no_show` each delivered to the verified inbox; attempts=1, no errors) | `docs/evidence/email-delivery-live.txt` |

## 2. Web unit tests (24)

`cd apps/web && npm test` — 2 files, 24 tests, ~3.3 s.

- `recommendation.test.ts` (11 tests): library integrity; 6 documented vectors
  (including `cafe-tortuga` 97 due to detail gap); descending-sorted top 3;
  exhaustive **8,640-answer-combination** sanity loop; type-dominance sanity;
  suggested booking service mapping.
- `schedule.test.ts` (13 tests): Bogotá timezone conversion; Sunday closed;
  weekday and Saturday slot generation; 1h lead time; past/horizon; half-open
  overlap; ignored inactive statuses; blocks; 150-min combo fully occupied by
  two bookings; month summary counts; week/month/horizon helpers.

## 3. SQL verification (101 checks)

`python supabase/tests/verify_local.py` on a fresh migration + seed inside a
rolled-back transaction (see `supabase/tests/00_local_stubs.sql` for the
Supabase platform stubs). Highlights:

- 7 services, 11 business-hour blocks, Sunday closed, 45 working hours/week;
  idempotent seed re-run.
- `get_availability`: 12 weekday slots for a 75-min service (09:00–10:15 …
  16:30–17:45), 8 Saturday slots ≤14:00, none Sunday, past/horizon labels.
- 11 validation rejects (name, phone, email, past date, horizon, 13:30, 10:15,
  08:30, 4 refs, bad ref path, service not fitting block).
- Booking: anon guest booking with 2 references; slot blocking; adjacent slot
  accepted at exact end; duplicate rejected with `P0001` and no row leaked.
- RLS: anon denied direct appointments read/insert; customer sees only own
  row; other customer sees zero; references hidden; service price tampering
  ignored; service insert blocked; role escalation blocked; admin reads all,
  confirms/cancels, manages blocks, reads quiz submissions.
- Lookup/cancel: normalization, exact phone match, no storage paths,
  cancellable window, wrong phone rejected, double cancel rejected.
- Storage: private bucket 5 MB JPEG/PNG/WebP; anon upload only under
  `references/`; listing restricted to admin.
- Realtime publication includes `calendar_occupancy` and `schedule_blocks`.
- Direct overlap insert fails with `23P01`; non-active overlapping row allowed.
- Email events (18 new checks): `created`, `confirmed`, `cancelled_by_admin`,
  `cancelled_by_customer` (client RPC) and `no_show` each enqueue exactly once;
  snapshot stores normalized lowercase recipient, service, date, times and actor;
  appointment without email queues nothing; null email never queues; repeated
  confirmation is idempotent; `cancelled_by` only accepts customer/admin/null;
  `email_events` RLS lets admin read, customers/anon read zero rows, and
  authenticated clients cannot insert directly. Full migration coverage: 101/101.

## 4. Browser E2E and visual QA (Playwright-core + Edge)

### 4.1 Main flow script (`qa.mjs`, final run)

| Scenario | Observed |
|---|---|
| Landing desktop 1440 + mobile 390 | All sections render, 22 images loaded / 0 broken, all reveals visible after scroll; `scrollWidth === clientWidth` on every checked page; mobile menu opens and closes. |
| Quiz flow (desktop) | Intro → Q1 `Manos y pies` → Q2 `Cita especial` → Q3 `Largo` → Q4 `Almendra` → Q5 `Rosa aurora` → Q6 `Chrome / ojo de gato` → Q7 `Maximalista` → analyzing → result `Aurora Bloom 100%`, alternatives `Mariposa Lila 84%`, `Blanc de Lune 81%`; URL contains the shareable `?a=both.date.long.almond.aurora.chrome.maximal`. |
| Quiz flow (mobile) | Same 7-question flow with different answers → `Candy Pop 100%`, alternatives `Solar Coral 91%` and `Jardín Secreto 80%`; screenshots show the reactive halftone canvas and compact option cards; deep-link parsing verified separately (desktop and production preview `/recomendador?a=…`). |
| Booking | CTA from result → `/agenda?look=aurora-bloom&service=combo-manos-pies` preselects look and service; Step 2 loads month counts (e.g. today 8, chosen Tuesday 22 Dec 8 slots, 9:00–11:30 chosen); Step 3 form fills, reference JPEG preview added; submit without consent is blocked; with consent creates pending appointment, shows code, reference, look and demo note; persisted to `localStorage` with `recommendationKey` and data URL reference. |
| My appointments | `/mis-citas?phone=3184567890` auto-lookup shows confirmed appointment + reference thumbnail; cancel confirmation; after cancel moves to history with notice; storage status `cancelled`. |
| Admin | Login `lady2026`; KPIs reflect seeded week (3 appointments, 2 pending, $195.000, 9% occupancy); next week shows new booking + seeded block; detail modal shows notes, reference image, look and status actions; confirming changes status to `confirmada` and board card class; block creation (23 Dec 10:00–11:30) and deletion via confirm modal work; toast messages shown. |
| Cross-tab real-time (demo) | Admin tab open on week 21–27 Dec; client cancels Paula's 22 Dec appointment in another tab → admin board card updates to cancelled and KPIs become 1 appointment / 0 pending / $65.000 / 3% **without reload**. |

### 4.2 Extra assertions (`qa-extra.mjs`)

- Landing images: **22 total, 0 broken**.
- Gallery: all 12; `Pies` filter → 4 (all tagged Pies); `Manos` → 8; back to
  `Todos` → 12; quick-view modal opens with `Aurora Bloom` and booking link
  `/agenda?look=aurora-bloom&service=acrilicas`; closes with Escape and with
  the close button.
- Admin auth: wrong passcode shows `Código de acceso incorrecto…` and stays on
  login; correct login works; logout returns to login; re-login works.
- Admin status lifecycle: `Pendiente → Confirmada → Atendida → Pendiente`
  reflected in the modal pill each time.
- Agenda form validation with invalid data returns all four errors (name,
  phone, email, consent) and stays on the form with input preserved.

### 4.3 Issues found during QA and fixed

| Finding | Fix |
|---|---|
| React console warning for `fetchPriority` on React 18 | Removed the attribute (image is above the fold anyway). |
| Gallery cards showed duplicated titles (baked into artwork + overlay) | Replaced overlay title with a “Ver detalle” pill; kept the artwork typography. |
| Quiz dots overwhelmed text behind questions/results | Added per-stage vignette/scrim and reduced dot radius/brightness; mobile intro gets its own scrim. |
| `Manos y pies` mini-art clipped inside mobile option cards | Scaled the combined art inside the 104 px art box. |
| Mobile agenda summary card appeared before Step 1, burying the service list | Removed `order: -1` so content comes first. |
| WhatsApp float overlapped agenda summary/appointment cards | Float now renders only on the landing page. |
| Results top bar repeated “Tu estilo descifrado” | Changed top label to “Resultado listo”. |
| Admin toast had double period after “a. m.” | Reworded to `Horario bloqueado: <fecha>, <rango>`. |
| Look IDs shown raw in admin/my appointments | Map ids to design name + subtitle. |
| Lighthouse: ARIA label on role-less div, low-contrast WhatsApp green, logo name mismatch, missing robots.txt | Added `role="img"`, darkened green to `#0f7a43`, removed overriding `aria-label` (sr-only suffix instead), added `public/robots.txt`. |
| Initial JS bundle >500 kB warning | Lazy routes + vendor chunks + Latin-only font subsets (no warning; initial route code split). |

## 5. Lighthouse

| Page | Accessibility | Best Practices | SEO | Failed audits |
|---|---|---|---|---|
| Landing (`/`) | **100** | **100** | **100** | none |
| Style Finder deep-linked result (`/recomendador?a=…`) | **100** | **100** | **100** | none |

Raw reports: `docs/evidence/lighthouse-home.json`, `docs/evidence/lighthouse-quiz-result.json`.
Fixes made to reach 100: `role="img"` for the star rating, darker WhatsApp
green (`#0f7a43`), logo accessible name from visible content + sr-only suffix,
`public/robots.txt`, and brighter footer/helper text on the night quiz.

## 6. Flutter / Android QA

Delivered under `apps/mobile/` (21 Dart files, 55 tests) and reviewed by the
orchestrator by re-running the commands below.

| Check | Exact result | Evidence |
|---|---|---|
| `flutter analyze` | `No issues found! (ran in 9.1s)` (re-run 2026-12-18 after email changes) | `docs/evidence/flutter-analyze.txt` |
| `flutter test` | `00:10 +55: All tests passed!` (re-run 2026-12-18) | `docs/evidence/flutter-test.txt` |
| `flutter build apk --debug` (first demo build, specialist session, env workaround below) | `? Built build\app\outputs\flutter-apk\app-debug.apk` ? 103,853,668 bytes (superseded) | — |
| `flutter build apk --debug --dart-define=DATA_MODE=supabase ?` (first cloud build, caches on `E:`) | `Running Gradle task 'assembleDebug'... 206.9s` ? **122,035,727 bytes, SHA-256 `EEB5B2F1…378D43D`** (superseded) | — |
| Cloud APK rebuild after email changes (`cancelled_by: 'admin'` + confirmation email note; 2026-12-18) | `Running Gradle task 'assembleDebug'... 112.0s` ? `? Built ...app-debug.apk` ? **121,979,706 bytes (~116.3 MiB), SHA-256 `0708E614…6FC2D6CD`** | `docs/evidence/flutter-apk.txt` |
| APK inspection (`aapt` + kernel blob) | package `co.ladysspa.ladysspa_app`, version `1.0.0` (1), minSdk 21, target/compile 35, label `Lady's Spa`; latest cloud build embeds the Supabase URL + publishable key only (no service-role key or provider secret) | `docs/evidence/flutter-apk.txt` |
| `dart run flutter_launcher_icons` | Launcher icons generated from `assets/images/app-icon.png` (mipmaps + adaptive icon) | `apps/mobile/android/app/src/main/res` |
| Live device/emulator run | **Not performed** — `flutter devices` listed only Windows/Edge (no Android device/emulator) | — |
| Live Supabase mode from the app | **Built, not device-run** ? cloud-configured APK embeds the live project URL + publishable key; interactive device test still pending (no emulator/device) | ? |

What the 55 tests cover:

- **Recommendation (`recommendation_test.dart`)**: 7 documented vectors
  (100/100/100/100/100/97/91), all 8,640 answer combinations checked for
  ordering and distinct top-3, tie-breakers, reasons priority/cap, all 12
  designs reachable as top-1, service suggestion, match labels, answer-code
  round trip.
- **Schedule (`schedule_test.dart`)**: Bogotá UTC−5 clock/rollover, Sunday
  empty, weekday 12 slots / Saturday 8 slots for 75 min, 1h lead, 60-day
  horizon, half-open overlaps, only pending/confirmed occupy, blocks, 150-min
  combo example, reason priority, custom hours, month counts, helpers.
- **Demo backend (`demo_backend_test.dart`)**: seed parity, stale re-seed,
  persistence, booking + conflict, cancel rules, validation, lead time, admin
  passcode/status/notifications, blocks, sorting, quiz submissions capped at
  30, validators.
- **Widget flows (`widget_test.dart`)**: real app pumped in demo mode with
  mocked preferences — Home headline/tabs/services; full Style Finder run
  (7 answers → analyzing → result → “Agendar este look” preselects
  `Glazed Muse` + `Semipermanente + diseño` in Agenda); Mis citas demo lookup;
  Home lock → Admin login `lady2026` → dashboard KPIs.

Parity notes and deviations (documented in `apps/mobile/README.md`):

- Same 7 services, 12 designs, engine weights, hours/lead/horizon rules, brand
  palette, circular logo, fonts (Cormorant Garamond + Manrope bundled as
  variable fonts), seed data and admin passcode as web.
- Style Finder background: `CustomPainter` halftone grid with 5 drifting glow
  blobs, pointer influence, answer ripples, 6-palette cross-fades, scrim and
  static frame under `MediaQuery.disableAnimations`; lifecycle pauses when the
  tab is hidden.
- Demo admin session is in-memory for the process (web uses `sessionStorage`);
  demo references are local `image_picker` file paths (web stores data URLs);
  WhatsApp/share use clipboard + snackbar (no `url_launcher`/`share_plus`).
- APK build required an environment workaround: drive `C:` was full (0 bytes),
  so Gradle/Android user homes were redirected to `E:` and
  `android/app/build.gradle.kts` pins the already-installed NDK
  `27.1.12297006`. On a healthy machine plain `flutter build apk --debug` /
  `--release --dart-define=…` should work.

## 7. Known gaps / not verified here

- Android live-device manual run against the cloud backend, Play Store release
  signing and store review were not performed; see Flutter section + §8. The
  built debug APK is now cloud-configured (DATA_MODE=supabase + URL + publishable key embedded) but has not been run on a device/emulator.
- Load/concurrency testing at scale (k6/Locust) was not run; logic-level
  concurrency is verified by SQL tests and the production booking flow was
  exercised once.
- Screenshots live in `docs/screenshots/` (compressed JPEG); the Playwright
  scripts are kept as tooling evidence and can be recreated from this report.

## 8. Cloud production deployment & smoke (2026-12-18)

| Item | Result |
|---|---|
| Repository | `https://github.com/csrl03/Ladys-Spa` pushed (`main`, initial commit `b689c63`; later docs/fix commits follow), concise technical description set on GitHub About + README. |
| Supabase | Migration + seed executed in SQL Editor (both `Success. No rows returned`). REST verification: 7 services, 11 business-hour rows, `get_availability` returns 12 slots for semipermanente on a future weekday. Admin user `admin@ladysspa.com` created via Auth, email confirmed and profile role set to `admin` (SQL query returned `confirmed=true, role=admin`). |
| Vercel | Project `ladys-spa` created from `csrl03/Ladys-Spa` (`main`, root `apps/web`, Vite/`vercel.json`, env vars for Production+Preview). First deployment: **Deployed to Production in 17 seconds**; live at **https://ladys-spa.vercel.app** (HTTP 200; client bundle contains Supabase URL and publishable key). |
| Mode check live | `/admin` shows email/password form + Supabase Auth hint (no demo passcode); `/agenda` loads all 7 services from Supabase with no demo banner; `/recomendador` returns `Aurora Bloom 100%`, alternatives `Mariposa Lila`, `Blanc de Lune`. |
| Cloud smoke flow (Playwright, live) | Admin logged in (`Hola, administradora.`, week 14–20 Dec, 0 rows initially). Client booked **Manicura Spa** on **Saturday 19 Dec 09:00** with a JPEG reference. Confirmation `#B38939`, pending, non-demo. New row appeared on the open admin page **without reload** via Realtime. Admin detail showed `Pendiente`, 1 reference loaded from an `https://` **signed URL**, and the notes. Confirm → `Confirmada`. Client `/mis-citas?phone=3009990001` showed 1 card with cancel button (lookup intentionally hides references). Cancel → notice + `Cancelada`. Admin modal and row updated to `Cancelada` live; KPIs returned to 0. **0 console/page errors.** |
| Cleanup | Test appointment row deleted via SQL; uploaded reference object removed via Storage API as admin; SQL count `test_rows_left = 0`. |
| Confirmation preview fix | Cloud RPC returns only storage paths, so the confirmation screen now reuses the client-side local preview (`ref.url ?? references[index]?.url`); pushed to `main` and redeployed by Vercel. |

Evidence: `docs/evidence/cloud-smoke.txt`.

## 9. Email notifications (added 2026-12-18)

Requested behaviour: when the client entered an email, send messages for
(1) appointment created (awaiting confirmation), (2) confirmed by the
manicurist, (3) cancelled by the manicurist, (4) cancelled by the client, and
(5) marked no-show by the admin.

| Check | Result |
|---|---|
| Migration `20261218000100_email_notifications.sql` on local PostgreSQL via `verify_local.py` | **101/101** — includes `cancelled_by` constraint, all five enqueue transitions, snapshot contents/normalization, idempotent queue, null-email skip, client RPC actor, admin-only RLS on `email_events` (anon denied, customer 0 rows, clients cannot insert). |
| Edge Function offline tests (`email_function.test.mjs`) | **134/134 checks** — 5 email templates, formatting, HTML escaping (`<script>`, `<img onerror>`), Resend + Brevo payloads, missing key, handler sent/idempotent/401/400/404/502/retry/skipped/health. |
| Web build + tests after client changes (`cancelled_by: 'admin'` on admin update, confirmation email note) | Build OK; 24/24 tests. Runtime module JS compiled. |
| Flutter analyze + tests after client changes (`cancelled_by: 'admin'`, cloud email note; fixed two date-dependent demo-seed test assertions) | Analyze 0 issues; **55/55 tests passed**. |
| Live migration on Supabase Cloud | Applied successfully (`Success. No rows returned`); `email_events` has 11 columns, `appointments.cancelled_by` exists, `pg_net` enabled (`net.http_post`), dispatch trigger `email_events_dispatch` created. |
| Live Edge Function deploy | `supabase functions deploy send-appointment-email --remote=fomwqnaoegjspigbqxys --use-api --no-verify-jwt --yes` → **Deployed**. Health GET initially returned `{ ok:true, service:"send-appointment-email", provider:"resend", configured:false }` (before provider secrets were set; after secrets it returns `provider:"brevo", configured:true`). |
| Live pipeline check | Created QA booking `QA Notificaciones` (`qa-email@example.com`, 2026-12-19 09:00) via public RPC. Trigger queued `created` event; pg_net invoked the function; row ended `failed`, `attempts=1`, `last_error="Proveedor de correo sin configurar: falta RESEND_API_KEY o BREVO_API_KEY."`. This confirmed DB→queue→dispatch→function→status write-back before secrets existed. QA booking/event deleted afterwards (`qa_rows_left = 0`). |
| Provider secrets + health | Set `EMAIL_PROVIDER=brevo`, `BREVO_API_KEY`, `EMAIL_FROM`, `EMAIL_REPLY_TO`, `APP_URL` via Supabase CLI. Brevo verified sender active; API-key IP blocking disabled so dynamic Edge Function egress is accepted. Health GET → `{ ok:true, service:"send-appointment-email", provider:"brevo", configured:true }`. |
| Real delivery (5 types, live) | **Passed**: QA appointment `2026-12-21 09:00` (Manicura Spa) driven through `create` → admin confirm → public `cancel_appointment` RPC → admin reopen/confirm → admin cancel → admin reopen pending → admin `no_show`. Exactly 5 `email_events` rows (`created`, `confirmed`, `cancelled_by_customer`, `cancelled_by_admin`, `no_show`), each `status='sent'`, `attempts=1`, `last_error=null`, with provider message ids. Brevo statistics API showed `requests` + `delivered` for every message (10 events, subjects match the five templates). QA appointment deleted; cascade removed events; 5 credits consumed (295 left). |

Design/runbook: `docs/EMAIL_NOTIFICATIONS.md`. Automatic test evidence:
`docs/evidence/email-function-tests.txt`, `docs/evidence/email-pipeline-live.txt`,
`docs/evidence/email-delivery-live.txt`.
