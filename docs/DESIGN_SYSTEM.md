# Design System — Lady's Spa

## 1. Concept

**"Soft bloom, neon soul."** The public surfaces are airy, editorial and
feminine — blush paper, deep plum ink, hairline serif headlines and generous
space, like a boutique beauty editorial. The neon supplied logo is the jewel:
always circular, glowing softly against the light palette. The Style Finder
flips into night mode: the neon soul takes over as a living halftone field of
magenta, cyan and violet light.

## 2. Color tokens

| Token | Hex | Use |
|---|---|---|
| `--ink` | `#2A1720` | Primary text, dark sections |
| `--ink-soft` | `#5D4852` | Body text |
| `--muted` | `#907B84` | Captions |
| `--cream` | `#FFFAF8` | Page base |
| `--blush` | `#FBEEF1` | Section tint |
| `--rose` | `#F5D5DE` | Borders, chips |
| `--petal` | `#EE9AB4` | Decorative pink |
| `--primary` | `#C92A63` | Primary actions, price, accents |
| `--primary-dark` | `#9C1C4A` | Hover |
| `--primary-soft` | `#F9DFE7` | Soft fills |
| `--gold` | `#D8A35B` | Fine luxury details |
| `--night` | `#08040E` | Quiz background |
| `--night-2` | `#140A1E` | Quiz cards |
| `--neon-pink` | `#FF3EA5` | Quiz glow |
| `--neon-cyan` | `#3FE0FF` | Quiz glow |
| `--neon-violet` | `#9A6BFF` | Quiz glow |
| `--success` | `#2F8F6B` | Confirmed/completed |
| `--danger` | `#C63A4A` | Errors/cancelled |

Status colors: pending `#B7791F` on `#FFF4DD`; confirmed `#1F7A5C` on `#DFF5EC`;
completed `#4A5568` on `#EDF0F4`; cancelled `#B23A48` on `#FBE4E6`; no-show
`#7A4B12` on `#F3E7D2`.

## 3. Typography

- **Display:** Cormorant Garamond (300/400/500/600 + italic). Tracking slightly
  tight (`-0.02em`), large sizes, italic accent words in magenta/pink.
- **UI/body:** Manrope (400/500/600/700/800), 15–17 px body, comfortable 1.65
  line-height.
- **Eyebrow labels:** Manrope 700, 11–12 px, uppercase, `0.18em` tracking.
- Both families are bundled via `@fontsource` packages (no runtime Google Fonts
  request).

Scale (desktop → mobile): display XL 76 → 46 px; H1 62 → 40; H2 46 → 32;
H3 28 → 23; body 16 → 15; small 13.

## 4. Logo

- Source: `ladysspa_logo.jpg`; processed to `logo-circle.png` (1024² source,
  transparent corners, 512 px export, 64/32 favicons) with a subtle inner
  border. Never shown square; always circular with a soft magenta glow on light
  surfaces and colored rim on dark.
- Header lockup: 52 px medallion + wordmark "Lady's Spa" in Cormorant 600 +
  micro-label "NAIL ATELIER".

## 5. Layout & components

- Max width 1200 px, gutter 24 px (mobile 18 px); vertical section rhythm
  96–128 px desktop, 64–80 px mobile.
- Radii: 14 (inputs), 22 (small cards), 32 (large cards/panels), pill buttons.
- Shadows: diffuse rose-tinted; no hard black shadows.
- Buttons: primary (magenta pill, white label, arrow icon, hover lift/darken),
  secondary (outline ink/blush), dark-section primary (neon magenta→violet
  gradient glow), ghost/text link with underline.
- Cards: cream/white, 1 px rose border, 24–28 px padding, hover translateY(-4px).
- Inputs: 52 px height, blush-tinted fill, 1.5 px border, primary focus ring.
- Chips: pill, rose fill, 12 px semibold.
- Motion: entrance rise + fade, gentle float for seals/cards, shimmer on quiz
  gradient CTA, 200–450 ms ease; `prefers-reduced-motion` disables non-essential
  motion and canvas animation.

## 6. Landing composition

1. Slim announcement strip with hours + "Agenda abierta".
2. Sticky translucent header.
3. Hero: left editorial headline + CTA + trust bullets; right arched photo
   (`hand_petals`), circular logo seal overlapping, floating info cards.
4. Four "experience" features in a 2×2 grid beside an oversized italic statement.
5. Services grid (7 cards, price + duration, "Reservar").
6. Night "Style Finder" banner with tilted look cards and glowing CTA.
7. Gallery ("Looks que enamoran") of 12 illustrated design cards with filters
   and quick-view modal.
8. Testimonials (demo copy) + final CTA with hours/location and WhatsApp.
9. Footer in night plum with sitemap and admin link.

## 7. Style Finder visual system

- Full-viewport canvas: dot matrix (≈ 15 px grid) where each dot's radius,
  brightness and color come from moving 2D Gaussian light blobs, pointer
  influence and answer-triggered ripples. Palette shifts (magenta/cyan/violet,
  pink/gold, berry/ice, coral/lagoon, amber/noir) cross-fade when an answer is
  selected.
- Glass cards `rgba(255,255,255,.055)` + 1 px white 12% border + backdrop blur,
  selected state = glowing gradient border and check badge.
- Display question in Cormorant 300, 48–64 px, white with italic gradient word.
- Progress: thin luminous segments; step label "PREGUNTA 02 / 07".
- Analysis state: concentric scanning rings, morphing dot preview, rotating
  status lines ("Leyendo tu paleta…", "Cruzando ocasión y forma…",
  "Iluminando tu moodboard…").
- Results: hero look card + two secondary cards, match ring, palette chips,
  reasons, CTA "Agendar este look".

## 8. Agenda & admin

- Agenda shares light palette; 3-step progress header; calendar month grid with
  availability dots; slot pills grouped morning/afternoon with clear
  available/occupied/blocked/selected states; sticky summary card.
- Admin keeps light shell with a deep-plum top bar, KPI cards, week board
  (time grid, colored appointment blocks, hatched non-working areas) and a
  right-side detail sheet. On narrow screens the board scrolls horizontally and
  an agenda list remains usable.

## 9. Illustrations & photography

- Design cards (12 looks): custom generated SVG→PNG, 900×1125, illustrated nails
  with real nail-art motifs (chrome, cat-eye, tortilla/tortoise, florals,
  butterflies, French tips, glitter, tropical toes) using brand colors; shared
  by web quiz, gallery and Flutter.
- Photography (CC0, see `CREDITS.md`): `hero-hand-petals.jpg`,
  `amb-purple-glitter.jpg`, `amb-pink-nails.jpg`, `amb-flatlay.jpg`,
  `amb-manicure.jpg`, `amb-pedicure.jpg`.
- Icons: Lucide React on web; Material symbols in Flutter.

## 10. Flutter parity

`AppColors`, `AppTypography` and component shapes mirror these tokens; home
uses the same hero photo, logo, services order, night quiz palette and design
cards, so switching between web and app feels like the same product.
