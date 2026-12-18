# Status Report — Lady's Spa

**As of:** 2026-12-18 · **Mode:** Adaptive (multi-role waves; orchestrator +
Flutter specialist) · **Active plan:** `docs/IMPLEMENTATION_PLAN.md`.

## 1. Live / delivered

| Deliverable | State | Where |
|---|---|---|
| Production website | **Live** (Vercel, auto-deploy from `main`) | https://ladys-spa.vercel.app |
| Source repository | **Pushed** (public, `main`) | https://github.com/csrl03/Ladys-Spa |
| Shared backend | **Provisioned** (migration + seed + RLS + RPCs + Storage + Realtime + email queue/dispatch + `send-appointment-email` Edge Function) | Supabase project `fomwqnaoegjspigbqxys` |
| Admin account | **Created**, email confirmed, role `admin` | `admin@ladysspa.com` — password delivered separately; change it after first login |
| Web app (landing, Style Finder, agenda, Mis citas, admin) | Done; demo + cloud modes verified; responsive desktop/mobile QA | `apps/web` |
| Android app (Flutter) | Done; `flutter analyze` 0 issues, 55/55 tests; debug APK rebuilt **cloud-configured** (121,979,706 bytes ≈ 116.3 MiB, Supabase URL + publishable key embedded, includes `cancelled_by='admin'` + email note) | `apps/mobile` + `docs/evidence/flutter-apk.txt` |
| Email notifications | **Live and delivering**: migration, `pg_net` dispatch trigger, Edge Function `send-appointment-email` and Brevo verified sender configured; all five lifecycle emails verified as delivered to a real inbox (`docs/evidence/email-delivery-live.txt`) | `docs/EMAIL_NOTIFICATIONS.md` |
| Local demo mode | Works without credentials | `cd apps/web && npm run dev` |
| Documentation | Brief, requirements, architecture, API contract, email guide, design system, engine spec, ADRs, plan, QA, deployment runbook, status, credits | `docs/`, `supabase/README.md`, `apps/mobile/README.md` |

## 2. Verification evidence

- Web unit tests: **24/24** (`docs/evidence/web-unit-tests.txt`).
- SQL verification on local PostgreSQL: **101/101** (`docs/evidence/sql-verification.txt`).
- Email Edge Function offline tests: **134/134** (`docs/evidence/email-function-tests.txt`).
- Web build: passes, route-split, no chunk warning (`docs/evidence/web-build.txt`).
- Playwright E2E (local demo; desktop 1440×900 + mobile 390×844): all tested
  flows pass, 0 console errors, 0 horizontal overflow, 22/22 images loaded.
- Lighthouse: landing **100/100/100**, Style Finder result **100/100/100**
  (`docs/evidence/lighthouse-*.json`).
- Flutter: `flutter analyze` 0 issues, `flutter test` 55/55, APK inspected
  (`docs/evidence/flutter-*.txt`).
- **Cloud production smoke on https://ladys-spa.vercel.app:** admin login,
  client booking + image upload, realtime admin update without reload, signed
  reference URL load, confirm, phone lookup, cancel + realtime update → **all
  passed, 0 errors** (`docs/evidence/cloud-smoke.txt`). Test data cleaned up.
- Curated screenshots: `docs/screenshots/`.
- **Live email delivery (Brevo):** health returns `{ ok:true, provider:"brevo",
  configured:true }`. A QA appointment driven through all five transitions
  (`created`, `confirmed`, `cancelled_by_customer`, `cancelled_by_admin`,
  `no_show`) produced 5 `email_events` rows with `status='sent'`, `attempts=1`
  and provider message ids; Brevo logged `requests` + `delivered` for each; QA
  appointment/events removed (`docs/evidence/email-delivery-live.txt`, earlier
  pre-key pipeline check in `docs/evidence/email-pipeline-live.txt`).

## 3. Configuration now in place

| Service | Configuration |
|---|---|
| Supabase | Project ref `fomwqnaoegjspigbqxys`; publishable key `sb_publishable_3PI8jQ3KKeNRn7ypfH_m4Q_P4jB1Zvu`. Migration + seed applied via SQL Editor. Bucket `appointment-references` private, 5 MB, JPEG/PNG/WebP. Realtime on `calendar_occupancy` + `schedule_blocks`. |
| Vercel | Project `ladys-spa`, root `apps/web`, preset from `vercel.json` (Vite), env vars `VITE_DATA_MODE=supabase`, `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` (publishable key) set for Production + Preview. First build/deploy ready in 17 s. |
| GitHub | `csrl03/Ladys-Spa`, branch `main`, Vercel GitHub app access granted, concise technical repo description + README. |
| Android | Debug APK is **cloud-configured** (`DATA_MODE=supabase`, project URL + publishable key embedded; SHA-256 `0708E614…6FC2D6CD`). Rebuild with the same dart-defines for any new environment. |
| Email | Edge Function `send-appointment-email` deployed (`--no-verify-jwt`), `pg_net` dispatch trigger active, health returns `{ ok:true, provider:"brevo", configured:true }`. Brevo provider secrets set in Supabase (`EMAIL_PROVIDER`, `BREVO_API_KEY`, `EMAIL_FROM`, `EMAIL_REPLY_TO`, `APP_URL`); verified sender active in Brevo; API-key IP blocking disabled so Edge Function egress can call Brevo. |

## 4. Pending owner actions

| Item | Why / action |
|---|---|
| Admin identity | Temporary admin is `admin@ladysspa.com` with a generated password sent in chat. Change the password and, if desired, the email to the owner's real inbox in **Supabase → Authentication → Users**. |
| Device run of Android app | Cloud-configured APK is built (121,979,706 bytes, `apps/mobile/build/app/outputs/flutter-apk/app-debug.apk`). Install it on a physical Android device and test Home → Style Finder → Agenda (photo upload) → Admin. No emulator/device was connected here. |
| Real business data | Replace WhatsApp `+57 300 123 4567`, `hola@ladysspa.co`, `@ladysspa`, “Dirección por confirmar · Colombia”, final prices/hours, testimonials, legal/privacy text (`apps/web/src/lib/site.ts`, `apps/mobile/lib/data/site.dart`, `supabase/seed.sql` if prices change). |
| Android release signing | Generate upload keystore, add signing config, build `appbundle`, Play Console listing (APK currently debug-signed). |
| Hardening before promotion | Edge rate limiting/Turnstile on booking/lookup, orphan `references/` cleanup job, optional monitoring/Sentry, custom domain if wanted (`ladys-spa.vercel.app` is live). |

## 5. Known limitations / notes

- **Demo mode is local per client:** web uses `localStorage` (`ladysspa_demo_v1`)
  and Flutter uses SharedPreferences (`ladysspa_demo_flutter_v1`). They share
  seed logic, not live data. Production web is connected to Supabase; the
  current debug APK is also built with cloud flags (`DATA_MODE=supabase`) but awaits a device run.
- **Style Finder is deterministic** (weighted 100-point scoring over 12 designs,
  exhaustive 8,640-answer check), wrapped in the animated “AI-like” experience.
- **Email delivery active via Brevo:** all five lifecycle events (created,
  confirmed, cancelled by admin, cancelled by customer, no-show) are queued only
  when the customer entered a valid email, snapshotted and dispatched; live
  delivery was verified. The current `EMAIL_FROM` uses a verified individual
  sender address in Brevo; verifying a Lady's Spa domain later is recommended
  for branding/reputation (update `EMAIL_FROM`/`EMAIL_REPLY_TO` secrets). Keep
  Brevo API-key IP blocking disabled for Edge Function sends; demo mode does not
  send real email.
- **Rate limiting** relies on Supabase/Vercel platform limits; no custom
  per-phone/IP throttle is implemented in-app yet.
- **Images:** 12 design cards are original in-repo SVG→PNG illustrations;
  photography is CC0/CC-BY (`CREDITS.md`).
- **Vercel/GitHub setup notes:** linking the Vercel login connection to GitHub
  and accepting Vercel GitHub App's requested permissions update was required;
  repo + project are linked now, so pushes to `main` trigger automatic deploys.
- **Android build notes:** debug APK was built after redirecting Gradle/Android
  user homes off the full `C:` drive and pinning NDK `27.1.12297006`.

## 6. Recommended next steps

1. Change the temporary admin credentials to the owner's real inbox/password.
2. Install the cloud-mode APK on a phone; test one booking + image picker flow
   and confirm in the admin panel (and observe the emails).
3. Replace placeholders and legal copy; decide on a custom domain and verified
   Brevo sender domain (optional).
4. Add edge rate limiting + orphan upload cleanup before public promotion.
5. Prepare release signing / Play Store listing if publishing.
