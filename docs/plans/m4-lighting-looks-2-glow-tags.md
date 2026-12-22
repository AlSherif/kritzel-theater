---
type: Plan
title: "M4 · Lighting & looks · 2/6 · Lights and glows from the AI scan"
description: "The AI scan marks everything that glows or could glow: two new fixed tag categories in resources, light (sun, moon, star, lamp, candle, fire, window, rainbow, magic, other_light) and glow (a colour hint or changing colours, and optional for lights that glow only when the writer says so), set by the scan and by 'Ask the AI again' and editable by the family like the other description tags, in a widget file of their own; the scan asks for every drawn sun, moon and star as a figure of its own with the default role fixed, so the theater can hide them by day or night later; the scan record goes to version 3 under ADR-0026 (unknown fields kept, newer records read as far as understood; older records read as no light); drawings' FigureCatalog gives the light sources that stayed on a drawing's plate (box, kind, glow). Starts from drawings.sqlite schema 13 (in-place review saves). Measured on the six real photos within 0.10 USD. No stage change yet (plan 5)."
tags: [plan, drawings, ai-scan, resources, tags, lighting, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T22:00:00Z }
contract_version: 3
plan_id: glow-tags
milestone: M4
batch: "Lighting & looks"
revision: 2
mode: detailed
baseline: 0cfd10e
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

Since revision 1 (2026-12-20), the batch "One-tap story" and the review fixes changed the scan's surroundings:
- **The chain `FindFigures`.** The scan runs inside it, and the family's words go in as a hint (One-tap plan 2).
- **What the app doesn't use.** The AI results show a note on what the AI said that the app doesn't use yet
  (`ai_scan/domain/scan_unknowns.dart`).
- **"Ask the AI again".** It sends one figure for a fresh assessment and reuses the scan's figure node (One-tap plan
  7).
- **Records under ADR-0026.** The parts record, the assessment record and the description keep unknown fields and
  read newer versions.
- **In-place saves.** A review save updates kept figures in place (`drawings.sqlite` schema 13, plan
  [review-fixes-one-tap-story](m4-single-review-fixes-one-tap-story.md), review E3).
- **E8's rules.** The review of "One-tap story" ([E8](../evaluations/architecture-review-one-tap-story.md#e8-low-sizes-to-watch))
  sets two rules for this plan: the new categories in a widget file of their own, and `ai_scan` reconsidered at a
  fourth kind of record.

## Outcome and scope
- **Outcome:**
  - `resources`: `TagCategory.light` and `TagCategory.glow` with fixed words (Decision 1), both in
    `figureCategories`, shown localized in a new widget file of the AI results and the figure sheet (Decision 9);
  - `drawings/ai_scan`: the scan request (format 3) asks per figure for its `light` and `glow` words and asks every
    drawn sun, moon and star to be a figure of its own with the default role `fixed`; the assessment request
    (format 2) asks the same words;
  - the scan record (`analysis_codec.dart`) at version 3 under ADR-0026;
  - `FigureCatalog.lights(DrawingId)` gives the light sources a drawing's plate still shows.
- **Acceptance:**
  - on the six real photos, two runs with the `vision` slot's default model: the 4 expected light sources of
    `test/fixtures/drawings/real/lights.json` are found with the right kind in both runs; the drawn suns are their own
    figures with role `fixed`; windows and the TV are marked `glow:optional` (or reported);
  - a version-2 record reads with no light words; a record with an unknown field keeps it through a save; a version-4
    record reads as far as understood and is never rewritten;
  - a family edit of a light or glow word stays through a rescan and through "Ask the AI again" (the existing "the
    family's value wins" rule);
  - `light` and `glow` words no longer appear in the note on what the app doesn't use;
  - `lights` returns the plate's light boxes for a scanned drawing whose light figures were not cut out.
- **Non-goals:**
  - no glow on the stage and no hiding by time of day (plan 5); no writer input (plan 6); no "shining";
  - no new UI beyond the localized words in the AI results' and figure sheet's fields and tag lists;
  - no new drift table or column (schema 13 stays).

## Repository and architecture
- `resources`:
  - `lib/features/resources/domain/tag_set.dart`: `TagCategory`, fixed words `_tagWords`, `figureCategories`,
    `TagSet.fromAnswer` (an unknown category lands in `extra`; nothing is dropped);
  - localized labels of the fixed words (`fixedTagWordLabels`, `drawings/ai_scan/presentation/ai_labels.dart`, l10n).
- `drawings/ai_scan`:
  - `data/ai/scan_request.dart` (`scanFormatVersion = 2`), `scan_response.dart`, `answer_reading.dart` (schema via
    `PortableSchema`, per-field limits), `openrouter_drawing_analyzer.dart`;
  - `data/ai/figure_assessment_request.dart` (`figureAssessmentFormatVersion = 1`; it reuses the scan's figure node);
  - `domain/analyze_drawing_use_case.dart` (`AnalyzeDrawing`, with the hint), `domain/scan_unknowns.dart`;
  - `presentation/figure_fields.dart` (1,008 lines: E8 says the new categories don't go there), `ai_labels.dart`.
- `drawings/library`:
  - `domain/drawing_analysis.dart` (`FigureFinding` with `tags`, `role`), `stored_analysis.dart`,
    `figure_catalog.dart` (`FigureCatalog`);
  - `data/analysis_codec.dart` (`analysisRecordVersion = 2`, 538 lines; a newer record reads as none today, the
    architecture review's A8; `tagsToJson`/`tagsFromJson` store tags as `{category id: [words]}`, unknown categories
    kept);
  - `metadata_codec.dart` (description version 3, the same tag form: no bump needed for new categories);
  - `figure_assessment_codec.dart` (assessment record version 1, the same tag form, unknown fields kept: no bump
    needed);
  - `drift_drawing_library.dart`, `drawings_database.dart` (schema 13, in-place saves, a guard test over every
    figure-linked table).
- The lighting spike's variant request `test/eval/lighting/light_tags.dart` and its scoring `light_tags_test.dart`, the
  ground truth `test/fixtures/drawings/real/lights.json`; the scan and assessment evals `test/eval/ai_scan_eval.dart`,
  `assessment_eval.dart`.
- Plates: the automatic plate paints out every cut-out (`AllCutOutsRemoved`, ADR-0015), so a sun cut as a figure
  leaves the plate. A light source the family didn't cut stays on the plate and is what `lights` reports. On a one-tap
  stage set, a sky body cut as a `fixed` figure is placed back onto its screen (One-tap plan 2, Decision 3), so the
  picture looks as drawn until plan 5 takes light figures out of the flat images.
- Tests: integration tests start the app through `integration_test/support/start_app.dart`; CI's emulators run with
  animations off and the `DEVICE_SETTLE` hook.

```mermaid
flowchart LR
  scan["scan request v3 (changed): light + glow per figure, sky bodies as figures"] --> answer["answer → FigureFinding tags (TagSet with light, glow)"]
  assess["assessment request v2 (changed): the same words"] --> answer
  answer --> record[("scan record v3 (changed, ADR-0026, migration from v2)")]
  answer --> desc["figure description tags (resources TagCategory.light, glow: new)"]
  record --> lights["FigureCatalog.lights(drawing) (new): plate light boxes"]
  desc --> catalog["FigureCatalog.figureMetadata (existing): a figure's light words"]
  lights -. "plan 5" .-> theater["theater"]
  catalog -. "plans 5, 6" .-> theater
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Two categories | `light` (what kind of light it is): `sun`, `moon`, `star`, `lamp`, `candle`, `fire`, `window`, `rainbow`, `magic`, `other_light`. `glow` (how it glows): `optional` plus the colour hints the looks spike settled (default list: `warm`, `golden`, `white`, `silver`, `blue`, `green`, `pink`, `purple`, `red`, `changing`). A figure without light words doesn't glow by itself (the writer can still make it glow, plan 3) | A tag is corrected where families already correct tags, and search ("everything that glows") comes free (lighting spike, the owner's choice 2 accepted with "The rest you got right"); two categories keep the kind apart from the colour; "shining" is not asked (L11) | owner, spike |
| 2. Rainbow and magic | The scan marks a drawn rainbow `light:rainbow` and things that are obviously magical (a wand, a crystal, a glowing potion, a fairy's dust) `light:magic` with a colour hint; a thing that is only magical in the story is the writer's call (plan 6) | The owner: "the scan might mark it if it's obvious otherwise the story generator can just mark a thing as magical" | owner |
| 3. Optional lights | `glow:optional` for things that could glow but needn't (windows, a TV, a lantern that may be off, a magic thing at rest); an optional light glows only when the writer says so (plan 3's `glow` step); a non-optional light glows by default | The owner: "they only glow if the writer says so. let's call it creative freedom" | owner |
| 4. Sky bodies as figures | The request asks that every drawn sun, moon and star (a group of small stars may be one figure) be a figure of its own, even a small one, with the default role `fixed` (stays where placed). The cut assist and the one-tap chain cut them like any finding, so the drawing's automatic plate paints them out. The sentence and the two word lists go next to the family's hint text in the request (One-tap plan 2's note) | The owner: "cut sun and moon etc as figures, they can then be marked background"; `fixed` is the vocabulary's "background, unmoving" (`DefaultRole`); hiding needs them separate from the plate | owner |
| 5. Scan record v3 under ADR-0026 | `analysisRecordVersion = 3`, and the codec adopts ADR-0026 rule 2, as the parts and assessment records did. Unknown fields are kept (`UnknownFields`) and written back. A record above 3 reads as far as understood and is never rewritten (`isNewerRecordJson`), replacing A8's "reads as none". Only a broken value is rejected. The answer's figure gains the two word lists in its `tags` (stored by category id, so the tag form doesn't change). The migration v2 → v3 is on a copy (version only; a v2 record has no light or glow words). `scanFormatVersion` (the request) goes to 3. Codec tests use v2, v3 and v4 fixtures (v4: an unknown field and a newer version). ADR-0026 rule 6 lists the scan record as built | CLAUDE.md's hard rule for persisted formats; ADR-0026 rule 6 named the scan record "at its next change"; old records read as "no light" and a rescan fills them (lighting spike) | rule, ADR-0026 |
| 6. Plate lights | `FigureCatalog.lights(DrawingId)` → `List<DrawingLight>` (`box` as `NormRect` in the drawing, `kind` (the light word), `glow` (its glow words)): the scan record's findings with a light word that no saved figure of the drawing matches (the existing matching). The pure selection lives in `library/domain`, the adapter in `DriftDrawingLibrary`; exported from `drawings.dart` with `show` | The stage needs the light sources that stay on the plate (lighting spike: "through `TheaterImages`, not through the script"); the scan record stays owned by `drawings` (ADR-0004) | spike, ADR |
| 7. Live check | The app's own request (not a variant) on the six real photos, two runs with the `vision` slot's default model, scored with the spike's `light_tags_test.dart` logic moved onto the app's answers (`test/eval/lighting/`). Also counts sky bodies as own figures with role `fixed`, rainbow and magic marks, and `optional` marks. Plus "Ask the AI again" on four figures of the photos (a sun, a lamp, a window, one without light), for the same words. At most **0.10 USD** on the owner's key (key from the environment only, usage noted before and after; about 2.4 USD were left on 2026-12-21) | Proves the request change on real drawings; the spike's numbers (0.0303 USD for 24 answers) leave room for two runs and four assessments | owner |
| 8. Docs | ADR-0017 amendment (light and glow words, sky bodies as figures, record v3, the assessment asks the same words); ADR-0020 note (two categories added to the shared `TagSet`); ADR-0026 rule 6 (the scan record built); `drawings.md` ("The AI scan", `FigureCatalog.lights`, the scan record's rules); `resources.md`; architecture §12 ("light source", "glow", "optional light", "sky body") | ADR-0003/0017/0026 | rule |
| 9. The new fields' widget (E8) | The `light` and `glow` fields of the AI results and the figure sheet go into a new `drawings/ai_scan/presentation/light_fields.dart` (choice chips of the fixed words with their labels, the family's edit, the undo of the AI results). `figure_fields.dart` only places that widget (a few lines) | Review E8: `figure_fields.dart` has 1,008 lines | review E8 |
| 10. `ai_scan`'s records (E8) | This plan adds no new kind of record: it bumps the scan record, changes the assessment *request* (its record keeps the same form) and derives `lights` from the scan record. `ai_scan`'s AI records are still three (scan, parts, assessment), all stored by `library`. So E8's trigger (a fourth kind) is not reached, and `ai_scan` stays a part without data of its own. The execution notes record the count. A plan that adds a fourth kind reconsiders `ai_scan` as a part with its own data. Stop if: this plan turns out to need a new record or table | Review E8's rule, checked here | review E8 |
| 11. Description and assessment record | No version bump: both store tags as `{category id: [words]}`, and an older app keeps an unknown category in `extra` (checked 2026-12-21 in `metadata_codec.dart` and `figure_assessment_codec.dart`). The assessment request's format goes to 2 (it asks new words), with its answer fixtures. If the executing session finds a stored form that names categories, it bumps that one (description to 4, assessment record to 2, with a migration) and records why | One-tap plans 6 and 7's notes asked this check; a bump without a changed stored form would be churn | One-tap notes |

## Tasks
### T1 — Tag categories and their widget
- Decisions 1 and 9: `lib/features/resources/domain/tag_set.dart`, `test/features/resources/`, the localized
  labels of the new words (`lib/core/l10n/app_en.arb`, `app_de.arb`, `fixedTagWordLabels`), the new
  `drawings/ai_scan/presentation/light_fields.dart` (placed by `figure_fields.dart` and the figure sheet), widget tests
  of the fields at phone and tablet sizes, portrait and landscape.
- Check: `flutter test test/features/resources test/features/drawings/ai_scan`; `flutter analyze`.

### T2 — Scan and assessment requests and answers
- Decisions 1–4 and 11: `scan_request.dart` (format 3, the two lists after the figure's tags, the sky-body sentence
  next to the hint, the `fixed` role), `scan_response.dart`, `answer_reading.dart` (limits as for the other tag lists),
  `figure_assessment_request.dart` (format 2), `scan_unknowns.dart` (the words are known now); tests with recorded
  answers (`test/fixtures/drawings/ai/` or where the scan's answer fixtures live), including one with a rainbow, a magic
  wand and an optional window, and one assessment answer.
- Check: the scan's and the assessment's adapter and reading tests; the offline fake answers of the integration tests
  still read.

### T3 — Record v3, migration and plate lights
- Decisions 5, 6 and 10: `analysis_codec.dart` (ADR-0026, v2–v4 fixtures, the migration test),
  `drawing_analysis.dart` or `stored_analysis.dart` (`DrawingLight` and the pure selection), `figure_catalog.dart`
  (`lights`), `drift_drawing_library.dart`, `drawings.dart` (export), tests; every `FigureCatalog` fake in tests gains
  `lights` (returning none); a test that a review save (schema 13, in place) keeps a kept figure's light words.
- Check: `flutter test test/features/drawings`; `dart run build_runner build` shows no drift change (none expected:
  the record is JSON in an existing column).
- Stop if: the record's change needs a drift schema change (then the plan's scope grows: report and wait for the
  coordinator).

### T4 — Live check
- Decision 7: `test/eval/lighting/` (the app's request on the six photos, scoring; the four assessments), answers under
  `docs/evaluations/lighting/raw/` (new run folder), results appended to `docs/evaluations/lighting.md` ("Light and glow
  tags in the app").
- Check: the dry-run test in CI; live runs within 0.10 USD.

### T5 — Docs and delivery
- Decisions 8 and 10; `TASKS.md` (this line ticked; E8's `ai_scan` line with the count); `docs/log.md`. Batch pipeline:
  `/code-review` medium, PR, CI green, merge, next branch `feat/script-format-v5`.
- Check: OKF validator; boundaries 0; SPDX.

## Verification
All gates of CLAUDE.md "Build & test"; codec migration tests; the live check's numbers in the evaluation; Android
integration suite in CI (the scan flows and "Ask the AI again" with the fake gateway, through `start_app.dart`). Owner
acceptance (optional, on the device with their key): scan a drawing with a sun, a lamp and a rainbow; check the words
in the AI results and that the sun is its own figure.

## Authority
Repository edits as listed (`resources`, `drawings`, l10n, tests, `test/eval/lighting/**`, docs). Agreed extension:
paid OpenRouter requests with the six real photos (the straightened paper area only, `data_collection: deny`, the
owner allowed these photos, 2026-12-19) within 0.10 USD on the owner's key. No new dependency. VCS writes as the batch
pipeline describes. Blocking questions: none.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the categories go to
the shared `TagSet` (identical for every description that carries figure tags), the record stays with `drawings`, the
plate lights cross into the theater only through `FigureCatalog` and `TheaterImages` (plan 5).

Revision 2 (2026-12-21, before the batch runs) — self-review against what was delivered since:
- the scan record adopts ADR-0026 (Decision 5);
- the assessment request asks the same words, with the live check extended within the same cap (Decisions 7, 11);
- the hint text sits next to the new sentence (Decision 4);
- `scan_unknowns` knows the new words;
- E8's two rules (Decisions 9, 10);
- schema 13's in-place saves (no restore step);
- the stored tag form checked, so the description and the assessment record need no bump (Decision 11);
- `start_app.dart` and CI's animation facts;
- the next branch is `feat/script-format-v5`.

These changes only apply decisions the owner has already approved: the batch's approval of 2026-12-20, the review fixes
("E1–E8 -> fix everything as recommended", 2026-12-21) and ADR-0026 (accepted 2026-12-20). The rest adapts the plan to
delivered code, so the revision is covered by those approvals. It changes no product behaviour beyond them.

Approved by the owner 2026-12-20 ("The rest you got right, go ahead, make the plans and implement as planned.");
revision 2 covered by that approval and the owner's decisions named above.

## Execution notes (nonbinding)
- Start 2026-12-22 on `feat/glow-tags` (from `origin/main` 3a30b55 plus the looks spike's closing notes); baseline
  0cfd10e → 3a30b55 changed nothing in `drawings`, `resources` or l10n. No pending changes before the first edit.
  Inputs checked: the glow list of Decision 1 is the looks spike's ten colour hints (looks.md, "Parameters for format
  v5", step `glow`), unchanged.
- T1 done: `TagCategory.light` and `glow` (fixed words, at the end of the enum so stored and shown orders stay),
  `lightCategories`, `TagSet.withCategoriesFrom` / `sameIn`; labels in en/de; `light_fields.dart` (two `FieldRow`s,
  `light` and `glow`; the glow row shows once there is a light word or a glow word) placed by `FigureFields` after
  the tags row, which no longer lists the light and glow words. Decisions: light is one word (a tap replaces it),
  glow is `optional` plus one colour hint (a hint replaces the other); a word the AI wrote outside the lists shows
  as written and can be cleared (never dropped). Each row has its own undo/redo of only its words
  (`AppliedFigure.canUndoTags` …, same rule as the tags field; reason: an undo on the light row should not take the
  other tags back); the tags row's undo still takes the whole tags field back (unchanged). Check: resources,
  ai_scan, library_tabs, library tests 661 passed; analyze clean.
- T2 done: scan request format 3 (the `light` and `glow` lists in the figure's tags line, so the assessment asks
  them word for word; a `LIGHTS:` paragraph right before "THE FAMILY'S WORDS": every drawn sun, moon and star a
  figure of its own with the role `fixed`, every light marked even when the family's words don't mention it);
  assessment format 2. The schema needed no own change (`tagsSchema(TagCategory.figureCategories)` takes the new
  enums), nor the reader (`FieldReader.tags`, no stored limit for tag words, as for the other lists), nor
  `scan_unknowns.dart` (known categories land in `TagSet.words`, so the note no longer lists them; tested). Fixtures
  `test/fixtures/ai_scan/scan_lights.json` (sun, rainbow, magic wand, optional window, a girl without light) and
  `assessment_light.json`. Check: parsing, assessment, adapter and unknowns tests pass; the integration tests' fake
  answers have no light words and still read (the words are optional when reading).
- T3 done: scan record v3 under ADR-0026 (`analysis_codec.dart`): unknown keys kept on every object it reads (new
  `unknown` on `DrawingAnalysis`, `DrawingFindings`, `FigureFinding`, `AppliedAnalysis`, `AppliedFigure`, plus
  `AppliedFigure.unknownFields` for a field change this version doesn't know; carried through `rejectFinding`,
  `reopenDeletedFindings` and `applyTo`), an unknown word of a closed list in a finding (role, size class, colour,
  view) reads as unknown and is kept in its extras, a newer record reads (no longer as none) and is never rewritten
  (`applyAnalysisTo` now returns null for it, as before when it read as none; `applyAnalysis` and `putBack` already
  refused). Decision: value objects (box, point, orientation, before/after) stay closed (a new key there changes
  their meaning). The assessment codec reuses `findingKeys` / `appliedFigureKeys` and now keeps an unknown field change
  too. `DrawingLight` and `plateLights` in `library/domain/drawing_lights.dart` (`kind` = the first light word),
  `FigureCatalog.lights` in `DriftDrawingLibrary`, exported from `drawings.dart`. Deviation: the test fakes of
  `FigureCatalog` / `DrawingLibrary` needed no `lights` (all use `noSuchMethod`; nothing calls it before plan 5).
  E8 count (Decision 10): `ai_scan`'s AI records are still three (scan, parts, assessment), all stored by `library`;
  no new record or table, so `ai_scan` stays a part without data. Tests: `scan_record_test.dart` (v2, v3 with
  unknowns, v4 newer, broken values, plate lights, the family's light words through a rescan, "Ask the AI again" and
  a review save in place, a newer record left alone by `applyAnalysisTo`) with fixtures under
  `test/fixtures/drawings/records/scan_*`; the A8 test in `analysis_library_test.dart` now expects a newer record to
  read. No drift change (the record is JSON in existing columns).
- T4 done: `test/eval/lighting/glow_tags.dart` (the spike's scoring on the app's answers, sky bodies, optional and
  rainbow/magic counts), `glow_tags_eval_test.dart` (paid, skipped without the key) and `glow_tags_test.dart` (dry run,
  runs in CI). Live run 2026-12-22 with Muse Ember 1.1 `minimal`: 12 scans + 4 assessments, all valid; 4 of 4 expected
  lights with the right kind in both runs, both suns `fixed` figures, the meadow's rainbow marked (added to
  `lights.json` as an optional entry: it is a real rainbow and a light since this plan; reason: the spike's truth had
  no rainbow kind), 1 false alarm per run (the enclosure's small house as an optional window); the girl's windows read
  as "pictures on the wall" (no light words; reported, follow-up line in `TASKS.md`), the TV optional once.
  Assessment 3 of 4 (the window crop read as a house). Deviation: the assessment eval sends the figure's box cut from
  the straightened sheet, not the masked sprite on white (no cut-outs of these figures in the fixtures). Cost 0.0077
  USD by the per-call costs (key usage 3.562393 → 3.567962 USD), cap 0.10.
- T5 done: docs (ADR-0017 amendment "Lights and glows", ADR-0020 and ADR-0026 notes, `drawings.md`,
  `resources.md`, glossary, `lighting.md`, `TASKS.md`, `log.md`). `/code-review` at medium found 3 issues, all
  confirmed and fixed (55c4b1f): (1) "back to the background" under a newer record threw (`putBack` refused it) where
  it used to delete the figure: it now only deletes the figure and leaves the record; (2) an unknown role, size class,
  view or colour was kept only in `extras`, so a rewrite put `null` in its own key: it is now kept in the finding's
  `unknown` under its key and written back there (`extras` unchanged); (3) `plateLights` counted a light cut as part
  of a bigger figure (a cut-assist merge) as still on the plate: a light with 80 % of its box inside a cut figure's box
  now counts as cut (decision: box containment rather than the apply record's merges, because the plate paints the
  figure's whole area away; one-line rule, tested). Coordinator's request: the owner's answer to plan 6's Q1 recorded
  as its own commit (3f9e6a2; plan 6 at revision 3, FIRST_DRAFT.md, TASKS.md, CLAUDE.md). Gates: format 0 changed,
  analyze clean, build_runner no change, `flutter test` (3449 passed, 20 skipped after one fix: the free models spike's dry run checked its format-2 recordings against the format-3 schema; now only the missing light and glow words are allowed there, and `tagsAsAsked` lets them be missing), boundaries 0, SPDX 0, licences permissive,
  assets verified, OKF validator conformant (2 known warnings). Integration tests not run locally (disk ~16 GB free;
  left to CI Android). Intent: push `feat/glow-tags` and open the PR.
- Delivery: pushed `feat/glow-tags` at e4047c9 (after a fix of the free models spike's dry run, e4047c9: `flutter
  test` 3449 passed, 20 skipped); PR #173 https://github.com/AlSherif/kritzel-theater/pull/173; CI run 50936207698,
  Platform run 50936208002, CLA run 50936208022. Next: CI green, merge, then the `Done` line on `feat/script-format-v5`.
- Done: merged as PR #173 (7cdfa04); CI green, Platform green on e4047c9 after rerunning two infrastructure failures (emulator offline in ai_scan_test; dictation availability race on the tablet). Not to be resumed.
