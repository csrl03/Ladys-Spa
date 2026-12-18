# Style Finder — Recommendation Engine

Deterministic, explainable and identical in TypeScript (web) and Dart (Flutter).
No external AI service is required; the "AI-like" experience is the analysis
animation and the tailored explanation. A future version can swap the scoring
for embeddings without changing the UI contract.

## 1. Questions and answer IDs

| # | Key | Question (ES) | Answers |
|---|---|---|---|
| 1 | `type` | ¿Qué vamos a consentir hoy? | `hands` Manos · `feet` Pies · `both` Manos y pies |
| 2 | `occasion` | ¿Para qué ocasión es? | `daily` Día a día · `date` Cita especial · `bride` Novia o evento · `vacation` Vacaciones |
| 3 | `length` | ¿Qué largo prefieres? | `short` · `medium` · `long` |
| 4 | `shape` | ¿Qué forma te enamora? | `almond` · `coffin` · `square` · `oval` |
| 5 | `palette` | ¿Qué paleta te llama más? | `aurora` · `berry` · `nude` · `tropics` · `noir` |
| 6 | `finish` | ¿Qué acabado te gusta más? | `gloss` · `chrome` · `glitter` · `french` |
| 7 | `detail` | ¿Qué nivel de arte quieres? | `minimal` (1) · `delicate` (2) · `maximal` (3) |

## 2. Design library (12 looks)

| ID | Name | Type | Palettes | Finishes | Occasions | Lengths | Shapes | Detail | Suggested service |
|---|---|---|---|---|---|---|---|---|---|
| `aurora-bloom` | Aurora Bloom | hands | aurora | chrome, gloss | date, bride | medium, long | almond, coffin | 3 | acrilicas |
| `glazed-muse` | Glazed Muse | hands | nude, aurora | gloss, french | daily, bride | short, medium | oval, almond | 1 | semipermanente |
| `berry-chrome` | Berry Chrome | hands | berry, noir | chrome, glitter | date, daily | medium, long | coffin, almond | 2 | acrilicas |
| `mariposa-lila` | Mariposa Lila | hands | aurora | gloss, glitter | bride, date | medium, long | almond, coffin | 3 | acrilicas |
| `cafe-tortuga` | Café Tortuga | hands | nude, noir | gloss, chrome | daily, date | short, medium | square, oval | 2 | semipermanente |
| `blanc-de-lune` | Blanc de Lune | hands | nude, aurora | french, gloss, glitter | bride, date | medium, long | almond, oval | 2 | acrilicas |
| `solar-coral` | Solar Coral | feet | tropics | gloss, glitter | vacation, daily | short, medium | square, oval | 2 | pedicura-semi |
| `jardin-secreto` | Jardín Secreto | feet | aurora, tropics | gloss, glitter | vacation, date | short, medium | oval, square | 3 | pedicura-semi |
| `noir-or` | Noir & Or | hands | noir | chrome, gloss | date, daily | short, medium, long | coffin, almond | 2 | semipermanente |
| `brisa-nude` | Brisa Nude | feet | nude | french, gloss | daily, bride | short, medium | square, oval | 1 | pedicura-spa |
| `candy-pop` | Candy Pop | hands | tropics | glitter, gloss | vacation, daily | medium, long | coffin, square | 3 | acrilicas |
| `luna-berry` | Luna Berry | feet | berry, noir | chrome, glitter | date, vacation | short, medium | oval, square | 2 | pedicura-semi |

Each design also defines: `subtitle`, `description`, `colors[4]`, `image`
(`/images/designs/{id}.png`), `art` style key used by the asset generator.
Design copy is in `apps/web/src/lib/recommendation.ts` and mirrored in
`apps/mobile/lib/data/recommendation.dart`.

## 3. Scoring (max 100)

| Criterion | Weight | Rule |
|---|---|---|
| Type | 26 | Full if `answers.type == 'both'` or design type equals answer; else 0. |
| Palette | 20 | Full if design palettes include `answers.palette`; else 0. |
| Finish | 16 | Full if design finishes include `answers.finish`; else 0. |
| Occasion | 14 | Full if design occasions include `answers.occasion`; else 0. |
| Detail | 10 | `10 - 3 * abs(design.detail - detailLevel)` floor 0. |
| Length | 8 | Full if design lengths include `answers.length`; else 0. |
| Shape | 6 | Full if design shapes include `answers.shape`; else 0. |

Sort candidates by score descending, then by library order. The top 3 are
returned. Match percentage shown = raw score (integer 0–100). `reasons` are
generated from hits: palette, finish, occasion, type, detail, length, shape, in
that priority, up to 4 bullets; at least one fallback ("Un comodín que eleva
cualquier estilo") guarantees non-empty copy.

The final booking CTA service: if `answers.type == 'both'` → `combo-manos-pies`,
otherwise the top design's `suggestedService`.

## 4. Analytics payload

`quiz_submissions`: `{ answers, result_keys: top3 ids, top_key, source: 'web' | 'android' }`.
Failures are swallowed (fire-and-forget) so results always display.

## 5. Verification vectors

| Answers (`type, occasion, length, shape, palette, finish, detail`) | Expected top-1 |
|---|---|
| hands, bride, long, almond, aurora, chrome, maximal | `aurora-bloom` (100) |
| feet, daily, short, square, nude, french, minimal | `brisa-nude` (100) |
| hands, vacation, medium, coffin, tropics, glitter, maximal | `candy-pop` (100) |
| feet, vacation, short, oval, tropics, glitter, maximal | `jardin-secreto` (97: no length? length yes → 100 if short, oval, detail 3; exact 100) |
| both, date, medium, coffin, berry, chrome, delicate | `berry-chrome` (100) |
| hands, daily, short, square, nude, gloss, minimal | `cafe-tortuga` (97: detail is 2 vs requested 1 → 7/10) |
| hands, bride, medium, oval, aurora, chrome, delicate | `aurora-bloom` (91: shape 6 missing and detail 3 vs requested 2 → 7/10) |

These vectors are asserted in web unit tests and Flutter tests.
