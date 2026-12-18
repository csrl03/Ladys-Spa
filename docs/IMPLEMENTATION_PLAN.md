# Implementation Plan — Lady's Spa

Lifecycle: `READY → IN_PROGRESS → READY_FOR_REVIEW → DONE | REJECTED`.
Weights: 1 trivial … 5 large. Progress = done weight / total weight.

## Complexity assessment

| Dimension | Score (0–2) | Rationale |
|---|---|---|
| Scope | 2 | Two clients + backend + admin + docs. |
| Specialization | 2 | Visual design, canvas animation, React, Flutter, SQL/RLS. |
| Uncertainty | 1 | Stack and requirements are explicit; cloud credentials absent. |
| Dependencies | 1 | Local tools present; cloud deploy needs user accounts. |
| Risk / validation | 2 | Double-booking integrity, PII, uploads, cross-platform parity. |
| **Total** | **8 / 10** | **Mode: multi-role waves, max 2 concurrent executors.** |

Team: Orchestrator/lead (web, backend, design, integration) + Flutter
specialist (subagent, mobile) + reviewer pass by orchestrator (QA of both).

## Tasks

| ID | Task | Owner | Priority | Depends on | Weight | Status |
|---|---|---|---|---|---|---|
| T-01 | Baseline docs: brief, requirements, architecture, API contract, design system, recommendation spec, ADRs | Orchestrator | P0 | — | 2 | DONE |
| T-02 | Process brand assets: circular logo, favicons, photography selection, credits | Orchestrator | P0 | — | 1 | DONE |
| T-03 | Generate 12 design illustration cards (SVG → PNG) + app icon | Orchestrator | P0 | T-02 | 2 | DONE |
| T-04 | Supabase migration, seed, RLS, RPCs, storage policies | Orchestrator | P0 | T-01 | 4 | DONE |
| T-05 | Web core: Vite scaffold, tokens/global CSS, types, seed, schedule, recommendation, backend interface + demo backend | Orchestrator | P0 | T-01 | 4 | DONE |
| T-06 | Web landing page (hero, services, quiz banner, gallery, contact) | Orchestrator | P0 | T-02, T-03, T-05 | 4 | DONE |
| T-07 | Web Style Finder page + canvas background + results | Orchestrator | P0 | T-03, T-05 | 5 | DONE |
| T-08 | Web agenda booking flow + reference uploads + confirmation | Orchestrator | P0 | T-05 | 5 | DONE |
| T-09 | Web "Mis citas" lookup/cancel | Orchestrator | P1 | T-05 | 2 | DONE |
| T-10 | Web admin login + week board + detail sheet + blocks | Orchestrator | P0 | T-05 | 5 | DONE |
| T-11 | Supabase backend adapter + realtime + storage | Orchestrator | P0 | T-04, T-05 | 3 | DONE |
| T-12 | Flutter app (theme, home, quiz + painter, booking, my appointments, demo + Supabase backends, icon) | Mobile specialist / Orchestrator review | P0 | T-01, T-02, T-03 | 5 | DONE |
| T-13 | Unit tests (recommendation, schedule) + SQL verification + builds (`npm run build`, `flutter analyze`, APK if toolchain allows) | Orchestrator | P0 | T-04..T-12 | 3 | DONE |
| T-14 | Visual QA with real browser screenshots (desktop + mobile), fix issues | Orchestrator | P0 | T-06..T-10 | 3 | DONE |
| T-15 | Deployment runbook, README, credits, QA report, status | Orchestrator | P1 | all | 2 | DONE |
| T-16 | Cloud go-live: push GitHub repo, apply Supabase migration/seed, provision admin, import + deploy web on Vercel, live cloud smoke test, cleanup | Orchestrator | P0 | T-04, T-11, T-15 | 4 | DONE |
| T-17 | Email notifications: `cancelled_by` + `email_events` migration, enqueue trigger, cancel/admin RPC updates, pg_net dispatch, Edge Function (Resend/Brevo templates for 5 events), local SQL + function tests, live deploy | Orchestrator | P0 | T-16 | 4 | DONE |
| T-18 | Configure email provider credentials + verified sender in Supabase secrets, run live delivery test and confirm all 5 emails | Orchestrator + owner credential | P0 | T-17 | 2 | DONE |

## Waves

1. **Wave 1 (parallel):** T-01..T-05 foundation; T-12 starts once T-01 plus shared
   assets/seed are ready.
2. **Wave 2:** T-06 → T-07 → T-08 → T-09 → T-10 → T-11.
3. **Wave 3:** T-13, T-14; corrections; T-15.

## Progress snapshot (2026-12-17)

Computed with the orchestrator progress calculator from the table above:

- **Weighted progress: 100.0 % — 60 / 60 weight, 18 / 18 tasks DONE.**
- **Email extension (2026-12-18):** T-17 and T-18 both DONE (weights 4 + 2) —
  migration, pg_net dispatch, Edge Function, client `cancelled_by` updates, and
  live Brevo delivery verified for all five lifecycle events (5 emails
  `delivered` in Brevo logs; QA data cleaned).
- Evidence: `docs/QA_REPORT.md`, `docs/evidence/` and `docs/screenshots/`.
- Acceptance review performed by the orchestrator: SQL re-run locally
  (101/101 after email migration, plus 134/134 Edge Function checks), Vitest (24/24), production build, Playwright desktop/mobile flows,
  Lighthouse 100/100/100, independent re-run of `flutter analyze` (0 issues),
  `flutter test` (55/55), APK inspection (`aapt dump badging`), plus the
  2026-12-18 cloud go-live (GitHub push, Supabase migration + seed, Vercel
  production deploy and live cloud smoke test — `docs/evidence/cloud-smoke.txt`)
  and the live email pipeline check (`docs/evidence/email-pipeline-live.txt`)
  plus live Brevo delivery verification of all five emails
  (`docs/evidence/email-delivery-live.txt`). The cloud-configured debug APK was
  rebuilt with the email client changes on 2026-12-18 (121,979,706 bytes,
  SHA-256 `0708E614…6FC2D6CD`).
- Remaining items are owner/device actions, not unfinished build scope:
  change the temporary admin credentials, test the cloud APK on a physical
  Android device, replace contact/price/legal placeholders, optionally verify a
  custom domain for the sender address, and add edge rate limiting/cleanup
  before promotion (see `docs/STATUS.md` and `docs/DEPLOYMENT.md`).

Cloud deployment was executed on 2026-12-18 (GitHub + Supabase + Vercel); see
`docs/evidence/cloud-smoke.txt` and `docs/QA_REPORT.md` §8.
