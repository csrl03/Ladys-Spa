# Test Plan — Lady's Spa

## 1. Strategy

Proportional QA for a university project with real transaction integrity:
rich visual/E2E checks for the two innovative components, deterministic unit
tests for logic, SQL-level verification for security and concurrency, and a
static analysis + test gate for Flutter. Every test is runnable locally; no
paid services are required.

| Layer | Tool | Command |
|---|---|---|
| Recommendation engine + schedule rules | Vitest | `cd apps/web && npm test` |
| Production build / type check | TypeScript + Vite | `cd apps/web && npm run build` |
| SQL schema, RPC, RLS, concurrency, storage, realtime | local PostgreSQL + psycopg2 | `python supabase/tests/verify_local.py` |
| Browser E2E + visual QA | Playwright-core (Edge) at 1440×900 and 390×844 | see `docs/QA_REPORT.md` |
| Accessibility / SEO / best practices | Lighthouse | in-app browser |
| Flutter logic + widget smoke | `flutter test` | `cd apps/mobile && flutter test` |
| Flutter static analysis | `flutter analyze` | `cd apps/mobile && flutter analyze` |
| Android build | Gradle via Flutter | `cd apps/mobile && flutter build apk --debug` |

## 2. Coverage matrix

### 2.1 Web unit tests (`apps/web/src/lib/*.test.ts`)

| Area | Cases |
|---|---|
| Recommendation library | 12 unique designs, each has 4 colors, image path, valid type/detail/tags |
| Documented vectors | 6 vectors (bridal aurora, clean nude feet, tropical candy, secret garden feet, berry date both, daily tortoise 97) |
| Recommendation robustness | Exhaustive 8,640 answer combinations: 3 unique results, sorted scores within 0–100, ≥1 reason, no crashes; feet-dominant preferences keep a feet design in top 3 |
| Booking handoff | Both → `combo-manos-pies`; feet → pedicure; hands → design service |
| Date/time helpers | Bogotá UTC-5 conversion; week Monday-first; bookable months; 60-day horizon boundaries |
| Availability | Sunday empty; weekday 12 slots (75 min); Saturday 8 slots ending ≤14:00; 1h lead time; past/horizon reasons; active appointment overlap half-open; cancelled/completed/no-show ignored; blocks; 150-min combo fully occupied by 2 bookings; month summary consistent |

### 2.2 SQL verification (`supabase/tests/verify_local.py`, 83 checks)

| Group | What is asserted |
|---|---|
| Seed | 7 services, 11 business-hour blocks, Sunday closed, 45 working hours/week, idempotent re-run |
| Auth trigger | Profile auto-created for each auth user |
| Permissions/RPC | Anon reads active services; anon denied direct appointment read/insert |
| Availability | Empty weekday 12 slots; 09:00–10:15 first; 16:30–17:45 last; Saturday ≤14:00; Sunday none; past and horizon labels; month counts; Tuesday 12 slots |
| Validation (11 rejects) | Short name, bad phone, bad email, past date, >60 days, closed hour 13:30, off-grid 10:15, 08:30, 4 references, invalid reference path, service not fitting block |
| Booking | Anon creates pending appointment with references → service/price/status returned; guest `user_id` null; slot blocking 09:00–11:00 with 11:30 still free |
| Concurrency | Overlap → `P0001` Spanish conflict, rollback leaves no row; adjacent start at previous end accepted |
| Occupancy | No PII columns; anon reads rows; cancel deletes row and frees slot |
| Authenticated RLS | Customer booking stores `user_id`; customer sees only own appointment; other customer sees 0; references hidden; service price tampering ignored; role escalation blocked; service insert blocked; is_admin true/false |
| Admin | Reads all appointments including guest; confirm/cancel; create/delete blocks; block blocks overlapping slots; booking in block rejected; quiz submissions readable only by admin |
| Lookup/cancel | Phone normalization; exact match; no storage paths; `can_cancel` window; wrong phone rejected; cancel once then rejected; unknown phone `[]` |
| Quiz | Anon insert via RPC; malformed answers and >3 results rejected |
| Storage | Anon upload only under `references/`; cannot list; customers cannot list; admin lists; bucket private 5 MB JPEG/PNG/WebP |
| Constraints/realtime | Saturday 16:00 rejected; combo no slots ≥16:00; publication contains both tables; raw overlapping insert violates exclusion (23P01); non-active overlapping row allowed |

### 2.3 Browser E2E / visual checks

Executed with a Playwright-core script driving installed Edge at desktop and
mobile viewports. Verified:

| Flow | Assertions |
|---|---|
| Landing (desktop + mobile) | All sections render after scroll; 22 images load, 0 broken; no horizontal overflow; mobile menu opens/closes; gallery modal opens/closes with Escape and button; filter chips return 4 feet / 8 hands / 12 all |
| Style Finder | Intro → 7 answers → analyzing → result; top-3, 100% vector result, shared URL `?a=...`; click ripples/palette shift visible; back and restart; deep link reloads result |
| Booking | Service preselected from `?look&service`; calendar loads counts; selecting day loads slots; slot states; 3-step form; validation blocks submit without consent; file preview; booking persists to demo state; confirmation with code and references |
| My appointments | Phone lookup returns appointment; cancel confirmation flow; cancelled moves to history; live notice |
| Admin | Login with demo passcode; week navigation; KPI values; board cards and blocks; new booking visible in next week; detail modal with reference; confirm updates board + demo state; block create/delete; cross-tab real-time cancel reflected without reload |
| Responsive | Width 1440 and 390: `scrollWidth === clientWidth` on home, quiz, result, agenda steps, my appointments, admin login, dashboard |
| Console | 0 errors / 0 page errors in final runs |

### 2.4 Accessibility & Lighthouse

Landing page audited with Lighthouse (mobile/desktop defaults from the embedded
browser): **Accessibility 100, Best Practices 100, SEO 100, no failed audits**.
Manual accessibility considerations: semantic landmarks, labels on all inputs,
aria-pressed on option/slot/calendar selectors, live regions for results and
errors, focus-visible rings, 44px+ touch targets, alt text on informative
images, decorative art hidden from AT, reduced-motion CSS for web and
`disableAnimations` handling for the Flutter quiz background.

### 2.5 Flutter (`apps/mobile`)

| Check | Result |
|---|---|
| `flutter analyze` | 0 issues |
| `flutter test` (55 tests: recommendation, schedule, demo backend, widget flows) | 55 passed |
| `flutter build apk --debug` (demo first, then `--dart-define` cloud build; Gradle/Android caches redirected off the full `C:` drive; NDK 27.1.12297006 pinned) | APK built: final **cloud-configured** 116.4 MB (122,035,727 bytes), package `co.ladysspa.ladysspa_app`, label `Lady's Spa`, SDK 21?35, URL + publishable key embedded |
| Emulator/device interactive run | Not performed (no Android device/emulator connected) |
| Live Supabase mode from the app | Cloud-configured APK built; not clicked through on a device (no emulator/device connected). Web production + SQL RPC contract verified against the same project. |

Widget flows covered: Home rendering, full Style Finder run → Agenda
preselection, Mis citas demo lookup, Home lock → Admin login `lady2026` →
dashboard. Details: `docs/QA_REPORT.md` §6 and `docs/evidence/flutter-*.txt`.

### 2.6 Manual exploratory scenarios (recommended before a live demo)

1. Book the last slot of a day in tab A while tab B has the same slot selected
   (demo): tab B should show the conflict message and refreshed slots on submit.
2. Attempt `/admin` with the wrong passcode and empty fields; verify inline
   error and loading state.
3. Upload non-image, >5 MB image, 4 images; verify messages and 3-image cap.
4. Start booking, click a completed step in the stepper, go back and change the
   service; verify date/time reset and summary updates.
5. Block a full day and verify the client month view shows zero slots.
6. In cloud mode: perform the smoke checklist in `docs/DEPLOYMENT.md`.

## 3. Out of scope / not executed here

- Load/performance testing with many concurrent users (advisory lock and
  exclusion constraint were verified logically; run k6/Locust against a staging
  Supabase project if needed).
- Real Supabase Cloud integration smoke (requires account credentials) — run
  the 10-minute smoke test in `docs/DEPLOYMENT.md` after provisioning.
- Payment, push notifications, iOS build, screen-reader manual session on a
  physical device.
- Google Play release signing and store review.
