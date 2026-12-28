---
type: Plan
title: "M5 · Lights & stage · 6/8 · Drawn clouds darken and drift"
description: "Sixth plan of the batch: a cloud the child drew is found through the AI scan's open kind tag (the word cloud, which the scan already answers), read in one place in resources; a cloud cut out as a fixed figure leaves the stage set's flat image and plays as a layer that darkens with rain and storm, drifts with the wind and wraps at the picture's edge; a cloud painted on the plate darkens in place. No scan record, scan answer or story format change; a 0 USD inventory checks how often the scan names clouds, and only a poor result leads to a reworded scan question, measured for up to 0.10 USD with the owner's go."
tags: [plan, theater, lighting, drawings, stories, stage-sets, resources, clouds, ai-scan, weather, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T12:00:00Z }
contract_version: 3
plan_id: drawn-clouds
milestone: M5
batch: "Lights & stage"
revision: 2
approval: "approved by the owner 2026-12-26 with the batch ('alright as recommended')"
mode: detailed
baseline: 3c1156a5
---
# M5 · Lights & stage · 6/8 · Drawn clouds darken and drift

Ticket: none. `TASKS.md`, M5, batch "Lights & stage", line 6. Inputs:
- the owner, 2026-12-25 (FIRST_DRAFT.md, "Lights round (owner, 2026-12-25)"): "if clouds are drawn they should be
  found by the scan and be darkened during storm and moved maybe";
- the mock-up (the drawn cloud of the made-up boats drawing): https://claude.ai/artifact/Df8DQVZhY5hwB4D6WKuPdo;
- what the scan answers today: its instructions name a cloud as scenery that is a figure of its own
  (`drawings/ai_scan/data/ai/scan_request.dart`, "scenery (a house, a tree, the sun, a cloud)"), and the tag category
  `kind` is open (`resources/domain/tag_set.dart`). The sample pack's boats drawing has the figure "die Wolke" with
  `kind: [nature, cloud]` and the role `fixed` (`assets/samples/drawings/sample-boats.json`);
- how lights already do it: light figures leave the flat image as layers and plate lights stay
  (`stories/stage_sets/domain/screen_lights.dart`, `drawings`' `FigureCatalog.lights`, `TheaterImages.lights`; plans
  glow-tags and lights-and-toolkit).

Mode **detailed**: additions to three modules' public interfaces (compatible) and a possible paid measurement.

**Approval:** approved by the owner 2026-12-26 with the batch "Lights & stage" ("alright as recommended").

**When and where:** after plan 5 is merged; worktree `../kritzel-theater-next`, branch `feat/drawn-clouds` from
`origin/main`.

**Format check (the coordinator's question):** "found by the scan" needs **no** change of the scan's answer, the
scan record (`analysisRecordVersion`, `scanFormatVersion` 3) or any stored format: `kind` is an open tag category
and already carries `cloud`. The additions below are new read methods (compatible). So this is not a stop-and-ask
item. The only owner item is Decision 5's conditional budget.

## Outcome and scope
- **Outcome:**
  - a drawn cloud that was cut out as a fixed figure plays as its own layer: in `cloudy`, `rainy`, `snowy` and
    `stormy` weather and under `weather:clouds`, `weather:wind` and `weather:storm` it darkens (rain a little, storm
    strongly), drifts with the wind and re-enters at the other edge of the picture; lightning lights it for a moment;
    in fair weather it stays exactly as drawn;
  - a cloud that is still part of the background plate darkens in place and doesn't move;
  - a cloud that is a cast role (it speaks or the script moves it) is an actor like any other and is left alone;
  - the developer's AI wishes screen is not involved; nothing is asked of the family.
- **Acceptance:**
  - unit tests: `SkyTags.of` (kind words `cloud`, `clouds`, `rain cloud`, `storm cloud`, `thundercloud` → cloud;
    `cloudberry`, `sheep` → none; upper case and plural forms); `cloudFigures(screen)` (fixed silent placements
    only); `FigureCatalog.clouds` (findings with the kind word that the plate still shows; none after the figure
    was cut out and removed from the plate); the drift (speed by weather, wrap at the picture's rectangle, still in
    fair weather, still with reduced motion) and the darkening by weather;
  - a stage set with a cloud figure paints a flat image without it (its recipe key changes, so stored flats repaint)
    and plays it as a layer; widget tests at phone and tablet sizes, portrait and landscape, on the built stage:
    fair weather: the layer at its drawn place; `stormy`: darker and moving; a plate cloud: the probe reports its box
    and darkening;
  - `integration_test/lights_stage_test.dart` gains a made-up stage set with a cloud figure in a storm scene, and
    `stage_sets_from_image_test.dart` still passes (Android phone and tablet in CI);
  - the inventory's result is recorded (Decision 5).
- **Non-goals:** clouds the stage draws by itself (none since plan 5); a cloud as an effect piece (`effect:cloud`
  of plan B "Effect pieces and props": a family's cloud that a `weather:clouds` effect may show; this plan reads only
  what is drawn in the scene); rain falling from a cloud's place; changing the scan's wire key `light` (plan B); a
  migration of anything.

## Repository and architecture
- **`resources/domain/sky_tags.dart` (new, pure):** `SkyTags.of(TagSet?)` and `SkyTags.fromKindWords(words)` →
  `SkyKind.cloud` or null: the one reading of "this is a cloud", used by `drawings` (plate findings), `stories`
  (stage set screens) and `theater` (figures), so ADR-0020's admission rule holds, as for `LightTags`. Open for
  later kinds (a drawn star field) without a format. A drawn rainbow needs no `SkyTags` kind (revision 2): the scan
  already names it with the `lightsource` word `rainbow` (`LightTags`, plan glow-tags), and plan 5 uses that.
- **`drawings`:** `DrawingCloud {box, finding}` (`library/domain/drawing_clouds.dart`) and
  `FigureCatalog.clouds(DrawingId)` beside `lights` (the findings whose kind is a cloud and which the plate still
  shows); `drawings.dart` exports both.
- **`stories/stage_sets`:** `screen_lights.dart` gains `ScreenCloud` (`PlacedScreenCloud`, `PlateScreenCloud`),
  `cloudFigures(screen, lookup)` and `screenClouds(screen, lookup)`; `LightLookup` gains `figureSky(figure)` and
  `plateClouds(plate)`; `screenRecipe(screen, lights:, clouds:)` leaves cloud figures out of the flat image
  (`stage_set_flats.dart`); `StageSetCatalog.flatClouds(drawing)` beside `flatLights`.
- **`theater`:** `StageCloud` (`PlateCloud(box)`, `LayerCloud(figure, x, y, scale, facing)`) in
  `lighting/domain/stage_cloud.dart`; `TheaterImages.clouds(DrawingRef)` (stage; adapters in
  `performance/presentation/stage_theater_images.dart`, the demo and the fakes); `FigureImage.sky` for a figure
  played by the script. `lighting/presentation/drawn_clouds.dart` (new): mounts the layer clouds between the
  backdrop and the figures (inside the picture's clip), moves them, and draws their darkening as a colour filter
  toward `#3A4254` (rain 0.3, downpour 0.4, storm 0.62, snow 0.15, cloudy 0.2); a plate cloud gets a soft dark
  ellipse from the weather atlas with `BlendMode.multiply` over its box, before the grade. Drift in stage units per
  second: cloudy 6, rain 10, wind 30, storm 60, in the wind's direction (left to right without one); a layer that
  left the picture re-enters at the other edge. The weather's values are keys of `weathers.json` (`cloudDark`,
  `cloudDrift`).
- **The scene looks' rule for sky bodies** is untouched: a cloud is not a sky body; `SkyBodies.asDrawn` also keeps
  clouds still and undarkened.

```mermaid
flowchart LR
  scan["AI scan answer (unchanged): kind words"] --> tags["resources: SkyTags (new)"]
  tags --> drawings["drawings (changed): FigureCatalog.clouds, DrawingCloud"]
  tags --> sets["stories/stage_sets (changed): cloud figures leave the flat image"]
  drawings --> images["TheaterImages.clouds (new method)"]
  sets --> images
  images --> clouds["lighting: DrawnClouds (new): darken, drift, wrap"]
  weather["weathers.json (changed): cloudDark, cloudDrift"] --> clouds
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. How a cloud is known | The open `kind` tag's word, read in `resources` | The scan already answers it; no format, no wire change. Rejected: a new tag category `sky` or a `lightsource` word `cloud` (a cloud is no light; both change the scan's answer and need a paid re-measurement); waiting for plan B's `effect:cloud` (that marks a piece for an effect, not a cloud in this scene) | repo, owner 2026-12-25 |
| 2. Which clouds move | Fixed figures only (cut out, not a cast role); plate clouds only darken | A plate cloud can't move without a hole; an actor cloud belongs to the script | owner ("moved maybe") |
| 3. Fair weather | As drawn: no drift, no darkening | The child's picture stays the picture; the weather is what changes it | owner (the drawing first) |
| 4. Where the darkening is drawn | On the cloud, before the grade | The rig then lights it like everything else, and lightning lifts it | ADR-0036 |
| 5. Does the scan find clouds often enough? | A 0 USD inventory first (`test/eval/drawn_clouds_inventory.dart`): over the kept scan answers on this machine (`build/eval/`, never committed), the made-up set's expected answers and the sample pack, count the drawings with a drawn cloud and those whose answer names it with the kind `cloud`. At 80 % or more: nothing else. Below: one sentence added to the scan's lights paragraph ("every drawn cloud is a figure of its own with the role fixed and the kind cloud") and a re-measurement of the scan on the eval set, **up to 0.10 USD, only with the owner's go** (a wording change of a measured prompt) | The owner: "everything … checked against ai for real usage"; a prompt is changed only with a measurement | owner 2026-12-23; **owner question (not blocking)** |
| 6. Families' corrections | A family that renames the kind in the figure sheet (tags are editable) changes what the stage reads | The tags are the family's data | repo |

## Tasks
### T1 — The reading and the inventory
- `resources/domain/sky_tags.dart` with its export; `test/eval/drawn_clouds_inventory.dart` and its test (skipped
  without the local records, as the other inventories); the result into
  [ai-scan](../evaluations/ai-scan.md) ("Drawn clouds") as numbers only.
- Check: `flutter test test/features/resources`; the inventory run locally.
- Stop if: the inventory is under 80 %: report to the owner with Decision 5's question; the rest of the plan goes on
  (the stage reads whatever clouds are named).

### T2 — Drawings and stage sets
- `FigureCatalog.clouds`, `DrawingCloud`; `ScreenCloud`, `cloudFigures`, `screenClouds`, `LightLookup`'s two
  methods and their adapter, `screenRecipe`, `StageSetCatalog.flatClouds`.
- Check: `flutter test test/features/drawings test/features/stories/stage_sets`; `python3 scripts/check_boundaries.py`.

### T3 — The stage
- `StageCloud`, `TheaterImages.clouds`, `FigureImage.sky`, the adapters and fakes, `DrawnClouds`, the two weather
  keys, `TheaterProbe.clouds`.
- Check: `flutter test test/features/theater`; the widget tests of Acceptance.

### T4 — Docs, delivery
- Docs: `docs/modules/resources.md`, `drawings.md`, `stories.md`, `theater.md` (the new read methods and the
  layer), `docs/effects-catalog.md` (the row "drawn clouds"; "Wanted": `effect:cloud` pieces stay with plan B),
  the glossary ("Drawn cloud"), `TASKS.md` (a note on plan B's line: a cloud piece is what `weather:clouds` shows
  when a family has one), `docs/log.md`.
- Batch pipeline; next branch `feat/figure-balancing`.

## Verification
All gates of CLAUDE.md "Build & test"; `lights_stage_test`, `stage_sets_from_image_test`, `stage_set_drafts_test`
and `sample_stories_test` on Android phone and tablet in CI (the sample pack's boats set has a cloud: its flat image
changes). Deferred: the owner's look at the boats story in a storm on a phone and a tablet.

## Authority
Repository edits in `lib/features/resources/**`, `lib/features/drawings/**`, `lib/features/stories/stage_sets/**`,
`lib/features/theater/**`, `lib/app/demo/**`, `assets/theater/looks/weathers.json`, `test/**`, `integration_test/**`,
`docs/**`, `TASKS.md`. Compatible additions to the public entries of `resources`, `drawings`, `stories` and
`theater`; no new module dependency (`theater → stories, drawings, resources` and `stories → drawings, resources`
exist). No paid request unless the owner agrees to Decision 5's measurement. VCS writes as the batch pipeline
describes. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25: the reading of the
word lives once in `resources`; each module keeps its own data and adds a read method; no cycle, no new arrow).
Submitted for the owner's approval with the batch.

Revision 2 (2026-12-26, the owner's follow-up on a rainbow: "no figures/sprites unless prop or figure by the
families, in that case it is used and emanates"): one sentence corrected. The drawn rainbow is found through the
light tags that exist, so it is not a later `SkyTags` kind; nothing else in this plan changes.

Approved by the owner 2026-12-26 with the batch ("alright as recommended"); revision 2 stands.

Note (2026-12-26, no revision): the owner chose option (a) for the flats gap of plan lights-quick-wins ("Should I add (a) to the start of 'Lights & stage'?": "yes"); plan 1 (revision 2) makes the picture's rectangle the plate's rectangle in stage-set screens. The drift's wrap at the picture's rectangle reads that rectangle. Nothing in this plan's tasks changes.

## Execution notes (nonbinding)
- Start 2026-12-28 on `feat/drawn-clouds` from `origin/main` 439b035b (PR #240 merged; baseline 3c1156a5, the newer
  commits are plans 1 to 5, which this plan builds on), with plan 5's Done commit. No files had local changes before
  the first edit.
- T1 done: `resources/domain/sky_tags.dart` (`SkyKind.cloud`, `SkyTags.of`, `SkyTags.fromKindWords`: the last word
  ends in `cloud`/`clouds`, or `wolke`/`wolken` for a family's German word), exported; the inventory
  (`test/eval/drawn_clouds_inventory.dart` and its test; the real set read from `KRITZEL_CLOUD_INVENTORY`, e.g.
  `../kritzel-theater/samples`, whose kept answers are in `samples/eval-records/ai-scan/`, not `build/eval/`). Result:
  the app's scan model named 11 of 11 drawn clouds (made-up set 8 of 8 drawings, sample pack 2 of 2, real set 1 of 1):
  above 80 %, so no scan question change and no paid measurement (Decision 5 closed). Numbers in the AI scan
  evaluation, "Drawn clouds".
- T2 done (2026-12-28): `drawings`: `DrawingCloud`, `plateClouds` (the plate lights' rule shared as
  `findingsOnPlate`), `FigureCatalog.clouds(DrawingId, {FigureId? plate})`; `stories/stage_sets`: `ScreenCloud`
  (`PlacedScreenCloud`, `PlateScreenCloud`), `cloudFigures`, `screenClouds`, `LightLookup.figureSky` and
  `plateClouds` (adapter `LibraryLightLookup`), `screenRecipe(…, clouds:)` and the preview flat leave cloud figures
  out, `StageSetFlats.cloudsOf`, `StageSetCatalog.flatClouds`, `StageSetShowImages.clouds`. Decision: the clouds a
  plate shows are read per plate (the optional `plate:` reads its recipe: a stage set's chosen plate keeps the
  cut-outs it didn't paint out), because a cloud cut out by the scan usually stays on a stage set's plate (the sample
  pack's boats set: its cloud, finding 8, is a cut-out kept on `sample-boats-plate-0-1-2-3-4-5-9`, so it plays as a
  plate cloud, not a layer, and the boats flat image does not change; the plan's note assumed a layer). The lights
  keep the drawing-level reading (plan 5's finding: a cut-out sun kept on a plate is no light source; the same
  `plate:` reading would fix it, noted in `TASKS.md`). A cloud figure with a light word plays as a light layer. Checks:
  `flutter test test/features/stories/stage_sets test/features/drawings/library test/features/theater/performance`
  (661 passed); boundaries pass.
- T3 done (2026-12-28): `lighting/domain/stage_cloud.dart` (`StageCloud`: `PlateCloud`, `LayerCloud`;
  `StageCloudReader`; `CloudHold`, `CloudWeather`, `cloudHoldOfStep`, `wrappedCentre`, `cloudShade` #3A4254),
  `lighting/presentation/drawn_clouds.dart` (`DrawnClouds`: one per backdrop view, priority between the drawing and
  the light layers, inside the grade, clipped to the picture; layers move by the weather's drift and wrap, darken with
  `ColorFilter.mode(…, srcATop)` (no colour matrix, the paint stays source-over); plate clouds get a soft radial
  ellipse multiplied over their box), `weathers.json` `cloudDark`/`cloudDrift` (cloudy 0.2/6, rainy 0.3/10, snowy
  0.15/6, stormy 0.62/60; schema, `WeatherValues`, `StageLook`), `SceneLookLayer.cloudWeather` (the scene weather's
  values while its streams play, a step's by its renderer and variant, a wind's in its direction; still for
  `SkyBodies.asDrawn` and reduced motion), `StageEffects.lookOf`, `TheaterImages.clouds` (adapters
  `StageTheaterImages` with `StageSetShowImages.clouds` through `openShow`, the demo, the labs and every fake),
  `FigureImage.sky`, `StageLighting.load(…, clouds:)`/`cloudsOf`, `TheaterProbe.clouds`. Decisions: the steps' values
  come from the matching scene weather (`clouds` → cloudy, storm clouds → stormy's darkening, `rain` → rainy,
  `hail` → rainy, `snow` → snowy, a storm's wind (strength ≥ 0.9) → stormy's drift); the two values no weather
  carries are named constants (downpour 0.4, wind 30); with "Weather looks: off" the clouds drift but don't darken
  (the darkening follows the grade, the drift the weather, as the rain does); a script's canvas item whose figure is a
  cloud (`FigureImage.sky`) drifts and darkens the same way, behind the other items (the plan's use of
  `FigureImage.sky`); a plate cloud's ellipse is a radial gradient, not the atlas's disc (no colour filter needed
  for its dark colour, safe on Impeller). Checks: `drawn_clouds_test.dart` (12: the weathers' values, the scene
  look, the steps, `CloudWeather`, the wrap, the component: fair, storm, a left wind with the wrap, reduced motion,
  the image-draw guard), `drawn_clouds_screen_test.dart` (four sizes: fair at its drawn place and undarkened, the
  storm 0.62 and moving, the plate cloud darkened in place; a storm step; a scene as drawn);
  `flutter test test/features/theater test/features/resources test/app` 1126 passed; analyze clean.
  `integration_test/lights_stage_test.dart` gains the cloud test (a made-up stage set on the street sample's automatic
  plate with its cloud placed back as a fixed figure; fair and storm, screenshots `drawn-cloud-fair` and
  `drawn-cloud-storm`).
- Device checks (2026-12-28, own temporary CI-like Pixel Tablet AVD, API 34, swiftshader, cold boot, animations off,
  settle hook 137 s, `--flavor play`): `lights_stage_test` twice (all passed; the cloud test in the second run for both
  a layer (the street sample's automatic plate with its cloud placed back as a fixed figure: fair 0/0, storm dark 0.62,
  moved 72 units) and a plate cloud (the boats sample's cloud on its chosen plate: storm dark 0.62, moved 0, box
  unchanged)); `stage_sets_from_image_test` and `stage_set_drafts_test` passed. Screenshots looked at: on the GPU the
  layer turns storm grey through its colour filter and the plate cloud's soft ellipse multiplies dark over the
  painted cloud; the rest of the picture keeps the storm's grade. Finding: no sample flat image changes (the boats'
  and the street's clouds are cut-outs their chosen plates keep painted, so they play as plate clouds), unlike the
  plan's verification note. The AVD was deleted afterwards.
- Code review (`/code-review` medium, 4 findings, all confirmed and fixed in 485f6c40, each with a test that fails
  without the fix): a new backdrop view (a pan or travel in a storm) started undarkened and eased in again (now it
  starts where the weather stands); with "Weather looks: off" a step still darkened the clouds (now the darkening
  follows the grade for steps too, as documented); the scene weather's values came back while a step's stream played
  after the weather's own streams had ended (now only while its own streams play); a canvas cloud that is also a
  light drifted away from its glow (now a glowing cloud stays where it is drawn).
- T4 done: docs (`resources.md`, `drawings.md`, `stories.md`, `theater.md` with its level-2 diagram, the effects
  catalog's row "Drawn clouds" and plan B's row, the glossary's "Drawn cloud", `TASKS.md` with plan B's note, this
  plan ticked, the device check's sentence and the follow-up "lights per plate", `docs/log.md`); `document-with-okf`
  impact check: the theater's port list and the looks keys gained the clouds, "Clouds draw nothing" now names the
  weather's clouds only; OKF validator conformant (5 known warnings). Finding (not this plan's, in `TASKS.md`): the
  drawn lights read only the automatic plate, so a cut-out sun kept painted on a chosen plate is no light source
  (the street sample's sun of plan 5's report has this cause).
- "Measure all" on the iPad Pro 13-inch (M5) simulator, before (`main` 95bec1d4) and after (this branch, the lights
  bench's meadow with two drawn clouds): storm cases +0.2–0.5 ms raster p90, fair cases unchanged, no new frame over
  16.7 ms; recorded in `docs/evaluations/effects.md`, "Drawn clouds".
- Local gates on the final state (2026-12-28): `dart format` (0 changed), `flutter analyze` (no issues), `flutter test`
  (5147 passed, 32 skipped), `check_boundaries` (0 violations), `check_spdx`, `check_licenses.sh` (allowlisted only),
  OKF validator (conformant, 5 known warnings); `origin/main` 95bec1d4 merged in (docs only; `docs/log.md` conflict
  resolved by keeping both entries). Intent: push `feat/drawn-clouds` and open its PR; the coordinator watches CI and
  merges.
- Pushed `feat/drawn-clouds` (head a3ec2bbc) and opened PR #243 (https://github.com/AlSherif/kritzel-theater/pull/243);
  runs: CI 52204529111, Platform 52204529109, CLA 52204529119. This note stays local (no notes-only push).
- Done: merged 2026-12-28 as PR #243 (merge commit 56ff73ec); the owner's device checks are open (the boats story in a storm, a cloud cut out and placed back as a figure, on a phone and a tablet) and the low-end tablet's "Measure all". Not to be resumed.
