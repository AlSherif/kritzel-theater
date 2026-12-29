---
type: Evaluation
title: "Architecture review of the M5 batch \"Lights & stage\""
description: "Review of what the batch 'Lights & stage' (PRs #227 lighting-part, #230 light-rig, #233 lit-figures-and-shadows, #237 light-sources-and-shapes, #240 weather-renderers, #243 drawn-clouds, #244 figure-balancing, #245 writer-lights, close-out #246) changed, with the side changes of the same window that touch the same areas (story-audiences #239 and #241 with ADR-0039, the lit-figure blend fix #238): the fifth part theater/lighting and its ports LitSprite and LitBackdrop, the light rig in effects (ADR-0036), the detail levels (ADR-0037), looks definitions version 2, SkyTags in resources, FigureCatalog.clouds and lights in drawings, balanceFigures in stories/stage_sets, the writer's light vocabulary and the request's limits, docs against code and sizes (theater 20,681 → 28,610 hand-written lines; effects 8,115 → 12,342 without a mark; theater_game.dart 1,381, past its rule of about 1,250 since plan 4); 10 findings (4 medium, 6 low) with evidence, a proposed fix and its size."
tags: [evaluation, architecture, review, theater, lighting, effects, looks, stories, drawings, resources, lights-stage, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-28T12:00:00Z }
---

# Architecture review of the M5 batch "Lights & stage"
Status: review done 2026-12-28 on `main` at 2572e98a (the batch's plans 1–8 and its close-out PR #246 merged), with
the `isaqb-software-architect` lens. It reports findings only; which of them go into `TASKS.md` or into the plans of
the next batches is the owner's call. H3 was done on 2026-12-29 (its status below).

Scope: `git diff f51b7e7e..2572e98a` (f51b7e7e is `main` right before PR #227, the first parent of its merge
fe180c59) for the batch's PRs #227 [lighting-part](../plans/m5-lights-stage-1-lighting-part.md), #230
[light-rig](../plans/m5-lights-stage-2-light-rig.md), #233
[lit-figures-and-shadows](../plans/m5-lights-stage-3-lit-figures-and-shadows.md), #237
[light-sources-and-shapes](../plans/m5-lights-stage-4-light-sources-and-shapes.md), #240
[weather-renderers](../plans/m5-lights-stage-5-weather-renderers.md), #243
[drawn-clouds](../plans/m5-lights-stage-6-drawn-clouds.md), #244
[figure-balancing](../plans/m5-lights-stage-7-figure-balancing.md) and #245
[writer-lights](../plans/m5-lights-stage-8-writer-lights.md). Read against
[ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md), [ADR-0037](../architecture/adr/0037-stage-detail-by-measured-speed.md),
the ADR-0030, ADR-0028, ADR-0023 and ADR-0015 amendments of the batch, [ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md),
the module pages, [architecture.md](../architecture/architecture.md), `architecture-rules.json` and `CLAUDE.md`
"Project specifics". Side changes in the same window, noted where they meet the batch but not reviewed in depth:
[story-audiences](../plans/m5-single-story-audiences.md) (#239, follow-ups #241,
[ADR-0039](../architecture/adr/0039-four-story-audiences.md)), the lit-figure blend fix (#238), and plans 1–5 of the
batch "Story quality" (#228, #229, #231, #232, #235: the part `stories/playwright`, the writer slot), which have their
own review after that batch.

Context taken as decided (not re-proposed): ADR-0036 with its finding L1 (the rig's value and maths in
`effects/domain`, because the grade, the definitions' reader and the lights all read it); ADR-0037's three levels and
the meter; the owner's choices of the batch (the key is the sun, a clear day at noon as the default, no clouds of the
stage's own, a stored `neutral` weather not migrated, pitch black as a darker dark room); the size rules recorded by
plan 1 (`theater_game.dart` under about 1,250 lines, a new stage feature as its own layer or component, `stage`
revisited at about 9,000, `lighting` at about 6,000; `stories/writing` at about 9,000 since review G3). The three
follow-ups the batch recorded in `TASKS.md` (the drawn lights read only the automatic plate; the writer's request at
its limits; `resolveEffect` and variant ids) are confirmed and rated here, not rediscovered.

## Summary
The batch delivered the largest visual change since the theater began, and the module structure carried it. Plan 1
did what review G2 asked: a fifth enforced part `lighting` between `looks` and `stage`, behind two ports the stage's
components implement, so nothing in `lighting` imports `stage` (the checker enforces it). The rig is one pure value
with one composer (`SceneLookLayer`) and one place that computes the pixel (`stage_grade.frag`); times and weathers
became definitions (looks format version 2 with a schema and a version 1 read mapping); the audience limits reach the
new scary looks (`pitchBlack` and the forked lightning have gentle counterparts); the detail level is a device
preference, never part of a story. New readings sit with their owners: "this is a cloud" once in `resources`
(`SkyTags`), the plate's clouds in `drawings` (`FigureCatalog.clouds`), the size balance in `stories/stage_sets`
(`balanceFigures`, run inside `StageSetFromPictures`), the flat image's contain rule once in `drawings/rendering`
(`containedInFlat`). No new module, no new module arrow, no story, stage set, scan or database change; the boundary
check reports 0 violations across seven modules and 29 enforced parts.

What needs attention is mostly the shape the growth took. **`theater_game.dart` passed its rule again, unrecorded**
(1,381 lines, H1): from plan 4 on, four plans each added a little (test readouts, the room decision, a warm-up) and
none noted the rule. **The writer's request has no room left** (H2, the known follow-up): every vocabulary plan raises
a cap, and the next three consumers (format v7's brief, plan B's props, the new cards) are queued. **`effects` became
the theater's catch-all bottom part** (H3): 12,342 lines (+52 %), no mark, its entry widened from 110 to 181 names,
and half the light lives there while the part named `lighting` holds the stage-side wiring. **Lights and clouds are
two parallel pipes through three modules that already diverged** (H4): the clouds honour a chosen plate, the lights
don't, and the rule that decides it sits in a data adapter, right before "Themes & design" plan 7 changes what a
plate shows (ADR-0034). The rest is low: the `LitSprite` port grew setters and the figure component renders light
(H5), the writer's mapping names theater ids in a closed list (H6), the "Balance sizes" button runs a process in the
presentation layer (H7), size marks are kept by hand and keep slipping (H8), the batch's performance acceptance is
unmeasured on the real tablet (H9), and docs drift (H10).

| Id | Severity | Finding | Fix | Size |
| --- | --- | --- | --- | --- |
| H1 | medium | `theater_game.dart` 1,381 lines, past the rule of about 1,250 since plan 4 (1,263 → 1,338 → 1,368 → 1,381) and recorded nowhere; what came in breaks rule (2): test readouts (`weatherState`, `cloudState`, `lookState`), the room decision with its own setting-word loading, the rainbow warm-up | Readouts into `TheaterProbe` (reading the parts), the room decision and its setting words into `StageLighting`, the warm-up into `SceneLookLayer.use`; back under 1,250 | S |
| H2 | medium | The writer's request is at its ceilings (largest input 11,997 of 12,000; instructions 21,989 of 22,000; the effect menu's cap raised 1,250 → 1,400; the look choices past their cap when doubled), and round 0's lost repair (16 of 165 stories) comes from the same flat ceiling; format v7's brief, plan B's props and the new cards all add text | Story-quality plan 6 splits the request with a budget per section and a worst-case test per request; the repair counted without the answer; plan 6 before plan B, and "Themes & design" plan 8 checks its added text against the budget | S (inside plan 6) |
| H3 | medium | `effects` 8,115 → 12,342 lines (43 % of `theater`), no mark; entry 110 → 181 names (model entry 49 → 108) including tuning constants (`detailWindowFrames`, `p90`, `mixLinear`, `lumaOf`, `bowFadeOutSeconds`); about 2,800 lines of light model and 2,600 of light renderers live in `effects`, while `lighting` has 4,895 lines with a 230-line domain | Owner decides a mark (about 13,000) with a named cut: the weather renderers as a part `weather` → `effects` (about 2,800 lines, recommended), or the light model as a pure bottom part below `looks`; either way trim the entries to what other parts use | XS (decision), M (cut) |
| H4 | medium | Lights and clouds travel in two parallel pipes (`DrawingLight`/`DrawingCloud` → `ScreenLight`/`ScreenCloud` → `StageLightSource`/`StageCloud`); `FigureCatalog.clouds(id, {plate})` honours a chosen plate, `lights(id)` doesn't (the known follow-up), and the rule "which findings a plate still shows" lives in `DriftDrawingLibrary.clouds` (`library/data`); "Themes & design" plan 7 (ADR-0034) changes plates' `removed` sets | The plate rule as a domain function in `drawings/library/domain` used by both readings; `lights` per plate; then one "sky items" reading per drawing so the next drawn sky thing is a field, not a fourth pipe | S (rule + lights per plate), S (one reading) |
| H5 | low | `LitSprite` 14 → 20 members, five of them setters `lighting` writes every frame (`light`, `lightDetail`, `nightLift`, `contourGlow`, `visibility`); it hands out `artComponent` and a `lightGlow` the figure builds itself; `FigureComponent` bakes the `SpriteLightMap` (858 → 956 lines) | `lighting` owns a per-figure light component (light map, glow, contour glow, night lift) that the figure mounts at one hook; the port keeps the read-only geometry; before the basic figure animation | M |
| H6 | low | `_needsLightEffect` in `stories/writing/data/llm/effect_mapping.dart:123` names `light:torch`, `light:cool`, `light:lightning` and `kelvin`, `radius`, `from`, `beam` in code: a light source added as a definition with its own colour would be played as a plain light step and lose its colour (ADR-0026, ADR-0030); with the known `resolveEffect` variant-id follow-up | The vocabulary entry says what a light needs (set by `TheaterLookVocabulary` from the definitions); the mapping asks it; with story-quality plan 6, which rewrites the stager's mapping | S |
| H7 | low | `balanceScreen` (`stories/stage_sets/presentation/balance_button.dart:16`) runs a process in the presentation layer: the catalog's huge figures (a static on a use case), drawings' contain rule, the aspects, `balancePlacedFigures` | A `BalanceScreen` use case in `stage_sets/domain`; the button keeps only its UI state; before "Themes & design" plan 12 converts the stage set editor | XS |
| H8 | low | Size marks are kept by hand and slip (F6, G2, now H1); `effects` and `stories/stage_sets` (9,485, now `stories`' largest part) have none; `stage_lights.dart` 1,322 (+682, the app's second-largest file) | Marks as data in `architecture-rules.json` and a "past mark" line in the boundary checker's report; marks for `effects` (H3) and `stage_sets` | S |
| H9 | low | ADR-0037's acceptance number (every shadow and rig case at `lean` within 18.2 ms raster p90 on the low-end tablet) and ADR-0036's L6 are unmeasured; the batch's renderers were measured on emulators and development devices; #238 was a GPU-only bug no CI job can see | The owner's tablet "Measure all" per level (already a device-check line) before plan B adds renderers; record the numbers in ADR-0037 | XS (owner's run) |
| H10 | low | Docs drift: `theater.md`'s "Owns data" and §5 lack `theater.stage.detail`; the `looks` row lists only `looks.v1.schema.json`; the `LitSprite` member list names 13 of 20; `theater.md` and §11 stop at plan 1's sizes; §9 lacks ADR-0039 (built) and ADR-0031–0035 (accepted); ADR-0020 has no `SkyTags` note; the glossary lacks rig, key light, practical, detail level, pitch black, drawn cloud, figure balancing | One docs pass | XS |

Sizes: XS under an hour, S a few hours, M about a day or one plan task, L a plan of its own.

## Measurements
- `python3 scripts/check_boundaries.py`: 0 violations across 7 modules, 5 parts in `ai_access`, 5 in `audio`, 6 in
  `drawings`, 8 in `stories`, 5 in `theater` (29 enforced parts; 27 at the last review, then `stories/playwright` by
  story-quality plan 3 and `theater/lighting` by plan 1); "harness tool: 120 imports of module internals in 16 files"
  (105 in 13 before the batch; the lighting lab, the looks lab and the lights bench); `--self-test` passes. Docs
  validator: conformant, the known warnings.
- `architecture-rules.json`: `parts.theater` gains `lighting: [effects, looks]`; `stage` and `performance` gain
  `lighting`. Module arrows unchanged (`theater → resources` was already allowed and is used now for `SkyKind`).
- Hand-written lines in `lib/features` (every `.dart` file; `*.g.dart`, `*.steps.dart` and the generated
  `key_service_api/` left out), before → after (101,975 → 111,298, +9 %; the window's story-quality and audience
  plans included):

| Module | before | after | change |
| --- | --- | --- | --- |
| `theater` | 20,681 | 28,610 | +7,929 (+38 %) |
| `stories` | 32,376 | 33,274 | +898 (`stage_sets` +799, `playwright` +517 new, `writing` −488: the modifiers moved to `playwright`) |
| `drawings` | 29,887 | 30,018 | +131 (`library` +93, `rendering` +36) |
| `ai_access` | 9,702 | 10,025 | +323 (the writer slot and the audiences, not this batch) |
| `resources` | 687 | 729 | +42 (`SkyTags`) |
| `audio` | 7,392 | 7,392 | – |
| `editor` | 1,250 | 1,250 | – |

- `theater` by part, before → after: `effects` 8,115 → 12,342 (domain 2,968 → 5,303, presentation 4,982 → 6,734,
  entries 165 → 305); `stage` 9,634 → 7,787 (6,829 after plan 1); `lighting` new, 3,011 after plan 1 → 4,895
  (domain 230, presentation 4,612, entries 53); `looks` 1,567 → 2,116; `performance` 1,321 → 1,421.
- `theater_game.dart` after each merge: 1,280 (before) → 1,211 (#227) → 1,211 (#230) → 1,231 (#233) → 1,263 (#237)
  → 1,338 (#240) → 1,368 (#243) → 1,381 (#244, #245). `stage` after each merge: 6,829 → 6,846 → 7,201 → 7,439 →
  7,606 → 7,750 → 7,787; `lighting`: 3,011 → 3,169 → 3,452 → 4,061 → 4,440 → 4,895.
- Largest files in the app: `theater/stage/presentation/theater_game.dart` 1,381, `theater/lighting/presentation/stage_lights.dart`
  1,322 (640 at plan 1), `stories/writing/data/llm/staging_mapping.dart` 1,181, `stories/stage_sets/presentation/stage_set_editor_screen.dart`
  1,117, `drawings/review/data/imaging/opencv_figure_cutter.dart` 1,050, `drawings/ai_scan/presentation/figure_fields.dart`
  1,028, `drawings/review/domain/review.dart` 958, `theater/stage/presentation/figure_component.dart` 956,
  `theater/lighting/presentation/scene_look_layer.dart` 946, `stories/writing/data/llm/story_llm_mapping.dart` 933.
- Barrel and part-entry width (names exported with `show`): `theater` 24 → 29 (the cloud types for the fakes,
  `ShowAudience` from story-audiences), `drawings` 133 → 136 (`DrawingCloud`, `FlatArea`, `containedInFlat`),
  `stories` 82 → 86 (`PictureArea` and the screen clouds), `resources` 21 → 23 (`SkyKind`, `SkyTags`);
  `theater/effects/effects.dart` 110 → 181, `effects_model.dart` 49 → 108; `lighting.dart` 17 names,
  `lighting_model.dart` 20.
- Ports: `TheaterImages` 4 → 7 methods (`picture`, `clouds`, `setting` added; it implements `StageLightReader` and
  `StageCloudReader`); `LitSprite` 14 → 20 members; `LitBackdrop` 7 members.
- Data: no story, stage set, scan or database change (`drawings.sqlite` 13, `stories.sqlite` 4, story format v6).
  Looks definitions version 2 (`looks.v2.schema.json`, a version 1 read mapping; `assets/theater/looks/` 3,015 → 3,772
  lines). New device preferences in `theater`: `theater.stage.detail`, `.version`, `.goodShows`. The sample pack's
  stage sets and stories rebalanced once (plan 7).
- Use cases (`…_use_case.dart`): 13, unchanged; `balanceFigures` runs inside `StageSetFromPictures.choose`.
- Tests: `test/` 138,566 → 161,317 lines (with story-quality's harness), `test/features/theater` 12,972 → 18,745,
  `integration_test` 26,473 → 28,121 (`lights_stage_test.dart` new, 941 lines, 5 tests; `story_audience_test.dart`
  from the side plan), `tool/` 8,166 → 8,885. New guards: `one_sun_test.dart` (no pack scene with two suns), the
  probe's `rig`, `suns`, `detail`, `figureLights`, `shadows`, `weatherState`, `cloudState`.

## Findings

### H1 (medium): `theater_game.dart` passed its rule again, and nobody noted it
**Evidence.**
- The rule (review "Lighting & looks" F6, restated by plan 1's Decision 5 and in `theater.md` "Size"): the file stays
  under about 1,250 lines, and "a new stage feature comes as its own layer or component, not into the game". Plan 1
  took it to 1,211. It passed the rule in plan 4 (1,263) and kept growing in plans 5, 6 and 7 (1,338, 1,368, 1,381).
  No plan's execution notes, the close-out, `theater.md` or architecture §11 mention it; §11's last figure is 1,211.
- What came in (`git diff fe180c59..2572e98a`, +182 lines):
  - Test readouts: `lookState` (`:334`), `cloudState` (`:344`) and `weatherState` (`:371`), about 85 lines that
    assemble records from `_looks`, `_grade`, `effects` and `_lighting` for `TheaterProbe`.
  - The room decision: `_settings` and `_indoorWords` state, a load of every scene drawing's setting words, and
    `_indoorsBySetting` (`:720`), which picks the drawing and calls `effects`' `isIndoors` (a lighting concern: it
    only feeds `_grade.indoors`).
  - The rainbow warm-up in `useLooks` (`:307`, about 17 lines over the catalog's variants and weathers).
  - The sky kinds map `_skies`, the detail level's setter (`:434`), the callbacks between `_looks`, `_lights` and
    `effects` (`drawnRainbow`, `setRainbowBoost`, `flash`, `pictureOf`), and the size limits (`_limited`).
- The readouts and the warm-up are not stage features at all; the room decision is the lighting part's own job
  (`StageLighting.load` already loads the light sources and the clouds through `TheaterImages`).

**Proposed fix (S).** `TheaterProbe` builds the readouts from accessors the parts already have (`StageLighting`,
`StageEffects`, `SceneLookLayer`), with the game exposing them once (`@visibleForTesting`); `StageLighting.load`
also reads the setting words and owns the room decision (the game passes the scene; `lighting` → `effects` gives it
`isIndoors`); the ramp warm-up moves into `SceneLookLayer.use` or `StageEffects`. That brings the file to about 1,240
without a behaviour change. To keep it there, see H8.

### H2 (medium): the writer's request has no room left
**Evidence.**
- Plan writer-lights' notes and its follow-up in `TASKS.md`: the evals' largest input 11,997 of
  `maxStoryInputCharacters = 12000` (`stories/writing/domain/story_request.dart:38`), the longest instructions with
  the largest input 21,989 of the gateway's `maxTextCharacters = 22000`
  (`ai_access/gateway/domain/request_limits.dart:17`).
- The caps moved with each vocabulary: `effectMenuCap` 1,250 → 1,400 in plan 8
  (`stories/writing/domain/effect_menu_text.dart`); `look_choices_text.dart` records that "a doubled set's ids are
  past the cap now" and the hints were shortened to fit; the evals' largest request "leaves no room for more".
- The same ceiling already costs stories: round 0 of "Story quality" found the repair request passing the limits on
  drawings with many figures, so 16 of 165 first answers that needed a repair ended as "no story" (`TASKS.md`, "The
  writer's lost repair").
- Queued text: format v7's `everyonePlays` and `leftOut` in the brief ("Themes & design" plan 8, ADR-0035), plan B's
  props and pieces, the new cards of story-quality plan 7. Story-quality plan 6 (the writer pipeline, "after
  'Lights & stage' plan 8") splits the request into a play call and a staging call, which is where the room is.

**Proposed fix (S inside plan 6).** Plan 6 gives each request (plan, play, stage, repair) its own budget table: a cap
per section (instructions, vocabulary, menu, input) whose sum stays under the gateway's limit, and a test that builds
each request from the worst case of the evals' inputs; the repair is counted without the answer it repairs. Order:
plan 6 before plan B; "Themes & design" plan 8 checks its brief text against today's single request (a test of the
largest input with `everyonePlays` and `leftOut` set).

### H3 (medium): `effects` became the theater's catch-all bottom part
**Evidence.**
- Size: 8,115 → 12,342 lines (+52 %), 43 % of `theater`, almost as large as `stage` (7,787) and `lighting` (4,895)
  together; no mark in `theater.md` or §11 (plan 1 set marks for `stage` and `lighting` only, though its
  Decision 5 expected "about 2,000 lines to `lighting` and `effects`"; `effects` alone took 4,227).
- Light lives in two parts. In `effects/domain`: `light_rig.dart` 714, `cast_shadow.dart` 441, `light_rules.dart`
  368, `look_grade.dart` 294, `light_source_look.dart` 191, `stage_detail.dart` 183, `light_sources.dart` 182,
  `light_tint.dart` 159, `figure_light.dart` 112, `practical_choice.dart` 79, `indoors.dart` 52, `kelvin.dart` 31
  (about 2,800 lines); in `effects/presentation`: `stage_grade.dart` 739, `light_bow.dart` 350, `light_glow.dart`
  294, `sprite_light_map.dart` 248, `shadow_shapes.dart` 240, `shadow_silhouette.dart` 195, `stage_light.dart` 170,
  `contour_glow.dart` 137, `directed_light.dart` 135, `star_lights.dart` 96 (about 2,600). The part named `lighting`
  holds the stage-side wiring (4,612 presentation lines, 230 domain). ADR-0036 L1 explains the rig's place (`looks`,
  below `lighting`, reads it), and that reason holds; the result is still that "where is the light?" has two answers.
- The weather renderers are a coherent block inside `effects`: `weather_recipes.dart` 406, `light_bow.dart` (domain)
  398, `bolt.dart` 185, `scene_weather.dart` 204, `lit_particles.dart` 640, `light_bow.dart` (presentation) 350,
  `weather_extras.dart` 338, `weather_atlas.dart` 276 (about 2,800 lines).
- The entries widened: `effects.dart` 110 → 181 names, `effects_model.dart` 49 → 108, among them tuning constants and
  helpers no other part should need (`detailGoodShare`, `detailStepDownShare`, `detailWindowFrames`, `p90`,
  `mixLinear`, `lumaOf`, `bowFadeOutSeconds`, `bowByItselfSeconds`, `minAmbientLuminance`). A part whose entry grows
  as fast as its inside hides little.
- Plan B "Effect pieces and props" is the next to add renderers, most likely into `effects`.

**Proposed fix (XS decision, M cut).** The owner sets a mark for `effects` (about 13,000) and names the cut taken at
it, before plan B:
- (a, recommended) a part `weather` → `effects` with the weather renderers and recipes (about 2,800 lines): it reads
  the rig and the detail budget from `effects` and is read by `lighting` and `stage`; `effects` keeps the light model,
  the figure effects and the particles' base. It follows an existing seam (one atlas, one recipe table, one probe).
- (b) the light model as a pure bottom part (`light`, domain only) below `looks` and `lighting`, so `effects` becomes
  the renderers. Cleaner naming, but it moves the part every other part imports, and `looks`' and `lighting`'s edges
  change.
Either way the two entries are trimmed to the names other parts import (a guard like `gateway_entry_test.dart`).

**Status (2026-12-29): done, option (a)** (the owner accepted the findings as recommended on 2026-12-28, with the mark
at about 13,000): the part `weather` → `effects` (3,168 lines: the eight files named above plus `StageEffects` and
`variant_recipes.dart`, which play the weather; the rainbow's `BowLook` stayed in `effects`, in `effect_variants.dart`);
`effects` 12,345 → 9,070 lines; `effects.dart` 181 → 138 names, `effects_model.dart` 108 → 50, `weather.dart` 17, all
pinned by `test/architecture/theater_entries_test.dart`; ADR-0023's amendment "The part `weather`".

### H4 (medium): lights and clouds are two pipes that already diverged
**Evidence.**
- Three modules model the same drawn sky things twice each: `drawings` `DrawingLight` / `DrawingCloud`
  (`library/domain/drawing_lights.dart`, `drawing_clouds.dart`), `stories/stage_sets` `ScreenLight` and friends /
  `ScreenCloud`, `PlateScreenCloud`, `PlacedScreenCloud` (`domain/screen_lights.dart`, read by
  `data/library_light_lookup.dart`), `theater/lighting` `StageLightSource`, `PlateLight`, `LayerLight` /
  `StageCloud`, `PlateCloud`, `LayerCloud`. Separate models per context are right; two parallel pipelines per context
  for one kind of fact are not.
- They diverged: `FigureCatalog.lights(DrawingId)` vs `clouds(DrawingId, {FigureId? plate})`
  (`library/domain/figure_catalog.dart:61`, `:68`). `DriftDrawingLibrary.clouds` decides which cut-outs a chosen
  plate painted out (`ChosenRemoved`, `AllCutOutsRemoved`) and so which findings it still shows
  (`library/data/drift_drawing_library.dart:584-610`); `lights` takes every cut-out (`:574-582`), so a cut-out sun a
  chosen plate kept painted is no light (the batch's follow-up). The rule is a plate rule (ADR-0015, ADR-0034) and
  sits in the data adapter.
- `TheaterImages` grew from four methods to seven (`picture`, `clouds`, `setting`); each fake implements each
  (`lib/app/demo/demo_images.dart`, `tool/story_player/bundle.dart`, `tool/story_player/lights_bench.dart`).
- "Themes & design" plan 7 builds ADR-0034: a figure put back takes it out of each `ChosenRemoved` plate's `removed`
  set. After that a sun put back into a stage set's plate is painted again but not lit, and a cloud put back is both:
  the inconsistency becomes visible to families.

**Proposed fix (S + S).** First (the follow-up, widened): a domain function in `drawings/library/domain` that gives
the findings a plate still shows (from the analysis, the cut-outs and the plate's recipe), used by both readings;
`lights(DrawingId, {FigureId? plate})` as the clouds do, and `LightLookup.plateLights` per plate in `stage_sets`;
before "Themes & design" plan 7. Later (with plan B or the next drawn sky thing): one reading per module for a
drawing's or a screen's sky items (lights and clouds together, `TheaterImages.sky(DrawingRef)` in place of
`lights` + `clouds`), so the next kind is a field in three records, not a fourth pipe.

### H5 (low): the `LitSprite` port runs both ways
**Evidence.**
- `lighting/presentation/lit_sprite.dart`: 14 members after plan 1, 20 now. Five are setters the lighting part writes
  each frame (`light`, `lightDetail`, `nightLift`, `contourGlow`, `visibility`); `artComponent` hands out the
  figure's Flame component (the shadows bake from it) and `lightGlow` is a `lighting` class the figure constructs
  itself (`stage/presentation/figure_component.dart:62`). `LitBackdrop` hands out `items` and `lightItems` as Flame
  components.
- The figure renders light: `FigureComponent` bakes and draws the `SpriteLightMap` (`figure_component.dart:868`), keeps
  the night lift and the contour glow's strength, and grew 858 → 956 lines. Plan 1's reason for the port was that
  "the port stops the lights from knowing the components' insides"; it now also makes the components carry the
  lights' state.
- The basic figure animation (figure parts) and plan B's props both change what a figure is; each would have to keep
  the light map, the glow and the shadows' bake working inside `FigureComponent`.

**Proposed fix (M).** `lighting` owns a per-figure light component (the light map, the glow, the contour glow, the
night lift as a paint scale) that the figure mounts at one hook (`LitSprite.mountLight(Component)` or the figure
adding what `StageLighting.lightFor(sprite)` returns); the port keeps the read-only geometry (`role`, bounds, lift,
view, mirror, art size) and one read-only art reference for the bakes. Before the basic figure animation; not needed
for "Themes & design".

### H6 (low): the writer's mapping names theater ids in a closed list
**Evidence.**
- `stories/writing/data/llm/effect_mapping.dart:123`: `_needsLightEffect` decides whether a written light becomes a
  directed `LightStep` or stays a light effect by `const {'light:torch', 'light:cool', 'light:lightning'}` and the
  settings `const ['kelvin', 'radius', 'from', 'beam']`. Those ids and settings are defined in the theater's
  `toolkit.json` and reach the writer through the `LookVocabulary` port (ADR-0030, ADR-0028).
- A light source added as a definition (ADR-0026: "new vocabularies are open ids or definition files") with its own
  colour or shape would be mapped to a plain `LightStep` and lose them; nothing fails.
- The batch's other mapping follow-up has the same root: a variant id written after an effect
  (`weather:thunder lightning.forked`) plays but its first half is reported as an unread word (`resolveEffect` in
  `stories/script`).

**Proposed fix (S).** The vocabulary entry carries what a light needs (for example "has its own colour or shape",
or the settings a `LightStep` can hold), set by `TheaterLookVocabulary` from the definitions; the mapping asks the
entry. With the variant-id fix, in story-quality plan 6, which rewrites the stager's mapping anyway.

### H7 (low): "Balance sizes" runs a process in the presentation layer
**Evidence.** `stories/stage_sets/presentation/balance_button.dart:16`: `balanceScreen` resolves the plate, asks the
catalog for huge figures through a static on a use case (`StageSetFromPictures.hugeFigures`), computes the plate's
area with `drawings`' `containedInFlat`, the aspects from the figures, and calls `balancePlacedFigures`. The use-case
rule (ADR-0002 amendment) puts a process into the owning part's `domain/` as `…_use_case.dart`, with screens keeping
only UI state. The other path (`StageSetFromPictures.choose`) does it right.

**Proposed fix (XS).** `BalanceScreen` (`stage_sets/domain/balance_screen_use_case.dart`) with the catalog as its
port; the button calls it. Before "Themes & design" plan 12, which converts the stage set editor.

### H8 (low): size marks are kept by hand and slip
**Evidence.** A mark has slipped past unnoticed three times in a row: F6 (`theater_game.dart` 1,353), G2 (`stage`
9,767), and H1. Marks live as prose in `theater.md`, `stories.md` and §11; nothing reports them. Parts without a
mark: `effects` (12,342, H3), `stories/stage_sets` (8,686 → 9,485, now `stories`' largest part, with
`stage_set_editor_screen.dart` at 1,117), `drawings/library` (11,800). Files growing fast: `stage_lights.dart` 640 →
1,322 in seven plans.

**Proposed fix (S).** `sizeMarks` in `architecture-rules.json` (part or file → lines) and a "past mark" section in
`check_boundaries.py`'s report (a warning, not a failure; the self-test covers it), so every gate run and every
close-out sees it. Marks for `effects` (H3) and `stage_sets` (about 10,500, the candidate cut being the stage set
editor's screens) set with it.

### H9 (low): the batch's performance acceptance is unmeasured on the device that set it
**Evidence.** ADR-0037's consequence makes acceptance a number on the low-end tablet (every shadow and rig case at
`lean` within 18.2 ms raster p90, every case but the caps at `minimal`); ADR-0036 L6 says "cost is a budget, not a
hope". The plans measured on emulators and development devices; the tablet's "Measure all" per level is the owner's
step (device-check line), as is the rainbow's first-use stall. #238 (lit figures drawn black on Impeller's fast
path) shows the class of bug only a real GPU sees. "Themes & design" plan 15 measures screens, not the stage.

**Proposed fix (XS, the owner's run).** The tablet's "Measure all" per level before plan B adds renderers; the numbers
recorded in ADR-0037's note and the effects evaluation; a renderer over budget gets its per-level behaviour fixed
before new ones arrive.

### H10 (low): docs drift
**Evidence.**
- `theater.md` "Owns data" and architecture §5's `theater` row list the stage settings but not `theater.stage.detail`
  (`.version`, `.goodShows`; ADR-0037), which `theater.md` describes further down (line 702).
- `theater.md`'s `looks` row lists `schema/looks.v1.schema.json` only (v2 is there and current).
- The `lighting` row lists 13 `LitSprite` members; the port has 20.
- `theater.md` "Size" and §11 end at plan 1 (21,017 lines, `theater_game.dart` 1,211); after the batch: 28,610,
  `effects` 12,342, `lighting` 4,895, `stage` 7,787, `theater_game.dart` 1,381.
- §9's ADR list lacks ADR-0039 (built by #239) and ADR-0031 to ADR-0035 (accepted; ADR-0038, also accepted and not yet
  built, is listed).
- ADR-0020 has a note for `LightTags` but none for `SkyTags`, the second shared tag reading in `resources`.
- The glossary has "Light layer" and "Sky body" but not the batch's terms: rig, key light, practical, detail level,
  pitch black, drawn cloud, figure balancing.

**Proposed fix (XS).** One docs pass with H1's or H7's plan.

## Status of the previous review's findings (G1–G10)

| Id | Status | Evidence |
| --- | --- | --- |
| G1 | fixed, holds | `useLooks`, `SceneLookLayer.use` and `resolveSceneLook` take `required AudienceLimits limits` (PR #223); the new scary looks (`pitchBlack`, `lightning.forked`, `lightning.diagonal`, `clouds.storm`) carry gentle variants; the side plan story-audiences adds `little` through `limitsFor` and the shell's `ShowAudience` |
| G2 | fixed, new marks kept | The part `lighting` with `LitSprite` and `LitBackdrop` (#227); `stage` 7,787 under 9,000, `lighting` 4,895 under 6,000; `theater_game.dart` past its rule again (H1); the port's growth is H5 |
| G3 | fixed | `story_request.dart` 569 (cap 750); `stories/writing` 7,635 under its mark of 9,000 (the modifiers moved to `playwright`) |
| G4, G5, G6 | fixed | PR #223 (`gateway_entry_test.dart`, the settings cards, `storeParts` read by the F-Droid guard) |
| G7, G8 | placed | With the next key-service change (`TASKS.md`); no key-service change in this window |
| G9 | placed | "Themes & design" plan 7, revision 2 |
| G10 | fixed, drifted again | PR #223's docs pass; new drift in H10 |

## The new mechanisms as built
- **The part `lighting` and its ports.** `lighting → effects, looks`; `stage` implements `LitSprite`
  (`FigureComponent`) and `LitBackdrop` (`BackdropComponent`), and `TheaterImages` implements `lighting`'s
  `StageLightReader` and `StageCloudReader`, so the lights read what they need without importing `stage`. Sound; H5 is
  about the port's direction, not its existence.
- **One rig.** `LightRig` (pure, `effects/domain`), composed only by `resolveSceneLook` and `SceneLookLayer` (`rigOf`,
  `mixRigs`), interpolated by `StageGrade`, computed per pixel in one shader pass; the light sources' Kelvin in
  `toolkit.json`, times and weathers in `times.json` and `weathers.json` (looks version 2 with a schema and a read
  mapping for version 1). A probe and a pack test keep one sun per scene.
- **Detail by measured speed.** `StageDetail` and `DetailBudget` (one table), the meter `StagePace` owned by
  `TheaterScreen`, the level per device in `StagePreferences`, never in a story; every renderer of plans 3–6 reads the
  budget.
- **Drawn clouds without a format change.** "Cloud" is read once from the open `kind` words (`resources`' `SkyTags`),
  found per plate in `drawings`, carried by `stories/stage_sets` as screen clouds, drawn by `lighting`'s
  `DrawnClouds`; no scan prompt change (the inventory 11 of 11).
- **Figure balancing.** `balanceFigures` (pure, `stories/stage_sets/domain`, stable when run twice) inside the use case
  that makes stage sets from pictures; the stage's own guard rail (`FigureHeightLimits`, 0.10–1.00 of the stage's
  height) is separate and wider, so the two rules don't fight.
- **The writer's lights.** The vocabulary reaches the writer through `LookVocabulary` (the theater's definitions);
  the live check ran on the eval key (0.14 USD) and its numbers are committed, no story text.

## What the next batches need

| Batch item | Structure today | Prerequisite |
| --- | --- | --- |
| "Themes & design" plan 7 (item pages and links, ADR-0034: a figure put back, plates follow) | the plate rule in `DriftDrawingLibrary.clouds`; lights ignore chosen plates | H4's first step before plan 7, so a put-back sun is lit like a put-back cloud |
| "Themes & design" plan 8 (story format v7, `everyonePlays`, `leftOut`) | the writer's request at its ceilings | H2: a test of the largest input with the new brief fields; if it doesn't fit, plan 6 first |
| "Themes & design" plan 9 (made together, the end of a show in `theater/stage/presentation`) | `theater_game.dart` 1,381, past its rule | H1 before plan 9, so the show's end comes as its own component |
| "Themes & design" plans 12 and 13 (the stage set editor, the theater's frame and settings) | `balanceScreen` in the editor's presentation; `stage_set_editor_screen.dart` 1,117; the "Effects look" setting's future open (ADR-0036's note) | H7 before plan 12; the owner's answer on the crayon style before plan 13 converts `StageSettingsScreen` |
| Story-quality plan 6 (the writer pipeline) | one request with flat ceilings; `staging_mapping.dart` 1,181; `_needsLightEffect`'s closed list; the variant-id follow-up | H2's budget table and worst-case tests, H6 and the variant-id fix in the stager's new mapping; it runs before plan B |
| Plan B "Effect pieces and props" | `effects` 12,342 without a mark; `TheaterImages` with seven methods; the writer's request full | H3's decision (and the cut if taken), H8's marks, H9's tablet numbers, H2 through plan 6; props that are lit implement or reuse the lighting hook (H5) |
| The basic figure animation | `FigureComponent` 956 lines, rendering the light map | H5 first, so a figure in parts keeps its light without the component knowing it |

## Verdict
The batch rebuilt the stage's light and weather and kept every boundary, data owner and format rule; the part
`lighting` is the cut review G2 asked for, and the rig, the detail levels and the looks version 2 are clean
mechanisms with guards. What it shows is a pattern of growth: the new code went where it was easiest to reach (the
game, the bottom part, a second pipe beside the first), and the marks that should have flagged it are prose nobody
measures. Two things should be done before "Themes & design" starts, because its plans step on them: the game back
under its rule (H1) and the plate rule in the domain with lights per plate (H4's first step); the small use case and
docs pass ride along (H7, H10), and the marks become data (H8). Two decisions belong before plan B: how `effects` is
cut (H3) and that story-quality plan 6 carries the request budget (H2).

## Recommended order
1. Now: the owner decides H3 (a mark for `effects` with the cut named: `weather` recommended) and that H2's budget is
   part of story-quality plan 6.
2. Before "Themes & design" starts: one single plan "review-fixes-lights-stage" with H1, H4's first step (the plate
   rule in `drawings/library/domain`, lights per plate: the batch's follow-up), H7, H8 and H10 (about a day; no
   behaviour change except that a cut-out light kept on a chosen plate is lit).
3. Before plan B: story-quality plan 6 with H2 and H6; H3's cut if the owner takes it; the owner's tablet run (H9).
4. Before the basic figure animation: H5. With plan B or the next drawn sky thing: H4's second step (one sky reading).

## In good shape
- **Boundaries:** 0 violations across 7 modules and 29 parts; `lighting` imports nothing from `stage`; the domains
  stay pure (the new `effects/domain` and `lighting/domain` files import only `dart:math`, `dart:typed_data`, their
  own part and model entries, and the barrels by `show`).
- **Data ownership:** every new fact has one owner and one reading (`SkyTags` in `resources`, plate clouds in
  `drawings`, the contain rule in `drawings/rendering`, balancing in `stories/stage_sets`, the detail level in
  `theater`); no table is read across a module.
- **Formats:** no story, stage set or scan change; the looks definitions bumped to version 2 with a schema and a read
  mapping, as ADR-0036 L3 asked.
- **Safety:** the audience limits apply to the new looks by data (`scary` and `gentle` on the definitions), fail
  closed for unknown audiences, and the side plan's fourth audience joined through the same function.
- **Robustness:** new times, light sources and settings are open ids and definitions (with H6's exception); unknown
  look ids fall back as before.
- **Tests:** the probe reports the rig, the suns, the detail level, the figures' light, the shadows, the weather and
  the clouds; `one_sun_test.dart` walks the packs; the batch's device test file covers each plan's visible result.

## Checks run
- `python3 scripts/check_boundaries.py` and `--self-test`: pass (0 violations; harness `tool`: 120 imports in 16
  files), also run at f51b7e7e for the before numbers (105 in 13).
- `okf_validate.py docs`: conformant, the known warnings.
- `flutter test` was not run locally for this report; the batch's last code merge `8b2a36ad` passed CI run
  52252208320 (`checks`: format, analyze, `flutter test` with `test/architecture`); the close-out `2572e98a` is
  docs-only.
- Line counts: `wc -l` over every `.dart` file in `lib/features` at f51b7e7e (a separate worktree) and at 2572e98a
  (`*.g.dart`, `*.steps.dart` and `key_service_api/` left out), and `git show <rev>:<file>` for the per-merge series;
  barrel widths by parsing the `show` lists at both commits. Line numbers read from the files at 2572e98a.
