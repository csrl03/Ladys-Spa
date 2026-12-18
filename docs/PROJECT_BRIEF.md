# Project Brief — Lady's Spa

## 1. Origin and problem

Lady's Spa is a beauty studio (manicure, pedicure, aesthetic treatments and eyebrow
definition) that currently manages appointments through phone calls and social
media messages. The business idea document (`Lady_Spa_Idea_de_Negocio.docx/pdf`)
defines the need for an Android app and a website that:

- let clients book appointments with **real-time availability**;
- send **reference images** of the desired nail design with the booking;
- offer **personalized nail design recommendations** through a visual quiz;
- give the administrator one place to control the agenda and avoid double bookings.

## 2. Product

A consistent cross-platform product with two front ends and one shared backend:

| Piece | Technology | Deployment target |
|---|---|---|
| Marketing site + booking + quiz + admin | React + Vite + TypeScript | Vercel |
| Android app | Flutter (Dart) | APK / Google Play (later) |
| Shared backend | Supabase (PostgreSQL, Auth, Storage, Realtime, RPC) | Supabase Cloud |

Both front ends talk to the same Supabase project and use the same seed data,
brand system, schedule rules and recommendation logic.

## 3. Innovative components (mandatory)

1. **Interactive Style Finder ("Cuestionario")** — 7 visual questions in an
   immersive dark interface with a reactive halftone-dot background (glows,
   pointer light, click ripples, palette shifts per answer). It ends with an
   "AI-like" analysis animation and three curated design recommendations with
   match percentage, reasons, palette and a direct booking action.
2. **Smart agenda** — shared real-time calendar. Clients see free/occupied slots
   for an 8-hour working day adjusted on weekends; the administrator sees the
   week, manages statuses and blocks time. Every booking captures customer data
   and up to 3 optional reference images.

## 4. Visual direction

- **Main surfaces:** soft blush/ivory, editorial thin serif display type
  (Cormorant Garamond), clean geometric sans (Manrope), deep plum ink, signature
  magenta accent, generous white space, arched frames and floral ornaments.
  Inspired by `inspiracion_LadysSpa.jpg` and `plantilla_estilo_inspiracion.jpg`.
- **Brand mark:** the supplied neon logo (`ladysspa_logo.jpg`) cropped to a
  circular medallion, used as a seal on light surfaces and as the app icon.
- **Style Finder:** night background with a glowing RGB halftone dot field,
  inspired by `fondo_cuestionario_referencia.png`.

## 5. Assumptions (changeable without affecting architecture)

| Topic | Assumption |
|---|---|
| Cloud provider | Supabase (chosen over Firebase/Railway for relational integrity, RLS, realtime and SQL RPCs in one place). |
| Business schedule | Mon–Fri 09:00–13:00 and 14:00–18:00 (8 working hours), Sat 09:00–14:00 (5 hours), Sun closed. Configurable in `business_hours`. |
| Slot granularity | 30 minutes; service duration determines the occupied block. |
| Booking rules | Guest checkout (no account needed), minimum 1 hour lead time, up to 60 days ahead, one shared agenda (one simultaneous service). |
| Currency / locale | COP, Colombia, `America/Bogota`, Spanish UI. |
| Contact details | Placeholder WhatsApp, Instagram, email and address; centralized in `apps/web/src/lib/site.ts` and `supabase/seed.sql`. |
| Payments | Out of scope: bookings are confirmed in person/WhatsApp; no online payments. |
| Notifications | Out of scope for v1 (documented as next step: Edge Function + WhatsApp/email). |
| Testimonials | Demo copy for the prototype; replace with real client reviews before launch. |
| Admin auth | Supabase email/password + `profiles.role = 'admin'` in cloud mode; passcode `lady2026` only in local demo mode. |
| Demo mode | If no Supabase credentials are provided, the web app and app use an embedded local backend with seeded data, persistence and simulated real-time, so everything works offline for review. |

## 6. Out of scope (v1)

Online payments, multi-branch/multi-staff assignment, push notifications, loyalty
points, store/product sales, automated WhatsApp bot, iOS build, tax invoicing.

## 7. Authorization and language

The user asked to develop the project with the described scope and stack. Since
the request is detailed and self-contained, the orchestrator proceeded under the
stated assumptions without blocking; changes remain documented in
`docs/DECISIONS.md`. All project artifacts are in English; end-user UI copy and
chat communication are in Spanish.

## 8. Success criteria

1. Landing, Style Finder, agenda, "mis citas" and admin views work on desktop and
   mobile web without console errors.
2. Quiz produces deterministic, plausible top-3 recommendations for any answer
   combination, with design visuals and a booking handoff.
3. A booking made on web appears in admin in real time (demo: across tabs; cloud:
   Supabase Realtime) and blocks the slot for other clients.
4. Reference images are validated (type, size, count) and visible to the admin.
5. Flutter app compiles/analyzes cleanly and covers home, quiz, booking, lookup.
6. SQL migration + seed encode the same rules, RLS and concurrency protection.
7. Documentation explains local run, cloud setup, Vercel deploy, demo credentials
   and verification evidence.
