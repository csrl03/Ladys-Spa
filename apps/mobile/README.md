# Lady's Spa — Android app (Flutter)

Native Android companion to the Lady's Spa web app. It mirrors the web product
(brand, copy, catalog, Style Finder engine, booking rules and admin flows) and
talks to the same backend contract, either **offline in demo mode** (default)
or against **Supabase** in cloud mode.

- Flutter 3.29.3 / Dart 3.7.2, Android only (`android/`).
- Cloud backend is live since 2026-12-18 (Supabase project
  `fomwqnaoegjspigbqxys`, same one used by https://ladys-spa.vercel.app). The
  debug APK built locally at `build/app/outputs/flutter-apk/app-debug.apk` is
  **cloud-configured** (build output is git-ignored); rebuild with the
  `--dart-define` flags in "Backend modes → Supabase mode" for any other
  environment.
- Packages added on top of Flutter: `supabase_flutter`, `shared_preferences`,
  `image_picker`, `flutter_launcher_icons` (dev), plus the SDK's
  `flutter_localizations` so Material widgets (date picker, etc.) render in Spanish.
- No `google_fonts`, no state-management or router packages: plain
  `StatefulWidget`/`setState` and a small `AppCoordinator` (`ChangeNotifier`).

## Features

| Tab | What it does |
|---|---|
| **Inicio** | Editorial hero ("El arte de brillar empieza en tus manos."), CTAs to Agenda and Style Finder, arched hero photo with circular logo seal, real value stats, 7 services from the backend (duration, price, "Reservar este servicio"), 4 differentiators, 12-look gallery carousel with filter chips and a detail bottom sheet ("Agendar este look" / "Hacer el Style Finder"), hours & contact card with WhatsApp placeholder, and a lock icon that opens **Admin**. |
| **Style Finder** | Intro → 7 visual questions (type, occasion, length, shape, palette, finish, detail) with custom-drawn option art, tap-to-select with pulse + 420 ms auto-advance, back navigation → ~2.45 s "Creando tu moodboard…" overlay → results: top look with match ring, palette chips, "¿Por qué es tuyo?" reasons, "Agendar este look", copy/share fallback, 2 alternative looks with "Elegir este look" and "Volver a hacer el test". |
| **Agenda** | 3-step booking: (1) service cards + recommended-look banner when arriving from the quiz; (2) month calendar (current + next 2 months, availability counts, disabled past/Sunday/no-quota days) + slots grouped Mañana/Tarde with `available`/`booked`/`blocked`/`past` states + summary card; (3) form (name, WhatsApp +57, optional email, notes ≤ 500, up to 3 reference images via `image_picker`, consent). Spanish validation, conflict recovery (returns to step 2, clears the time and refreshes slots) and a confirmation screen with animated check, 6-char code, details, look, notes, reference thumbnails and next steps. |
| **Mis citas** | Phone lookup, "Próximas citas" / "Historial" groups, status pills, look + notes + reference thumbnails, cancel flow with inline confirmation (only when active and > 2 h before), WhatsApp contact, loading/empty/error states, and the demo hint `300 123 4567` («Usar»). |
| **Admin** (pushed from Inicio) | Demo passcode `lady2026` or Supabase email/password with a `profiles.role = 'admin'` check. Week navigation (prev / next / today), KPI strip (citas, pendientes, ingresos estimados, ocupación), appointments grouped by day, detail bottom sheet with reference images and status actions (Confirmar / Atendida / Cancelar / No asistió / Reabrir pendiente), "Bloquear horario" form and weekly block list with delete confirmation, live refresh and sign out. In cloud mode the confirmation screen notes that email notices are sent to the client's email; admin status updates send `cancelled_by: 'admin'` so client cancellation and business cancellation emails are distinguished. |

### Style Finder background

`lib/features/quiz/quiz_background.dart` paints a full-screen RGB halftone field
with `CustomPainter`: a dot grid (13 logical px on phones, 14–15 on wider
screens), five drifting Gaussian glow blobs, pointer/touch influence, an
expanding ripple for every selected answer (2.8 s life) and palette
cross-fades. Repaints are driven by a single `Ticker` through a
`ChangeNotifier` (no widget rebuilds per frame), the grid is cached per size,
the painter reuses one `Paint`, and the ticker pauses when the tab is not
visible. `MediaQuery.disableAnimations` (Android "Remove animations") freezes
the field to a static frame and skips ripples; the analyzing overlay and the
success check also collapse to their end states.

## Project structure

```
apps/mobile/
├── assets/
│   ├── designs/<id>.png          # 12 look cards (900×1125)
│   ├── fonts/                    # Cormorant Garamond (regular + italic), Manrope variable
│   └── images/                   # logo-circle, hero-hand-petals, amb-flatlay, amb-pedicure, app-icon
├── lib/
│   ├── main.dart                 # selects backend from --dart-define, runs LadysSpaApp
│   ├── app.dart                  # MaterialApp (es_CO), AppCoordinator, AppShell + 4-tab bottom nav (IndexedStack)
│   ├── core/
│   │   ├── config.dart           # DATA_MODE, SUPABASE_URL, SUPABASE_ANON_KEY
│   │   ├── models.dart           # Service, Slot, DayAvailability, Appointment, ScheduleBlock, inputs…
│   │   ├── backend.dart          # BookingBackend contract, BackendError, validators, reference helpers
│   │   ├── demo_backend.dart     # DemoBackend (SharedPreferences JSON, key ladysspa_demo_flutter_v1)
│   │   ├── supabase_backend.dart # SupabaseBackend (RPCs, Storage, Auth, Realtime)
│   │   └── theme.dart            # AppColors, AppType (variable-font weights), AppTheme
│   ├── data/
│   │   ├── recommendation.dart   # 12-design library, meta copy, recommend(), suggestedServiceFor()
│   │   ├── schedule.dart         # bogotaNow(), computeSlots(), computeMonthAvailability(), week/month helpers
│   │   ├── services.dart         # seed services + business hours (same as web/seed.sql)
│   │   ├── format.dart           # COP, Spanish dates/times, phones, statuses, shortCode
│   │   └── site.dart             # contact, WhatsApp number, demo passcode/phone
│   ├── widgets/common.dart       # buttons, pills, alerts, cards, text field, reference thumbnails
│   └── features/
│       ├── home/home_page.dart
│       ├── quiz/{quiz_page,quiz_art,quiz_background}.dart
│       ├── agenda/agenda_page.dart
│       ├── appointments/my_appointments_page.dart
│       └── admin/admin_page.dart
├── test/
│   ├── recommendation_test.dart  # 7 documented vectors, 8 640-combination order check, reasons, reachability
│   ├── schedule_test.dart        # Bogotá time, hours, lead time, horizon, overlaps, blocks, combo, month counts, format
│   ├── demo_backend_test.dart    # seed, persistence/reseed, booking rules, conflicts, cancel, admin, blocks, validation
│   └── widget_test.dart          # Home smoke, full quiz→Agenda hand-off, Mis citas lookup, Admin sign-in
├── pubspec.yaml
└── README.md
```

### Brand & typography

`AppColors` and `AppType` mirror `docs/DESIGN_SYSTEM.md` ("Soft bloom, neon
soul"): cream `#FFFAF8`, blush `#FBEEF1`, rose `#F5D5DE`, ink `#2A1720`, primary
magenta `#C92A63`; the Style Finder uses night `#08040E` with neon pink
`#FF3EA5`, violet `#9A6BFF` and cyan `#3FE0FF`. Cormorant Garamond is used for
display headings (with italic accents) and Manrope for UI/body. Both bundled
fonts are variable fonts, so weights are applied through
`fontVariations: [FontVariation('wght', …)]` (with `fontWeight` kept as a
hint). All UI copy is in Spanish.

## Backend modes

Both backends implement the same `BookingBackend` abstract class
(`lib/core/backend.dart`), mirroring `docs/API_CONTRACT.md` §7:

```dart
listServices, getAvailability, getMonthAvailability, createAppointment,
lookupAppointments, cancelAppointment, saveQuizSubmission,
subscribeAvailability, adminSignIn, adminSignOut, adminHasSession,
adminListAppointments, adminUpdateStatus, adminListBlocks, adminAddBlock,
adminDeleteBlock, adminSubscribe
```

### Demo mode (default)

```bash
flutter run                      # on a connected Android device / emulator
```

- State is a JSON document in `shared_preferences` under
  **`ladysspa_demo_flutter_v1`** (`version`, `seededOn`, `appointments`, `blocks`,
  `quizSubmissions`). It is re-seeded automatically if older than 14 days or corrupt.
- Seed data is identical to the web demo (`apps/web/src/lib/demoBackend.ts`):
  same 7 services, same business hours, Valentina Ríos (confirmed,
  semipermanente, next open day), Laura Gómez (pending, acrílicas, +2 days,
  Android source, 2 references), Mariana Torres (confirmed, pedicura semi, +3
  days), Daniela Pérez (pending, manicura spa, +1 day 15:00), a completed past
  appointment for Sofía Martínez (today − 6 days), one admin block
  (`Capacitación del equipo`, next open weekday at 16:00–17:00) and all dates
  relative to **today in America/Bogotá (UTC−5)**.
- Lookup demo numbers: `300 123 4567` (Valentina), `3105550199` (Laura),
  `3154447788` (Mariana), `3126667788` (Daniela), `3012223344` (Sofía, history).
- Admin passcode: **`lady2026`** (in-memory session for the process lifetime).
- Reference images picked with `image_picker` are stored as local file paths
  in the demo state and rendered with `Image.file`; seeded references have no
  image file and show a placeholder icon.
- Mutations emit to `subscribeAvailability`/`adminSubscribe` listeners so the
  Agenda, Mis citas and Admin screens refresh after bookings, cancellations,
  status changes and block changes.
- To reset the demo, clear the app data (or uninstall) on the device.

### Supabase mode (cloud)

```bash
flutter run \
  --dart-define=DATA_MODE=supabase \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
```

- Only the public anon key is bundled; never ship a service-role key.
- `main.dart` calls `Supabase.initialize(...)` (SDK `publishableKey:` parameter,
  which accepts the legacy anon key) only when `DATA_MODE=supabase` and both
  values are present. If initialization fails (bad URL, offline first start,
  etc.) the app logs the error and falls back to `DemoBackend` instead of crashing.
- `SupabaseBackend` uses the contract exactly:
  - `services` select (active, ordered by `sort_order`);
  - `rpc('get_availability', { p_date, p_service_id })`,
    `rpc('get_month_availability', { p_month, p_service_id })`;
  - `create_appointment`: uploads up to 3 images to the private bucket
    `appointment-references` at `references/YYYY-MM-DD/<uuid>.<ext>` (JPEG/PNG/WebP,
    ≤ 5 MB), then `rpc('create_appointment', { p_service_id, p_date, p_start_time,
    p_customer_name, p_customer_phone, p_customer_email, p_notes,
    p_reference_paths, p_source: 'android', p_recommendation_key })`;
  - `rpc('lookup_appointments', { p_phone })`, `rpc('cancel_appointment', { p_id, p_phone })`,
    `rpc('save_quiz_submission', { p_answers, p_result_keys, p_top_key, p_source: 'android' })`;
  - Realtime `postgres_changes` on `calendar_occupancy` and `schedule_blocks`
    notify availability/admin subscribers (debounced refetch);
  - Admin: `signInWithPassword` + `profiles.role == 'admin'` check, weekly
    `appointments` select with nested `services` and `appointment_references`
    (signed URLs via `createSignedUrlsResult`, 1 h), status updates (sending
    `cancelled_by: 'admin'` when cancelling, `null` for other statuses), and
    `schedule_blocks` list/insert/delete.
  - Email notifications are entirely server-side: booking/cancel/confirm/no-show
    transitions queue events in `public.email_events` and a database trigger
    invokes the `send-appointment-email` Edge Function for clients who entered
    an email (see `docs/EMAIL_NOTIFICATIONS.md`). Demo mode sends no real email.
- Error mapping (`sbError`) converts Postgres/Auth/Storage/network errors to
  Spanish `BackendError`s; conflicts (`23P01` or a Spanish conflict message)
  carry code `conflict` so the booking form returns to step 2 and refreshes.
- Cloud mode is compiled and analyzed, and the shared backend is live. The
  cloud-configured debug APK has not been clicked through on a physical device
  (no emulator/device was connected during this build); web production + the
  same RPC contract were exercised instead.

## Commands

```bash
cd apps/mobile

flutter pub get                       # install packages
flutter analyze                       # static analysis (0 issues)
flutter test                          # 55 unit + widget tests
flutter run                           # demo mode on a device/emulator

# APK ? current cloud-configured debug build (live backend)
flutter build apk --debug `
  --dart-define=DATA_MODE=supabase `
  --dart-define=SUPABASE_URL=https://fomwqnaoegjspigbqxys.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=sb_publishable_3PI8jQ3KKeNRn7ypfH_m4Q_P4jB1Zvu

# Demo APK (default)
flutter build apk --debug             # build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --release \
  --dart-define=DATA_MODE=supabase \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY

# Regenerate launcher icons (from assets/images/app-icon.png)
dart run flutter_launcher_icons
```

### This machine's build notes

- Flutter 3.29.3 / Dart 3.7.2, Android SDK at
  `C:\Users\cesar\AppData\Local\android\sdk`, JDK 17.
- The default Gradle cache location (`C:\Users\cesar\.gradle`) could not be
  written because the `C:` drive was completely full. The debug APK was built by
  pointing Gradle's user home to another drive for that invocation only:

  ```powershell
  $env:GRADLE_USER_HOME = 'E:\gradle_home_ladysspa'
  $env:ANDROID_USER_HOME = 'E:\android_user_home_ladysspa'
  flutter build apk --debug `
    --dart-define=DATA_MODE=supabase `
    --dart-define=SUPABASE_URL=https://fomwqnaoegjspigbqxys.supabase.co `
    --dart-define=SUPABASE_ANON_KEY=sb_publishable_3PI8jQ3KKeNRn7ypfH_m4Q_P4jB1Zvu
  ```
  Result (final rebuild 2026-12-18, including the email changes): `assembleDebug` 112.0 s -> `app-debug.apk`, 121,979,706 bytes (~116.3 MiB), sha256 `0708E61478569CD90E08B08469033510EC1314FC16D961709CC5FE467FC2D6CD`. The earlier cloud build (122,035,727 bytes, sha256 `EEB5B2F1…378D43D`) is superseded.

- `android/app/build.gradle.kts` pins `ndkVersion = "27.1.12297006"` (the NDK
  fully installed on this machine). The Flutter 3.29 default
  (`26.3.11579264`) existed only as an incomplete folder without
  `source.properties`, which made AGP try to re-download it into the full `C:`
  drive. If you prefer Flutter's default NDK on a healthy machine, set
  `ndkVersion = flutter.ndkVersion` (or another version you have installed).

## Testing

`flutter test` runs 55 tests:

- **recommendation_test.dart** — the 7 documented vectors (scores 100, 100,
  100, 100, 100, 97, 91), all 8 640 answer combinations checked for ordering
  (score desc, library order as tie-breaker), 3 distinct results, 0–100 scores,
  1–4 reasons, coverage of all 12 looks as top-1, priority order and cap of
  reasons, `suggestedServiceFor` (combo for `both`), match labels and answer-code
  round trip.
- **schedule_test.dart** — Bogotá time conversion (UTC−5, rollover), Sunday
  empty, weekday 12 slots for a 75-min service, Saturday 8 slots (09:00–14:00),
  1-hour lead time, past dates, 60-day horizon, half-open overlaps, only
  pending/confirmed occupy, blocks, the documented 150-min combo example,
  reason priority, custom hours, month counts, week/month helpers, formatters.
- **demo_backend_test.dart** — catalog data, seed parity, stale-state re-seed,
  persistence across instances, weekday/Saturday/Sunday availability, create →
  occupies slot → conflict for the same or overlapping slot, cancel rules
  (ownership, status, frees slot), Spanish validation messages, lead-time
  rejection, admin passcode auth, status transitions and notifications,
  block add/remove/validation/effect on availability and month counts, sorted
  admin listing, quiz submissions capped at 30, MIME/5 MB/phone/email validators.
- **widget_test.dart** — pumps the real app (demo mode, mocked
  `SharedPreferences`): Home headline/tabs/services; a full Style Finder run
  (7 answers → analyzing → results → "Agendar este look" pre-selects Glazed
  Muse + Semipermanente in Agenda); Mis citas demo lookup; Home lock → Admin
  login with `lady2026` → dashboard KPIs.

## Behaviour notes & deviations

- **WhatsApp buttons** copy the prefilled `https://wa.me/573001234567?text=…`
  link to the clipboard and show it in a snackbar. This is the deliberate
  placeholder for the brief's "WhatsApp button placeholder" (no `url_launcher`
  dependency was requested/allowed).
- **Share result** copies the result text + answer code to the clipboard with a
  snackbar ("¡Enlace copiado!"), the same fallback the web uses when
  `navigator.share` is unavailable (no `share_plus` dependency).
- **Reference images in demo mode** are local `image_picker` file paths, not
  data URLs as on the web; the seeded demo references (ids/names only on the
  web too) render as icon placeholders.
- **Admin demo session** is in-memory (the web uses `sessionStorage`); it ends
  when the app process is killed.
- **Text scaling**: layouts use `Flexible`/`FittedBox`/ellipsis in the densest
  rows (quiz top bar, chips, admin tiles) and were verified with the wider
  test fallback font at 432×936 logical pixels.
- **Platforms**: only the Android project is generated (`android/`); the assets,
  Dart code and pubspec are platform-agnostic should iOS be added later.
