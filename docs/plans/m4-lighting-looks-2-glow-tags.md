---
type: Plan
title: "M4 · Lighting & looks · 2/6 · Lights and glows from the AI scan"
description: "The AI scan marks everything that glows or could glow: two new fixed tag categories in resources, light (sun, moon, star, lamp, candle, fire, window, rainbow, magic, other_light) and glow (a colour hint or changing colours, and optional for lights that glow only when the writer says so), set by the scan and editable by the family like the other description tags; the scan asks for every drawn sun, moon and star as a figure of its own with the default role fixed, so the theater can hide them by day or night later; the scan record goes to version 3 with a migration (older records read as no light); drawings' FigureCatalog gives the light sources that stayed on a drawing's plate (box, kind, glow). Measured on the six real photos within 0.10 USD. No stage change yet (plan 5)."
tags: [plan, drawings, ai-scan, resources, tags, lighting, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T12:00:00Z }
contract_version: 3
plan_id: glow-tags
milestone: M4
batch: "Lighting & looks"
revision: 1
mode: detailed
baseline: de8cf59
---
# M4 · Lighting & looks · 2/6 · Lights and glows from the AI scan

Ticket: none. TASKS.md, M4, batch "Lighting & looks", line 2 (replaces the lighting spike's "light-source tags"
line). Input: the [lighting spike](../evaluations/lighting.md#light-source-tags) (a tag category `light`, both models
4/4, "shining" not worth asking) and the owner, 2026-12-20 (FIRST_DRAFT.md, "Lighting & looks"): "if a moon and
stars are found and tagged they should be removed during daytime, the same for a tagged sun during nighttime"; "I
would consider a rainbow also a source of light … it's just like a magic thing and should glow"; "the ai scan (or the
story?) should tag everything that should or could glow, magic items could also glow. they probably glow in a color or
changing colors that fit the item … the scan might mark it if it's obvious otherwise the story generator can just mark a
thing as magical"; "About the optional light sources: we can mark them as exactly that: optional. they only glow if the
writer says so"; "I think it makes sense to cut sun and moon etc as figures, they can then be marked background eh?".
Batch plan 2 of 6, after the [looks spike](m4-lighting-looks-1-looks-spike.md) (its colour hint list). Mode
**detailed**: the scan's request and a persisted record change (version bump with migration), paid requests on real
photos.

## Outcome and scope
- **Outcome:** `resources`: `TagCategory.light` and `TagCategory.glow` with fixed words (Decision 1), both in
  `figureCategories`, shown localized in the figure's fields; `drawings/ai_scan`: the scan request asks per figure for
  its `light` and `glow` words and asks every drawn sun, moon and star to be a figure of its own with the default role
  `fixed`; the scan record (`analysis_codec.dart`) at version 3; `FigureCatalog.lights(DrawingId)` gives the light
  sources a drawing's plate still shows.
- **Acceptance:** on the six real photos, two runs with the `vision` slot's default model: the 4 expected light
  sources of `test/fixtures/drawings/real/lights.json` found with the right kind in both runs; the drawn suns are their
  own figures with role `fixed`; windows and the TV marked `glow:optional` (or reported); a version-2 record reads with
  no light words; a family edit of a light or glow word stays through a rescan (the existing "the family's value wins"
  rule); `lights` returns the plate's light boxes for a scanned drawing whose light figures were not cut out.
- **Non-goals:** no glow on the stage, no hiding by time of day (plan 5); no writer input (plan 6); no "shining"; no
  new UI beyond the localized words in the existing fields and tag lists.

## Repository and architecture
- `lib/features/resources/domain/tag_set.dart` (`TagCategory`, fixed words `_tagWords`, `figureCategories`,
  `TagSet.fromAnswer`: an unknown category lands in `extra`, nothing is dropped), localized labels of the fixed words
  where the figure fields show them (`drawings/ai_scan/presentation/ai_labels.dart`, l10n).
- `lib/features/drawings/ai_scan/data/ai/scan_request.dart`, `scan_response.dart`, `answer_reading.dart`
  (schema via `PortableSchema`, per-field limits), `openrouter_drawing_analyzer.dart`; `library/domain/
  drawing_analysis.dart` (`FigureFinding` with `tags`, `role`), `stored_analysis.dart`; `library/data/
  analysis_codec.dart` (`analysisRecordVersion = 2`; a newer record reads as none, architecture review A8);
  `metadata_codec.dart` (description tags stored as `category:word` strings; check whether its schema lists the
  categories: bump only if it does); `library/domain/figure_catalog.dart` (`FigureCatalog`).
- The lighting spike's variant request `test/eval/lighting/light_tags.dart` and its scoring
  `light_tags_test.dart`, the ground truth `test/fixtures/drawings/real/lights.json`.
- Plates: the automatic plate paints out every cut-out (`AllCutOutsRemoved`, ADR-0015), so a sun cut as a figure
  leaves the plate; a light source the family didn't cut stays on the plate and is what `lights` reports.

```mermaid
flowchart LR
  scan["scan request (changed): light + glow per figure, sky bodies as figures"] --> answer["answer → FigureFinding tags (TagSet with light, glow)"]
  answer --> record[("scan record v3 (changed, migration from v2)")]
  answer --> desc["figure description tags (resources TagCategory.light, glow: new)"]
  record --> lights["FigureCatalog.lights(drawing) (new): plate light boxes"]
  desc --> catalog["FigureCatalog.figureMetadata (existing): a figure's light words"]
  lights -. "plan 5" .-> theater["theater"]
  catalog -. "plans 5, 6" .-> theater
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Two categories | `light` (what kind of light it is): `sun`, `moon`, `star`, `lamp`, `candle`, `fire`, `window`, `rainbow`, `magic`, `other_light`; `glow` (how it glows): `optional` plus the colour hints the looks spike settled (default list: `warm`, `golden`, `white`, `silver`, `blue`, `green`, `pink`, `purple`, `red`, `changing`). A figure without light words doesn't glow by itself (the writer can still make it glow, plan 3) | A tag is corrected where families already correct tags and search ("everything that glows") comes free (lighting spike, owner's choice 2 accepted with "The rest you got right"); two categories keep the kind apart from the colour; "shining" is not asked (L11) | owner, spike |
| 2. Rainbow and magic | The scan marks a drawn rainbow `light:rainbow` and things that are obviously magical (a wand, a crystal, a glowing potion, a fairy's dust) `light:magic` with a colour hint; a thing that is only magical in the story is the writer's call (plan 6) | The owner: "the scan might mark it if it's obvious otherwise the story generator can just mark a thing as magical" | owner |
| 3. Optional lights | `glow:optional` for things that could glow but needn't (windows, a TV, a lantern that may be off, a magic thing at rest); an optional light glows only when the writer says so (plan 3's `glow` step); a non-optional light glows by default | The owner: "they only glow if the writer says so. let's call it creative freedom" | owner |
| 4. Sky bodies as figures | The request asks that every drawn sun, moon and star (a group of small stars may be one figure) be a figure of its own, even a small one, with the default role `fixed` (stays where placed); the cut assist cuts them like any finding, so the drawing's automatic plate paints them out | The owner: "cut sun and moon etc as figures, they can then be marked background"; `fixed` is the vocabulary's "background, unmoving" (`DefaultRole`); hiding needs them separate from the plate | owner |
| 5. Scan record v3 | The answer's figure gains the two word lists (in its `tags`); `analysisRecordVersion = 3`; reading a v2 record maps it on a copy with no light or glow words (the migration); a record above 3 reads as none (A8 unchanged); codec tests with v2 and v3 fixtures; the description codec changes only if its stored form names categories | CLAUDE.md hard rule for persisted formats; old records read as "no light" and a rescan fills them (lighting spike) | rule |
| 6. Plate lights | `FigureCatalog.lights(DrawingId)` → `List<DrawingLight>` (`box` as `NormRect` in the drawing, `kind` (the light word), `glow` (its glow words)): the scan record's findings with a light word that no saved figure of the drawing matches (the existing matching); pure selection in `library/domain`, the adapter in `DriftDrawingLibrary`; exported from `drawings.dart` with `show` | The stage needs the light sources that stay on the plate (lighting spike: "through `TheaterImages`, not through the script"); the scan record stays owned by `drawings` (ADR-0004) | spike, ADR |
| 7. Live check | The app's own request (not a variant) on the six real photos, two runs with the `vision` slot's default model, scored with the spike's `light_tags_test.dart` logic moved onto the app's answers (`test/eval/lighting/`), plus counts of sky bodies as own figures with role `fixed`, rainbow and magic marks and `optional` marks; at most **0.10 USD** on the owner's key (key from the environment only, usage noted before and after) | Proves the request change on real drawings; the spike's numbers (0.0303 USD for 24 answers) leave room for two runs | owner |
| 8. Docs | ADR-0017 amendment (light and glow words, sky bodies as figures, record v3), ADR-0020 note (two categories added to the shared `TagSet`), `drawings.md` ("The AI scan", `FigureCatalog.lights`), `resources.md`, architecture §12 ("light source", "glow", "optional light", "sky body") | ADR-0003/0017 | rule |

## Tasks
### T1 — Tag categories
- Paths: `lib/features/resources/domain/tag_set.dart`, `test/features/resources/`, the localized labels of the new
  words (`lib/core/l10n/app_en.arb`, `app_de.arb`; wherever the figure fields map fixed words to labels), widget
  tests of the figure fields showing `light` and `glow` words at phone and tablet sizes, portrait and landscape.
- Check: `flutter test test/features/resources test/features/drawings/ai_scan`; `flutter analyze`.

### T2 — Scan request and answer
- Decisions 1–4: `scan_request.dart` (the two lists after the figure's tags, the sky-body sentence, the `fixed`
  role), `scan_response.dart`, `answer_reading.dart` (limits as for the other tag lists), tests with recorded
  answers (`test/fixtures/drawings/ai/` or where the scan's answer fixtures live) including one with a rainbow, a magic
  wand and an optional window.
- Check: the scan's adapter and reading tests; the offline fake answers of the integration tests still read.

### T3 — Record v3, migration and plate lights
- Decisions 5 and 6: `analysis_codec.dart` (+ fixtures for v2 and v3, the migration test), `drawing_analysis.dart`
  or `stored_analysis.dart` (`DrawingLight` and the pure selection), `figure_catalog.dart` (`lights`),
  `drift_drawing_library.dart`, `drawings.dart` (export), tests; every `FigureCatalog` fake in tests gains `lights`
  (returning none).
- Check: `flutter test test/features/drawings`; `dart run build_runner build` shows no drift change (none expected:
  the record is JSON in an existing column).
- Stop if: the record's change needs a drift schema change (then the plan's scope grows: report and wait for the
  coordinator).

### T4 — Live check
- Decision 7: `test/eval/lighting/` (the app's request on the six photos, scoring), answers under
  `docs/evaluations/lighting/raw/` (new run folder), results appended to `docs/evaluations/lighting.md` ("Light and
  glow tags in the app").
- Check: the dry-run test in CI; live runs within 0.10 USD.

### T5 — Docs and delivery
- Decision 8; `TASKS.md` (this line ticked); `docs/log.md`. Batch pipeline: `/code-review` medium, PR, CI green, merge,
  next branch `feat/script-format-v4`.
- Check: OKF validator; boundaries 0; SPDX.

## Verification
All gates of CLAUDE.md "Build & test"; codec migration tests; the live check's numbers in the evaluation; Android
integration suite in CI (the scan flows with the fake gateway). Owner acceptance (optional, on the device with their
key): scan a drawing with a sun, a lamp and a rainbow, check the words in the AI results and that the sun is its own
figure.

## Authority
Repository edits as listed (`resources`, `drawings`, l10n, tests, `test/eval/lighting/**`, docs). Agreed extension:
paid OpenRouter requests with the six real photos (the straightened paper area only, `data_collection: deny`, the
owner allowed these photos, 2026-12-19) within 0.10 USD on the owner's key. No new dependency. VCS writes as the batch
pipeline describes. Blocking questions: none.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the categories go to
the shared `TagSet` (identical for every description that carries figure tags), the record stays with `drawings`, the
plate lights cross into the theater only through `FigureCatalog` and `TheaterImages` (plan 5).

Approved by the owner 2026-12-20 ("The rest you got right, go ahead, make the plans and implement as planned.").
