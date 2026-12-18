# Requirements — Lady's Spa

## Functional requirements

| ID | Requirement | Priority | Acceptance criteria |
|---|---|---|---|
| FR-01 | Public landing page with brand, hero, services, differentiators, quiz CTA, gallery, contact and hours. | Must | Sections render from shared service data; navigation works on mobile and desktop. |
| FR-02 | Service catalog with duration and price in COP. | Must | At least 7 seeded services, read from backend (demo or Supabase). |
| FR-03 | Style Finder quiz with visual questions (service, occasion, length, shape, palette, finish, detail level). | Must | 7 questions, one answer each; back navigation and restart work; keyboard accessible. |
| FR-04 | Reactive background in quiz: halftone dot glows, pointer influence, click ripple/wave, palette change per answer. | Must | Canvas animates smoothly; clicking an option visibly pulses and shifts the palette; reduced-motion respected. |
| FR-05 | Recommendation result: analysis animation, top-3 looks, match %, reasons, palette, design visuals, booking CTA. | Must | Deterministic output; all designs reachable; CTA preselects service/look in agenda. |
| FR-06 | Availability calendar for a service: month summary and slots for selected day. | Must | Respects business hours, duration, 30-min grid, 1h lead time, 60-day horizon, existing bookings and blocked slots. |
| FR-07 | Booking form: name, phone, email, notes, up to 3 reference images, consent. | Must | Field validation in Spanish; files JPEG/PNG/WebP ≤ 5 MB; confirmation returns code and status `pending`. |
| FR-08 | Conflict prevention: two clients cannot hold the same slot. | Must | Demo re-checks at submit; Supabase uses advisory lock + exclusion constraint; error shown and slots refreshed. |
| FR-09 | Lookup and cancellation by phone ("Mis citas"). | Should | Phone lookup returns only matching appointments; active appointment > 2h away can be cancelled. |
| FR-10 | Admin login and agenda. | Must | Demo passcode or Supabase admin role; week calendar, KPIs, appointment detail with reference images, status transitions. |
| FR-11 | Admin blocking of dates/times. | Must | Create/delete blocks; blocked slots disappear from client availability. |
| FR-12 | Real-time updates. | Must | Client availability and admin agenda refresh on booking/status/block changes (demo: BroadcastChannel/storage; cloud: Supabase Realtime + refetch). |
| FR-13 | Android app with Home, Style Finder, Agenda/booking and My appointments. | Must | `flutter analyze` passes; core flows work in demo mode and cloud mode uses the same RPC contract. |
| FR-14 | Consistent brand across web and app. | Must | Shared palette, type, circular logo, illustrations and Spanish copy. |
| FR-15 | Email notifications for appointment lifecycle: created (awaiting confirmation), confirmed by admin, cancelled by admin, cancelled by customer, and marked no-show. | Must | Email sent only when a valid customer email exists; queue snapshot per event; idempotent per appointment/event type; admin cancel vs customer cancel distinguished; delivery attempts/errors logged; retryable. |

## Non-functional requirements

| ID | Requirement |
|---|---|
| NFR-01 | Responsive from 360 px to 1440+ px; no horizontal overflow. |
| NFR-02 | Accessible: semantic landmarks, labels, visible focus, alt text, ≥ 44 px touch targets, color contrast on text. |
| NFR-03 | Performance: landing first load reasonable; images compressed/resized; quiz canvas capped DPR; no blocking fonts. |
| NFR-04 | Security: RLS on all tables; no direct client inserts into appointments; validation in RPC; public occupancy contains no PII; storage bucket private with size/MIME limits. |
| NFR-05 | Privacy: only necessary customer data; references visible to admin; demo data clearly labeled fictional. |
| NFR-06 | Robustness: clear loading/empty/error states; conflict recovery; upload validation both client and server. |
| NFR-07 | Maintainability: TypeScript strict mode, typed backend interface, SQL migrations + seed, documented decisions. |
| NFR-08 | Portability: no cloud credentials hardcoded; env vars for web and Dart defines for Flutter. |
| NFR-09 | Email safety/reliability: all dynamic HTML escaped, provider keys only in server-side secrets, no email sent without consent/email, delivery failures never roll back appointments, retries idempotent, logs admin-only. |

## Business rules

1. Working blocks come from `business_hours`; Colombia timezone, no DST.
2. A slot is candidate if `slot + service.duration <= block.end`; slots advance every 30 minutes.
3. Slots are unavailable if they overlap an appointment in `pending`/`confirmed`, overlap a schedule block, start before `now + 1h`, or are more than 60 days ahead.
4. Guest bookings start as `pending`; admin can confirm, complete, cancel or mark no-show.
5. Cancelled/completed/no-show appointments free the slot only for future availability (completed historical slots remain in the past anyway).
6. Public occupancy exposes only date, start and end — never customer data.
7. Cancellation by lookup is allowed only for `pending`/`confirmed` appointments starting more than 2 hours from now.

## Reference inputs

- `Lady_Spa_Idea_de_Negocio.docx` / `.pdf` — business idea, objectives, target market, innovative components.
- `inspiracion_LadysSpa.jpg`, `plantilla_estilo_inspiracion.jpg` — tone, palette, editorial layout.
- `fondo_cuestionario_referencia.png` — halftone glow reference for quiz background.
- `ladysspa_logo.jpg` — logo source, mandatory circular presentation.
