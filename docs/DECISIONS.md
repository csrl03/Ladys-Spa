# Decisions (ADR log) — Lady's Spa

## ADR-001 — Shared backend: Supabase over Firebase or Railway
**Status:** accepted (2026-12-17).
**Context:** One backend/database shared by React web and Flutter Android;
realtime agenda, image uploads, basic security, student scope.
**Decision:** Supabase (PostgreSQL 15+, Auth, Storage, Realtime, RPC).
**Why:** relational data + exclusion constraint for double-booking, RLS, SQL
functions for transactional booking, generous free tier, official JS and Flutter
SDKs. Firebase would push logic to Cloud Functions and lacks relational
constraints; Railway would require building an API server.
**Consequences:** vendor dependency on Supabase; local demo adapter keeps the
project reviewable without cloud credentials.

## ADR-002 — Web stack: React + Vite + TypeScript, deployed on Vercel
**Status:** accepted.
**Decision:** React 18 + React Router 6 + Vite + TypeScript strict; custom CSS
design tokens instead of a UI framework; `@fontsource` bundling.
**Why:** fast builds, simple Vercel deployment, full design control needed for
the editorial look and custom quiz canvas.

## ADR-003 — Android: Flutter
**Status:** accepted.
**Decision:** Flutter 3.29 / Dart 3.7, Material 3 base with custom theme.
**Why:** user proposal, single codebase, strong custom painting for the quiz
background, official Supabase SDK.

## ADR-004 — Demo mode + cloud mode behind one backend interface
**Status:** accepted.
**Context:** No Supabase project credentials are available at build time; the
project must be graded/demoed and is a university deliverable.
**Decision:** `demo` default if no env vars; identical seed data and rules in SQL,
TypeScript and Dart; switch to `supabase` with env/dart-defines.
**Consequences:** two implementations to keep in sync; documented contract and
shared test vectors mitigate drift. A visible "Modo demo" badge informs reviewers.

## ADR-005 — Guest checkout, phone-based lookup, admin via Auth role
**Status:** accepted.
**Decision:** Customers book without creating an account; consult/cancel via
phone. Admin signs in with Supabase email/password and `profiles.role='admin'`;
demo uses passcode `lady2026`.
**Why:** minimizes friction (target users book quickly) and matches the PDF's
focus. Privacy trade-off mitigated by exact-phone match and cancel window.

## ADR-006 — One shared agenda with 30-min slots
**Status:** accepted.
**Decision:** Single resource calendar; schedule stored in `business_hours`
(weekdays 8h split 09–13 / 14–18, Sat 09–14, Sun closed); 30-min grid; service
duration sets block; 1h lead time; 60-day horizon.
**Why:** matches "franja de 8h diaria ajustada a fines de semana" and is
configurable via DB.

## ADR-007 — Style Finder is deterministic and explainable
**Status:** accepted.
**Decision:** Rule-based weighted scoring over 12 curated designs, 7 questions;
no external AI API. Immersive canvas + analysis animation gives the "AI-like"
experience; results explain why they match.
**Why:** zero cost/latency, predictable for tests, no API keys, privacy; can be
replaced by a model later behind the same output contract.

## ADR-008 — Design visuals as generated SVG illustrations, photography CC0
**Status:** accepted.
**Context:** Image-generation credits unavailable; stock search blocked on most
sites; need original, consistent, licensable visuals for 12 looks.
**Decision:** Custom illustrated nail-art cards generated as SVG and rasterized
to PNG (900×1125), bundled and reused by web and Flutter. Hero/ambience photos
are CC0 assets downloaded from Openverse-indexed sources (see `CREDITS.md`).
**Consequences:** distinct illustrated gallery (not photo-real); replaces easily
with real salon photos later.

## ADR-009 — Public occupancy table without PII
**Status:** accepted.
**Decision:** Maintain `calendar_occupancy` via trigger and publish it to
Realtime; clients refetch availability through RPC instead of subscribing to
appointments.
**Why:** enables live updates without exposing customer names/phones.

## ADR-011 — Email notifications: DB queue + pg_net + Edge Function + provider API
**Status:** accepted (2026-12-18), extended at the user's request; live delivery
verified with Brevo on 2026-12-18.
**Context:** Clients who enter an email must receive at least five lifecycle
messages (created, confirmed, admin-cancelled, self-cancelled, no-show), from
the shared backend for web and Android.
**Decision:** `appointments` gains `cancelled_by`; a trigger snapshots each
transition into an admin-only `email_events` queue (unique per appointment +
event type); a pg_net trigger dispatches event UUIDs to a Deno Edge Function
deployed with `--no-verify-jwt`; the function renders branded HTML/plain text
and sends via **Resend or Brevo** (selected by secrets), recording
status/attempts/provider id/error. Web/Flutter admin updates send
`cancelled_by='admin'`; `cancel_appointment` sets `'customer'`. Demo mode does
not send real email (UI notes conditional on cloud mode).
**Why:** keeps the five emails transactional and consistent across clients,
avoids client-side email logic, isolates provider credentials in server
secrets, and makes delivery observable/retryable. Provider abstraction lets the
owner use Resend (best with own domain) or Brevo (single-sender verification
suits a project without a domain).
**Consequences:** requires one provider API key + verified sender, a project
environment for the Edge Function, and pg_net on the Supabase project. Function
endpoint is public but only accepts random event UUIDs, is idempotent, and can
optionally require `EMAIL_WEBHOOK_SECRET`. The live project uses Brevo with
secrets set in Supabase, API-key IP blocking off (Edge Function egress IPs are
dynamic) and a verified individual sender; a verified Lady's Spa domain can
replace `EMAIL_FROM` later.

## ADR-010 — Contact placeholders centralized
**Status:** accepted.
**Decision:** WhatsApp number, Instagram, email and physical address are
placeholders in `site.ts`/`seed.sql` because the idea document does not provide
real ones. They are listed as launch blockers in `docs/DEPLOYMENT.md`.
