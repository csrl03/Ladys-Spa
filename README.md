# Lady's Spa — Web + Android + Shared Backend

**Descripción de la plataforma:** web React + Vite (Vercel) y app Android Flutter con backend compartido en Supabase (PostgreSQL, RLS, Auth, Storage y Realtime). Incluye agenda inteligente con cupos en tiempo real, Style Finder interactivo con recomendaciones deterministas sobre 12 diseños, carga de imágenes de referencia, consulta/cancelación de citas, panel administrativo y avisos por correo en los cinco cambios de estado de una cita. Funciona en modo demo local sin credenciales o en modo nube mediante variables de entorno.

**Estado actual:** desplegado en producción — web: https://ladys-spa.vercel.app · repositorio: https://github.com/csrl03/Ladys-Spa · backend Supabase: proyecto `fomwqnaoegjspigbqxys` (esquema, seed, RLS, Storage, Realtime y pipeline de correo aplicados y verificados, con envío real de los 5 correos mediante Brevo).

University project for **Lady's Spa**, a beauty studio specializing in manicure,
pedicure and eyebrow design. The product combines a marketing website, a smart
real-time booking agenda, an interactive nail-design recommender (**Style
Finder**) and an Android app — all sharing one backend.

| Piece | Stack | Folder |
|---|---|---|
| Website (landing, Style Finder, agenda, my appointments, admin) | React 18 + Vite + TypeScript | `apps/web` |
| Android app | Flutter 3.29 (Dart 3.7) | `apps/mobile` |
| Shared backend | Supabase (PostgreSQL, Auth, Storage, Realtime, RPC) | `supabase/` |
| Documentation & runbooks | Markdown | `docs/` |

> All project documentation is written in English; the end-user product and UI
> copy are in Spanish (Colombia).

## The two innovative components

1. **Style Finder (`/recomendador`)** — 7 visual questions on an immersive dark
   interface whose halftone-dot background glows, follows the pointer, ripples
   with every answer and shifts palette. After an "AI-like" analysis animation
   it returns the **top 3 matching looks** (of 12 curated designs) with match %,
   reasons, palette and a direct **book this look** action.
2. **Smart agenda (`/agenda` + `/admin`)** — 30-minute slots inside an 8-hour
   weekday (09:00–13:00 / 14:00–18:00), Saturday 09:00–14:00, Sunday closed.
   Clients see live availability, book in 3 steps and attach up to 3 reference
   photos. Admins get a weekly board, KPIs, appointment detail with references,
   status management and time blocking. Double bookings are prevented in the
   UI, the demo store, the SQL RPC (advisory lock) and a GiST exclusion
   constraint.
3. **Email notifications** — if the client entered an email, the backend queues
   and sends five lifecycle messages: appointment created (awaiting confirmation),
   confirmed by admin, cancelled by admin, cancelled by client, and marked
   no-show. Delivery uses a Supabase Edge Function with Brevo or Resend; the live
   deployment uses Brevo and all five emails were verified as delivered
   (`docs/EMAIL_NOTIFICATIONS.md`, `docs/evidence/email-delivery-live.txt`).

## Quick start — web (demo mode, no credentials needed)

Requires Node 20+ (tested on Node 25 / npm 11).

```powershell
cd apps\web
npm install
npm run dev
# http://127.0.0.1:5173
```

With no `.env` the web app runs in **demo mode**: seeded services, demo agenda,
localStorage persistence and simulated real-time across tabs (`BroadcastChannel`).

| Demo action | How |
|---|---|
| Admin panel | http://127.0.0.1:5173/admin → passcode `lady2026` |
| Client lookup | http://127.0.0.1:5173/mis-citas → phone `300 123 4567` |
| Reset demo data | Clear site data / localStorage key `ladysspa_demo_v1` |
| Tests | `npm test` (24 tests) · `npm run build` · `npm run preview` |

Demo credentials and seeded people are fictional and only exist in demo mode.

## Quick start — Android app (demo mode)

Requires Flutter 3.29+ and Android SDK (see `apps/mobile/README.md`).

```powershell
cd apps\mobile
flutter pub get
flutter run                 # demo mode by default
flutter test                # 55 unit + widget tests
flutter analyze             # 0 issues
flutter build apk --debug   # -> build\app\outputs\flutter-apk\app-debug.apk
```

A debug APK already configured for the live Supabase backend is at
`apps/mobile/build/app/outputs/flutter-apk/app-debug.apk` (116.3 MiB, rebuilt
2026-12-18 with the email changes; build flags and SHA-256 in
`docs/evidence/flutter-apk.txt`). If drive `C:` is short on space,
point `GRADLE_USER_HOME` and `ANDROID_USER_HOME` to another drive before
building (see `apps/mobile/README.md`).

## Cloud mode (Supabase + Vercel)

Production instance is live at https://ladys-spa.vercel.app (Vercel project
`ladys-spa`, root directory `apps/web`, auto-deployed from `main`). The Supabase
project `fomwqnaoegjspigbqxys` already has the schema, seed, RLS, Storage bucket
and Realtime publication applied; the web project has the three client env vars
configured. An initial admin login (`admin@ladysspa.com`) was provisioned and
its password was handed to the owner separately; change it after first login.

To reproduce from scratch:

1. Create a Supabase project, run `supabase/migrations/20261217000100_init.sql`
   then `supabase/seed.sql` in the SQL Editor, and promote your admin user
   (`update public.profiles set role='admin' where id='<auth-user-id>';`).
   For email notifications, also run
   `supabase/migrations/20261218000100_email_notifications.sql`, enable
   `pg_net`, apply `supabase/cloud/20261218000200_email_dispatch.sql` (update
   project URL/key if not this project), deploy `send-appointment-email` and
   set the provider secrets — see `docs/EMAIL_NOTIFICATIONS.md`.
2. Web: create `apps/web/.env.local` from `.env.example`:
   ```env
   VITE_DATA_MODE=supabase
   VITE_SUPABASE_URL=https://<project-ref>.supabase.co
   VITE_SUPABASE_ANON_KEY=<anon-public-key>
   ```
   Deploy `apps/web` to Vercel (root directory `apps/web`, `vercel.json` included).
3. Android:
   ```powershell
   flutter build apk --release `
     --dart-define=DATA_MODE=supabase `
     --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co `
     --dart-define=SUPABASE_ANON_KEY=<anon-public-key>
   ```

Full instructions, smoke test and launch checklist: `docs/DEPLOYMENT.md`.
Database details and security model: `supabase/README.md`.

## Repository map

```
LADYSPA/
├── README.md
├── CREDITS.md                     # image sources and licenses
├── docs/
│   ├── PROJECT_BRIEF.md           # origin, assumptions, scope, success criteria
│   ├── REQUIREMENTS.md            # FR/NFR + business rules
│   ├── ARCHITECTURE.md            # system design, flows, security
│   ├── API_CONTRACT.md            # tables, RPCs, payloads, error handling
│   ├── DESIGN_SYSTEM.md           # visual language, tokens, quiz art direction
│   ├── RECOMMENDATION_ENGINE.md   # questions, 12 designs, weights, vectors
│   ├── DECISIONS.md               # ADR-001 … ADR-011
│   ├── EMAIL_NOTIFICATIONS.md     # 5 lifecycle emails: pipeline, providers, secrets, retries
│   ├── IMPLEMENTATION_PLAN.md     # tasks, weights, lifecycle, progress
│   ├── TEST_PLAN.md               # strategy and test matrix
│   ├── QA_REPORT.md               # executed tests and evidence
│   ├── DEPLOYMENT.md              # runbook (local, Supabase, Vercel, Android)
│   ├── STATUS.md                  # current status, gaps, next steps
│   ├── screenshots/               # curated desktop + mobile QA captures
│   └── evidence/                  # raw test/build/Lighthouse reports
├── supabase/
│   ├── migrations/20261217000100_init.sql
│   ├── migrations/20261218000100_email_notifications.sql
│   ├── cloud/20261218000200_email_dispatch.sql   # live pg_net → Edge Function trigger
│   ├── functions/send-appointment-email/        # Deno Edge Function (Resend/Brevo)
│   ├── functions/tests/email_function.test.mjs  # 134 offline checks
│   ├── seed.sql
│   ├── tests/                     # local stubs + 101-check SQL verification script
│   └── README.md
└── apps/
    ├── web/                       # React + Vite app (+ design generator script)
    └── mobile/                    # Flutter Android app
```

## Verification summary

| Check | Command | Result |
|---|---|---|
| Web unit tests (engine all 8,640 answer combinations + schedule rules) | `cd apps/web && npm test` | 24 passed |
| Web production build | `cd apps/web && npm run build` | success |
| SQL verification (seed, RPCs, concurrency, RLS, storage, realtime, email queue) | `python supabase/tests/verify_local.py` | **101 passed** |
| Email Edge Function tests (5 templates, XSS escaping, Resend/Brevo, retries, idempotency) | `node supabase/functions/tests/email_function.test.mjs` | **134 passed** |
| Web browser QA (desktop 1440 + mobile 390) | Playwright-core flow | see `docs/QA_REPORT.md` |
| Lighthouse landing page | in-app browser | 100 accessibility / 100 best practices / 100 SEO |
| Flutter static analysis | `cd apps/mobile && flutter analyze` | 0 issues |
| Flutter unit + widget tests | `cd apps/mobile && flutter test` | 55 passed |
| Android debug APK | `flutter build apk --debug` + Supabase dart-defines (with cache workaround) | `app-debug.apk` rebuilt, **cloud-configured**, 121,979,706 bytes (~116.3 MiB), SHA-256 `0708E614…6FC2D6CD` |
| Cloud production smoke (Vercel + Supabase) | Playwright on https://ladys-spa.vercel.app | admin login, booking + image upload, realtime admin, signed reference URL, confirm, lookup, cancel + realtime update — **passed**, 0 console errors; test data removed afterwards |
| Email notifications live | Supabase Cloud (migration + pg_net + Edge Function with Brevo) | **Deployed and delivering**: health shows `provider:"brevo", configured:true`; a live QA appointment traversed all five transitions (`created`, `confirmed`, `cancelled_by_customer`, `cancelled_by_admin`, `no_show`) — 5 `email_events` rows `sent` with provider ids and Brevo logged `requests` + `delivered` for each; QA appointment/events deleted |

A live Android-device / live Supabase-from-APK smoke test was not run here
because no emulator/device was connected; the web production instance and the
SQL/RLS contract it shares with the app were verified end-to-end. Steps are in
`docs/DEPLOYMENT.md`.

## Key assumptions

- One shared agenda (one service at a time), no online payments, guest checkout
  with phone lookup/cancel, 1-hour lead time, 60-day horizon.
- Real contact details, final prices and testimonials were not provided; demo
  placeholders are centralized (`apps/web/src/lib/site.ts`, native app
  equivalents, `supabase/seed.sql`).
- The 12 design cards are original in-repo SVG→PNG illustrations; photography is
  CC0/CC-BY (see `CREDITS.md`). Replace with real salon photos whenever available
  without changing code contracts.
