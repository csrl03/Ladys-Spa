# Deployment & Operations Runbook — Lady's Spa

The product is fully runnable locally in **demo mode** with zero credentials.
The cloud stack is also **provisioned and live** (see the record below).
Follow this runbook to reproduce, operate or redeploy it.

## 0.1 Current production record (2026-12-18)

| Piece | Provisioned state |
|---|---|
| GitHub | `https://github.com/csrl03/Ladys-Spa` (public, `main`), concise platform description on the repo + README. |
| Supabase | Project ref `fomwqnaoegjspigbqxys` (`https://fomwqnaoegjspigbqxys.supabase.co`). Migration + seed applied through SQL Editor; 7 services, 11 business-hour rows and all RPC/RLS/Storage objects live. Email extension applied too: `20261218000100_email_notifications.sql` (`cancelled_by`, `email_events`, enqueue trigger, updated `cancel_appointment`), `pg_net` enabled and `cloud/20261218000200_email_dispatch.sql` trigger created. Admin account `admin@ladysspa.com` created, auto-confirmed and promoted to `profiles.role='admin'`; password delivered separately (not in git). Publishable key is the only client key. |
| Vercel | Project `ladys-spa` (team `csrl03s-projects`), root `apps/web`, framework Vite/`vercel.json`, auto-deploys on push to `main`. Production: **https://ladys-spa.vercel.app**. Env vars (Production + Preview): `VITE_DATA_MODE=supabase`, `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` (publishable key). First deploy: **Ready in 17 s**. |
| GitHub ↔ Vercel | Vercel login connected to GitHub + Vercel GitHub App permissions updated; repository imported from `csrl03/Ladys-Spa` `main` / `apps/web`. |
| Cloud smoke test | Passed on production with 0 console errors: admin login → client booking (Manicura Spa, reference JPEG uploaded to private bucket) → new appointment appeared on admin board **without reload** → signed reference image loaded → confirm → client phone lookup → cancel → admin modal/row updated to *Cancelada* live. Test row + uploaded object deleted afterwards. |
| Android | Debug APK at `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk` is **cloud-configured** (`DATA_MODE=supabase` + project URL + publishable key embedded; 121,979,706 bytes ≈ 116.3 MiB, SHA-256 `0708E614…6FC2D6CD`, rebuilt 2026-12-18 with the email changes); no emulator/device was connected for an interactive run. |
| Email notifications | Edge Function `send-appointment-email` deployed (`--no-verify-jwt --use-api`) with Brevo secrets in Supabase; health returns `{ ok:true, provider:"brevo", configured:true }`. Live QA appointment through all five transitions: 5 `email_events` rows `sent` (`attempts=1`, provider ids), Brevo logged `requests` + `delivered` for every message; QA row/events deleted. Brevo API-key IP blocking disabled so Edge Function egress is accepted. See `docs/EMAIL_NOTIFICATIONS.md` and `docs/evidence/email-delivery-live.txt`. |

Remaining owner actions: change the admin email/password to the owner's real
inbox/password, replace contact/price/legal placeholders, install the
cloud-configured Android APK on a device, optionally verify a Lady's Spa domain
for the email sender (currently a verified individual sender in Brevo), and add
edge rate limiting/cleanup before public promotion.

## 0. Prerequisites

| Tool / account | Version / notes |
|---|---|
| Node.js + npm | Node 20+ (verified with Node 25 / npm 11) |
| Supabase account | Free tier is enough for the university demo |
| Vercel account | Hobby tier; GitHub/GitLab repo or Vercel CLI |
| Flutter + Android SDK | Flutter 3.29.3 / Dart 3.7 (see `apps/mobile/README.md`) |
| Optional: Supabase CLI / PostgreSQL client | For CLI migrations or seed |

## 1. Run locally in demo mode (recommended first look)

```powershell
cd apps\web
npm install
npm run dev          # http://127.0.0.1:5173
```

- No `.env` is needed: the app auto-selects demo mode when Supabase variables
  are absent.
- Demo admin: `/admin` → passcode `lady2026`.
- Demo client lookup: `/mis-citas` → phone `300 123 4567`.
- Demo data lives in `localStorage` (`ladysspa_demo_v1`); real-time across tabs
  uses `BroadcastChannel` + `storage` events. Clear site data to re-seed.
- Tests: `npm test` (Vitest) · production build: `npm run build` + `npm run preview`.

Android app in demo mode:

```powershell
cd apps\mobile
flutter pub get
flutter run                         # demo mode is the default
```

## 2. Provision Supabase Cloud

1. Create a project (note region, database password, project URL and anon key).
2. In **SQL Editor**, run `supabase/migrations/20261217000100_init.sql`, then
   `supabase/seed.sql`. Details and verification queries: `supabase/README.md`.
2b. For email notifications, run
   `supabase/migrations/20261218000100_email_notifications.sql`; enable
   `pg_net` and run `supabase/cloud/20261218000200_email_dispatch.sql`; deploy
   `send-appointment-email` and set provider secrets (see `docs/EMAIL_NOTIFICATIONS.md`).
   The dispatch file contains the project URL + publishable key, so update both
   if reusing it on a different project.
3. Create the admin user in **Authentication → Users → Add user** (auto-confirm)
   and promote it:
   ```sql
   update public.profiles set role = 'admin'
   where id = '<AUTH_USER_UUID>';
   ```
4. Check the private bucket `appointment-references` exists with the 5 MB /
   JPEG-PNG-WebP limits and that realtime includes `calendar_occupancy` and
   `schedule_blocks`.
5. Optional: run `python supabase/tests/verify_local.py` against a local
   throwaway PostgreSQL first (101 checks; see `supabase/README.md`).

## 3. Deploy the web app to Vercel

### Option A — Dashboard (Git integration)

1. Push the repository to GitHub.
2. Vercel → **Add New → Project** → import the repo.
3. **Root Directory:** `apps/web` (important in this monorepo).
4. Framework preset: Vite. Build command `npm run build`; output `dist`.
   `apps/web/vercel.json` already adds the SPA rewrite to `/index.html`.
5. Environment variables (Production + Preview):
   | Key | Value |
   |---|---|
   | `VITE_DATA_MODE` | `supabase` |
   | `VITE_SUPABASE_URL` | `https://<project-ref>.supabase.co` |
   | `VITE_SUPABASE_ANON_KEY` | anon public key |
6. Deploy. Every push redeploys; previews inherit the variables.

### Option B — Vercel CLI

```powershell
npm install -g vercel
cd apps\web
vercel login
vercel link
vercel env add VITE_DATA_MODE production        # supabase
vercel env add VITE_SUPABASE_URL production     # https://<ref>.supabase.co
vercel env add VITE_SUPABASE_ANON_KEY production
vercel --prod
```

### Post-deploy smoke test (10 minutes)

1. Open `/recomendador` → answer 7 questions → result shows top-3 designs →
   "Agendar este look" preselects the look/service in `/agenda`.
2. Book on web with one reference image → confirmation shows code; slot becomes
   occupied after reload.
3. Open `/admin` on another device → sign in with the admin email/password →
   the booking appears within a second (Realtime); reference image opens via
   signed URL.
4. Change status to Confirmada / Atendida / Cancelada; block a slot, verify it
   disappears on the booking calendar, then delete the block.
5. `/mis-citas` → phone lookup → cancel an appointment >2h ahead → slot frees
   up and admin updates live.
6. Book from the Android app (cloud build) → verify same admin agenda and that
   web/admin see each other's changes.
7. Verify anon direct REST access to `/rest/v1/appointments` is denied and the
   service_role key is nowhere in client bundles.

## 4. Build and distribute the Android app

Demo APK:

```powershell
cd apps\mobile
flutter build apk --debug
# or: flutter build apk --release --dart-define=DATA_MODE=demo
```

Cloud build (same Supabase project as web):

```powershell
flutter build apk --release `
  --dart-define=DATA_MODE=supabase `
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=<anon-key>
```

- On low-disk Windows machines, redirect Gradle/Android caches before building:
  ```powershell
  $env:GRADLE_USER_HOME='E:\gradle_home_ladysspa'
  $env:ANDROID_USER_HOME='E:\android_user_home_ladysspa'
  flutter build apk --debug
  ```
  `android/app/build.gradle.kts` pins `ndkVersion = "27.1.12297006"` (the NDK
  fully installed on the original build machine; revert to
  `flutter.ndkVersion` if your default NDK is complete). A built debug APK configured for the live Supabase backend
  (121,979,706 bytes ≈ 116.3 MiB, SHA-256 `0708E61478569CD90E08B08469033510EC1314FC16D961709CC5FE467FC2D6CD`)
  is in `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`.
- Output: `build/app/outputs/flutter-apk/app-release.apk` (or `app-debug.apk`).
- The anon key is bundled by design (RLS protects data); never bundle the
  service_role key.
- Release signing: create an upload keystore, configure
  `android/key.properties` + signing config in `android/app/build.gradle.kts`
  (kept out of git via `.gitignore`), then build `appbundle` for Play Store.
- Versioning: bump `version:` in `pubspec.yaml` (`1.0.0+1`).

## 5. Custom domain, PWA and polish

- Add the domain in Vercel → Domains; enforce HTTPS.
- Update placeholders before launch (see `apps/web/src/lib/site.ts` and
  `apps/mobile/lib/core/site.dart` if present): WhatsApp number, Instagram,
  email, address/city, prices, service descriptions, admin credentials,
  testimonials and demo copy, `<title>`/OG tags, `robots.txt` sitemap.
- Optional: add Open Graph image (`og:image` 1200×630) and a `sitemap.xml`.

## 6. Monitoring & maintenance

| Topic | Action |
|---|---|
| Web errors | Vercel → Project → Logs / Analytics; add Sentry if desired. |
| API / DB | Supabase → Reports, Logs, Advisors (fix security/performance warnings). |
| Email notifications | Query `public.email_events` for `pending`/`failed` rows and errors; retry an event by POSTing `{event_id}` to `send-appointment-email`; logs are admin-only. Runbook: `docs/EMAIL_NOTIFICATIONS.md`. |
| Backups | Enable PITR on paid plans; manual backup before schema changes. |
| Storage cleanup | Scheduled job for orphan objects under `references/` not referenced in `appointment_references` (24h threshold). |
| Rate limiting | Add Vercel/Cloudflare edge rate limits or Turnstile to booking/lookup endpoints before heavy public traffic. |
| Supabase free tier | Projects pause after 7 days of inactivity — open the dashboard before demos. |
| Dependency updates | `npm audit`, Dependabot, `flutter pub outdated`, Supabase SDK upgrades. |
| Rollback | Vercel: instant rollback to previous deployment. DB: forward-only migrations; restore backup/PITR for destructive mistakes. |

## 7. Launch blockers / placeholders

- [ ] Optional branding: verify a Lady's Spa sender domain in Brevo and update
      `EMAIL_FROM`/`EMAIL_REPLY_TO` (currently a verified individual sender; live
      delivery of all five emails confirmed).
- [ ] Real WhatsApp number, Instagram, email, city and street address.
- [ ] Confirm final service catalog, prices and opening hours with the owner.
- [ ] Replace demo testimonials with consented real reviews (or remove them).
- [ ] Privacy notice / data-processing policy text (Ley 1581 de 2012) reviewed
      by the owner; consent checkbox currently references the law generically.
- [ ] Production admin account created; demo passcode path never enabled in cloud
      mode (it is only used when `DATA_MODE=demo`).
- [ ] Domain, OG image, analytics and monitoring chosen.
- [ ] Android release keystore + Play Console listing (if publishing).
