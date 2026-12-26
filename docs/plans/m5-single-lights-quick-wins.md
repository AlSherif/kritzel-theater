---
type: Plan
title: "M5 · Single plan · Lights quick wins"
description: "The three quick wins of the lights round (owner, 2026-12-25: 'Quick wins now -> ok'): the time's light cone and every crayon hatch of light and darkness go, the stage adds no sun, moon or stars any more, and everything outside the picture's rectangle is black with the stage clipped to the picture, in the show, the editor and the previews. A clear day keeps its mild shadows without the corner sun; the time's light stays as the grade's colours, the low sun's shadows and a pool on the role the scene names. No format bump, 0 USD. The lighting rig itself is the later plan 'Lights & stage'."
tags: [plan, theater, effects, lighting, looks, stage, shadows, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T18:00:00Z }
contract_version: 3
plan_id: lights-quick-wins
milestone: M5
batch: "Single plan"
revision: 1
mode: detailed
baseline: 3c1156a5
---
# M5 · Single plan · Lights quick wins

Ticket: none. TASKS.md, M5: "Lights quick wins". Source: the lights round of 2026-12-25 (research and concept, no
repository change; its report's findings 1, 3, 4 and 5 and its implementation outline, items 1 to 3) and the owner's
feedback on it the same day, recorded in FIRST_DRAFT.md, "Lights round (owner, 2026-12-25)".

**Approval:** approved by the owner 2026-12-25 ("Quick wins now -> ok"), scope = the lights round's items 1–3. The
decisions this plan adds on top (Decisions 1 to 4) are listed for the owner under "Notes for the owner"; none blocks.

Mode **detailed**: three stage behaviours change in every story, a shader's uniforms change, the test probe's lighting
record changes, and two ADRs get a note. No new module, part or module dependency, no data moving, **no story format
bump** and no change to the looks format's schema (Decision 5). **Size: M** (8 tasks). **Budget: 0 USD** (no AI call).

**When and where:** after this plan's docs PR. Worktree `../kritzel-theater-next` (or a fresh one from `origin/main`
when that one is busy), branch `feat/lights-quick-wins`.

## The owner's decisions (2026-12-25, verbatim)
- "Quick wins now -> ok"; "'Lights & stage' plan after M5 -> ok".
- Q1, "Remove the crayon hatching from light and darkness?": "absolutely. even for for other things: I am not sure if
  we want that crayon look at all. some beatifully rendered glittering rain and snow might be nicer, spark definetely
  no crayon. Clouds is the only thing where it may be okay, but they should definetyl look better too, or maybe we
  don'T even need to show clouds if none were drawn." **This plan removes the hatch from light and darkness only.**
  The crayon look of rain, snow, sparks and clouds is the plan "Lights & stage"'s, recorded in TASKS.md.
- Q2, stars: "if there are stars, they should be used, if not we can skip them. if stars were added as figures they
  should be used. if stars were added as prop, they may be used during night. and if the story asks for it we can
  always add stars but maybe we just go for tiny emanating point lights or whatever fits, without a sprite or figure".
  So the added corner sun, moon and stars go; stars a story asks for, as point lights, are "Lights & stage"'s.
- Q5, tall pictures with wide black bars, keep or zoom: "agreed, plan zoom for later". The black bars stay; the zoom is
  a TASKS.md line.
- The shadows' rule (owner, 2026-12-24, plan [shadows](m4-single-shadows.md)) stays: "I think when a sun is visible,
  mild shadows under the feet , like shadows:cast sound slike, is good. When there is an actuall lightsource that
  lights the scene or especially directed light, then we should have real shadows."

## Outcome and scope
1. **No cone, no hatch.** No beam is drawn for the time of day. No light and no darkness is drawn with crayon strokes
   in either effect style: the night's darkness, a beam, a glow and a magic halo look the same in `paper` and `crayon`
   (their `paper` drawing). The crayon look of rain, snow, sparks, clouds and the other drawn pieces is unchanged.
2. **No added sky bodies.** The stage adds no sun, no moon and no stars. Drawn ones (plate lights, light layers, canvas
   items, cast figures with a light word) behave as today: shown and hidden by the time, glowing, keeping their pools.
3. **A black frame, the picture is the stage opening.** In a scene whose backdrop is a picture, everything outside the
   picture's rectangle is `#000000`: outside the 16:9 stage and inside it beside the picture. The grade, lights,
   weather, shadows, scene changes and figures end at the picture's edge. A scene without a picture (a canvas backdrop,
   plain paper) fills the whole 16:9 stage as today. In the show, the story editor's stage, `SceneStartView`,
   `StagePreview` (its rounded corners stay) and the developer player's labs. The portrait hint band stays, on black.
4. **Figures stay visible.** A role told to stand beside the picture stands at the picture's edge instead (Decision 4).
5. **Shadows as today.** The same scenes get mild, real or no shadows as before (Decision 1).
6. **Not slower.** "Measure all" before and after on one simulator shows no lab slower (T7).

**Non-goals** (each is "Lights & stage" or its own TASKS.md line): the lighting rig (ambient pair, key, edge glow,
light that multiplies), new times, Kelvin sources, the day ↔ night path with a moving sun, a blue night, forked
lightning, the crayon look of weather pieces and sparks, drawn clouds and stars used by the stage, the zoom for tall
pictures, figure balancing, the stage set editor's and the story cards' paper beside a plate
(`stories/stage_sets/presentation/stage_set_canvas.dart`, `stories_tab.dart`), the writer's prompt, the looks
definitions' labels and hints (the `darkRoom` hint's words "or corner sky" are dropped, nothing else).

## Repository and architecture
All paths from the repository root; commands run there. Everything is inside `theater` (parts `effects` ← `looks` ←
`stage`; `python3 scripts/check_boundaries.py` enforces it), the developer player `tool/story_player/` and docs.

What exists (baseline `3c1156a5`):
- **The time's light:** `StageLights._refreshTimeLight()` (`lib/features/theater/stage/presentation/stage_lights.dart`)
  mounts a `DirectedLight` from `lowSunAt()` (or a moon) onto `scene.lightOn`, else the figure farthest from the sun;
  `_pools()` gives the grade a `LightPool` at its target; `castLights()` adds a `lowSun` or `moon` light from
  `_timeLightFrom()`. `DirectedLight` (`effects/presentation/directed_light.dart`) is also the writer's beam
  (`stage_effect_player.dart`, `lighting_steps.dart`).
- **Hatches:** `DirectedLight._paintHatch`; `uHatch` in `shaders/stage_grade.frag` (set from `StageGrade.hatch`, by
  `SceneLookLayer._setGrade`); `LightGlow._crayonGlow` and its crayon rays (`light_glow.dart`); `MagicGlow`'s ring of
  dashes (`magic_glow.dart`); `StageLight` with `shaders/paper_light.frag` (`stage_light.dart`, the fallback light of
  `StageEffects.play` when the look catalog has no definition; `loadLightShader`).
- **Added sky:** `cornerSky()` (`effects/domain/light_rules.dart`), `CornerSky` (`light_glow.dart`),
  `StageLights._refreshCorner()`, `TimeLook.cornerSun/cornerMoon` (`effects/domain/scene_time.dart`, read from
  `corner` in `assets/theater/looks/times.json` by `looks/domain/look_values.dart`), the corner moon's pool in
  `_pools()`, the corner sun in `_mildSun()`; and `SkyCutouts` (`stage_light.dart`) in the fallback light.
- **Frame:** `_letterbox` `#2A0E14` in `stage/presentation/theater_screen.dart` and three labs;
  `BackdropComponent` (`backdrop_component.dart`) contains the picture on `Fill.paper` and knows `drawingRect`.
  `TheaterScreen`, `SceneStartView`, `StagePreview` and `stage_settings_section.dart` all show a `TheaterGame`, so one
  change in the game covers the show, the editor and the previews.
- **No golden files exist** (no `matchesGoldenFile` in the repository); the labs and the integration tests write
  screenshots as artifacts, compared by eye.

```mermaid
flowchart TB
  subgraph world["TheaterGame.world, back to front"]
    grade["StageGrade (changed: no uHatch)"]
    scenery["BackdropComponent views (unchanged: drawingRect)"]
    figures["figures (changed: rest inside the opening)"]
    lights["StageLights (changed: no CornerSky, no time cone)"]
    front["looks front, effects front, vignette, scene change"]
    mask["StageOpeningMask (new): #000000 outside the views' pictures"]
  end
  grade --> scenery
  grade --> figures
  grade --> lights --> front --> mask
  rules["effects/domain: stage_opening.dart (new), cast_shadow.dart (changed: clearSky)"]
  mask -. reads .-> scenery
  figures -. restInOpening .-> rules
  lights -. mildSunOf .-> rules
```

### Binding behaviour
**The stage opening** (new, `lib/features/theater/effects/domain/stage_opening.dart`, pure Dart; beside
`StageGeometry`'s part because the labs and the stage both use it):

```dart
/// A rectangle in stage units (1600 × 900).
typedef OpeningRect = ({double left, double top, double right, double bottom});

/// The whole stage.
const OpeningRect wholeStage = (left: 0, top: 0, right: 1600, bottom: 900);

/// Where a role rests: [point] moved into [opening] when it lies on the stage (0..1) but beside
/// the picture. x into [left + m, right − m] with m = [margin] × the opening's width, y into
/// [top, bottom]. A coordinate outside 0..1 (off stage: where an entrance starts, an exit ends)
/// is kept. With [wholeStage] every point is kept.
StagePoint restInOpening(StagePoint point, OpeningRect opening, {double margin = 0.04});
```

- `StageOpeningMask` (new, `effects/presentation/stage_opening_mask.dart`, exported by `effects.dart`): a stage-sized
  component with `List<ui.Rect> openings` (stage units, set by its host each frame). It paints `#000000` over the stage
  outside the union of the openings (one path with `PathFillType.evenOdd`, or the difference of two paths; no
  `saveLayer`, no blur). Openings that cover the whole stage, or an empty list: it paints nothing.
- `TheaterGame`: the mask is the world's top component (above `_change`, so a scene change plays inside the picture).
  Each frame its openings are, for each mounted view in `_views`, `view.drawingRect ?? whole stage` shifted by the
  view's and `_scenery`'s positions. So a pan or a travel moves the opening with the picture, and a cross-fade between
  two pictures shows the union.
- `TheaterGame`: every place that turns a role's resting `StagePoint` into stage units goes through one helper that
  applies `restInOpening` with the scene's own view's `drawingRect` (today's calls of `StageGeometry.position` for
  placements, `EnterStep.to` and `MoveStep.to`: around lines 590, 652, 703, 721, 928 and 957). Points of effects,
  lights and focus are not moved. `SceneStartView`'s drag ends at the same rule (a figure can't be dropped beside the
  picture).
- `BackdropComponent` is unchanged (the paper under the picture is hidden by the mask and still shows through a
  picture's transparent pixels).
- Flutter side: `_letterbox` becomes `Color(0xFF000000)`; the labs' three `Color(0xFF2A0E14)` too. Each lab that
  contains a picture on paper in its own game (`lighting_lab.dart`, `looks_lab.dart`, `effects_lab.dart` where it
  shows a sheet) mounts the same `StageOpeningMask` over its stage.

**The time's light until the rig exists (Decision 2):**
- No `DirectedLight` for the time. `StageLights.timeLight` (the component) goes; `RoleId? get timeLightOn` stays as
  what tests and the probe read.
- The time's light lights a role only when the scene names one: `scene.lightOn` on stage and `timeLook.light.shines`
  → one grade `LightPool` on that role's box (centre, radius 0.8 × its height, strength
  `light.pool × min(1, weatherGlow)`, as today's), following the role. No pool on "the farthest figure". A moonlit
  night's pool needs no moon on stage.
- The time's colours come from the grade as today (`grade`, `sky`, `nightColour` in `times.json`): unchanged.
- `castLights()`: the low sun of a sunrise or sunset stays a `lowSun` light from `lowSunAt()` (a drawn sun first, else
  the time's side and height), so real shadows fall away from the sun's side as today. The moonlight casts only from
  a drawn moon (`_timeLightFrom(moon: true)` loses its corner branch).
- `TimeLight.spreadDeg` goes (unused); `side`, `colour`, `strength`, `height`, `pool` stay.

**The mild shadows without the corner sun (Decision 1):**
- `SunSignals.cornerSun` becomes `clearSky`: by day (`!look.night`) with a weather that doesn't hide the sun
  (`look.weatherSunGlow >= ShadowTuning.minClearSkyGlow`, the renamed `minCornerSunGlow`, still 0.75). `mildSunOf`:
  `visible = drawnSun || clearSky || sunEffect`; strengths unchanged.
- The sun's place for the nudge: a drawn sun's centre as today; for `clearSky` alone none (x and y NaN: the shadow
  lies straight under the feet, as sunny weather's does today).
- Same results as today wherever no sun is drawn (today's corner sun showed exactly then). One difference: a clear day
  whose drawn sun is hidden now gets mild shadows too.

**No hatch:** `uHatch` leaves `stage_grade.frag` with its block, and `StageGrade.hatch` with its `set(hatch)` (keep the
remaining uniforms' order in step between the shader and `StageGrade`). `DirectedLight`, `LightGlow` and `MagicGlow`
draw their `paper` form in both styles; their crayon images and `Crayon` imports go; a `style` parameter that nothing
reads any more is removed with its arguments. `StageLight` always draws its flat tint: `shaders/paper_light.frag`, its
`pubspec.yaml` line, `loadLightShader`, `StageEffects.program` and `devicePixelRatio` (if nothing else reads them) and
their callers in `theater_game.dart` and `tool/story_player/` go. A writer's beam (`DirectedLight` from
`stage_effect_player.dart` and `lighting_steps.dart`) keeps its cone, landing pool and source dot, smooth.

**No added sky:** `cornerSky`, `CornerSky`, `SkyCutouts`, `_refreshCorner`, `_corner`, `_cornerKey`, `_drawnKinds` (if
unused), the corner moon's pool, `TimeLook.cornerSun/cornerMoon` and the `corner` entries of `times.json` go, with
their exports in `effects.dart`. `StageEffects.play` adds no sky cut-outs for `night` and `day`. Variant values that
only the corner bodies read (`bodies.starCount`, `starSize`, `twinkle`, `moonScale`, `moonFull` where a drawn moon
doesn't use them) stay in the data and the value types, unused (Decision 5).

**The probe** (`stage/presentation/theater_probe.dart`, public through `theater.dart`): the lighting record loses
`cornerSun` and `cornerMoon`; `timeLight` stays and means "the time's pool lights a role".

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | What gives mild shadows when the corner sun is gone | A clear sky by day (`clearSky`: not night, weather sun glow ≥ 0.75), beside a drawn sun shown, a `light:sun` effect and `sunny` weather | The corner sun stood for "the sun is out"; the rule keeps every scene's shadow level, so nothing the owner saw on 2026-12-24 changes. Rejected: mild shadows only with a drawn sun or `sunny` weather (most day scenes would lose their shadows without the owner having asked for it; the owner's check of "whether the corner sun keeps counting" is still open) | owner's rule 2026-12-24; plan shadows, Outcome 1; code |
| 2 | The time's light without the cone | The grade's colours, the low sun's cast shadows, and a grade pool on `lightOn` only | Smallest change that removes the beam; the pool is the existing mechanism. Rejected: a side gradient or edge glow now (that is the rig, "Lights & stage"); keeping the pool on the farthest figure (a lit spot with no visible reason) | report 4.5 item 4; code |
| 3 | How far "no hatch on light and darkness" goes | Every light: the grade's darkness, the beam, glows, magic halos, the fallback light | The owner answered "absolutely" to the question as asked, and the report's finding 8 names the glows' crayon dashes. Rejected: only the cone and `uHatch` (lamp and window glows would keep their dashes beside a smooth night) | owner Q1 |
| 4 | A role told to stand beside the picture | It rests at the picture's edge (`restInOpening`), at play time; the script isn't changed | In the committed stories 18 of 570 resting points (15 of 117 scenes, 12 of 39 stories) lie beside the picture, and every scene's picture is narrower than the stage; behind a black mask those figures would be invisible while they speak. Rejected: leaving them hidden; rewriting the stories (stories on devices would still break); mapping all points into the picture (figures placed at their drawn spot would move; that belongs to the zoom) | counted for this plan over `assets/samples/stories` and `test/fixtures/test_stories` |
| 5 | Looks format | No schema or version change: `corner`, `spreadDeg` and the bodies' values stay valid in `looks.v1.schema.json` and known to the reader, unused | ADR-0026: readers accept and keep well-formed values; an uploaded or older definition with `corner` must still load. `corner` stays in `look_definition.dart`'s known keys so it isn't reported as unknown | ADR-0026, ADR-0028 |
| 6 | A mask, not clips | One black mask on top of the world | One component covers grade, effects, shadows, figures and scene changes, costs two rectangles a frame and needs no `saveLayer`. Rejected: a clip in each layer (many places, and a clip around the grade's image filter costs a layer) | code |
| 7 | Where the opening's code lives | `theater/effects` (domain rule and component), beside `StageGeometry` | The bottom part already holds the stage's geometry; the stage and the labs use it. No new part | `architecture-rules.json` |

## Tasks
Each task ends with a commit on the branch and a line in "Execution notes (nonbinding)". Adjacent tests, the
developer player's files and generated l10n are in scope for every task.

### T1 — Baseline numbers
- Behaviour: none. Before any change, run "Measure all" on `origin/main`'s state on the iPad simulator (debug build,
  launched as plan tablet-effects did: build, `simctl install`, `simctl launch` with
  `--dart-define=KRITZEL_LAB=bench-all --dart-define=BENCH_DEVICE="<simulator name>"`, the summary from the log's
  `EFFECTS_BENCH` block). Keep the summary in `build/eval/lights-quick-wins/before.md` (git-ignored).
- Paths: none committed.
- Check: the summary lists all labs' cases.
- Stop if: no simulator can run it → use the Android tablet emulator's debug run and say so; if neither runs, record
  the measurement as pending and go on.

### T2 — The stage opening: black frame and mask
- Behaviour: "Binding behaviour", the stage opening, without the rest rule: `stage_opening.dart` (typedef, constant),
  `StageOpeningMask`, its mounting and per-frame openings in `TheaterGame`, `_letterbox` black.
- Paths: `lib/features/theater/effects/domain/stage_opening.dart`, `effects/presentation/stage_opening_mask.dart`,
  `effects/effects.dart`, `stage/presentation/theater_game.dart`, `theater_screen.dart`;
  `test/features/theater/effects/stage_opening_test.dart` (new), `test/features/theater/stage/scenery_test.dart`,
  `theater_screen_test.dart`, `scene_start_view_test.dart`, `test/features/theater/performance/stage_preview_test.dart`.
- Tests: the mask's openings for a tall picture, a wide picture, a canvas backdrop (none painted), during a pan (two
  shifted rectangles) and after a travel; the scaffold's colour; at phone and tablet sizes, portrait and landscape,
  where the files already loop over sizes.
- Check: `flutter test test/features/theater` passes.

### T3 — Figures rest inside the opening
- Behaviour: `restInOpening` and its use in `TheaterGame` and `SceneStartView`'s drag (Decision 4).
- Paths: `effects/domain/stage_opening.dart`, `stage/presentation/theater_game.dart`, `scene_start_view.dart`;
  `stage_opening_test.dart`, `test/features/theater/stage/theater_game_test.dart`, `entrances_test.dart`,
  `scene_start_view_test.dart`.
- Tests: a point beside a tall picture moves to the edge less the margin; a point inside, an off-stage point and any
  point with the whole stage stay; a placement, an entrance's target and a move's target beside the picture end at
  the edge; an exit still leaves the stage.
- Check: `flutter test test/features/theater` passes; tests that expected a figure at a script point beside a picture
  are updated to the rule, each named in the execution notes.
- Stop if: a test shows the rule moving a figure in a scene without a picture.

### T4 — No added sun, moon or stars; the mild shadows' signal
- Behaviour: "No added sky", "The mild shadows without the corner sun", the probe.
- Paths: `effects/domain/light_rules.dart`, `cast_shadow.dart`, `scene_time.dart`, `effect_variants.dart` (comments),
  `effects/presentation/light_glow.dart`, `stage_light.dart`, `stage_effects.dart`, `effects/effects.dart`,
  `looks/domain/look_values.dart`, `look_definition.dart` (keeps `corner` known), `stage/presentation/stage_lights.dart`,
  `theater_probe.dart`, `assets/theater/looks/times.json` (no `corner`; the `darkRoom` hint), `tool/story_player/
  looks_lab.dart`, `lighting_lab.dart`, `effects_lab.dart`; tests: `test/features/theater/effects/lighting_test.dart`,
  `looks_test.dart`, `cast_shadow_test.dart`, `effects_test.dart`, `test/features/theater/stage/stage_lights_test.dart`,
  `stage_lights_screen_test.dart`, `stage_shadows_test.dart`, `stage_shadows_screen_test.dart`,
  `test/features/theater/looks/look_definitions_test.dart`, `test/eval/shadow_casting_inventory.dart` and its test
  (`ShadowSignal.cornerSun` → `clearSky`; the counts must not change: say so in the notes if one does),
  `integration_test/shadows_test.dart`, `effects_round_2_test.dart`, `sample_stories_test.dart` (the probe's fields and
  the report lines).
- Tests: no component of the removed kinds on stage by day or night, with and without a drawn sun or moon; a drawn
  sun, moon and star still hide, show and glow by the time; a clear day gives mild shadows, a cloudy, foggy, rainy,
  snowy or stormy day none, `sunny` weather mild, a night none; a definition file that still carries `corner` loads
  without a report.
- Check: `flutter test test/features/theater test/eval/shadow_casting_inventory_test.dart` passes.

### T5 — No cone and no hatch
- Behaviour: "The time's light until the rig exists", "No hatch".
- Paths: `shaders/stage_grade.frag`, `shaders/paper_light.frag` (deleted), `pubspec.yaml`,
  `effects/presentation/stage_grade.dart`, `directed_light.dart`, `light_glow.dart`, `magic_glow.dart`,
  `stage_light.dart`, `stage_effects.dart`, `effects/domain/effect_look.dart` (the `EffectStyle` comment),
  `scene_time.dart`, `looks/domain/look_values.dart`, `stage/presentation/stage_lights.dart`, `scene_look_layer.dart`,
  `theater_game.dart`, `figure_light_glow.dart`, `stage_effect_player.dart`, `lighting_steps.dart` (arguments only),
  `tool/story_player/*.dart`, `assets/theater/looks/times.json` (no `spreadDeg`); tests as in T4 plus
  `scene_looks_test.dart`, `stage_lighting_test.dart`, `effect_player_test.dart`.
- Tests: a sunrise, a sunset and a moonlit night mount no `DirectedLight`; with `lightOn` the grade has the pool on
  that role and it follows the role; without `lightOn` no pool from the time; `castLights()` still has the low sun at
  a sunrise and a sunset, and a moon only when one is drawn; a writer's beam still mounts a `DirectedLight`; the grade
  sets the same uniforms as the shader declares (the existing uniform test, or a count).
- Check: `flutter test` passes; `flutter analyze` clean (no unused members or imports left).
- Stop if: the grade shader fails to load on a device (the labs' status line shows `flat`): fix the uniform order
  before going on.

### T6 — The integration tests and the device sizes
- Behaviour: none new. `integration_test/shadows_test.dart`, `effects_round_2_test.dart`, `sample_show_test.dart`,
  `sample_stories_test.dart`, `stage_preview_test.dart`, `wide_stage_sets_test.dart` and `speaker_cues_test.dart`
  pass with the changes (comments and expectations about the corner sun, the time's light and figure positions
  updated). `sample_show_test.dart` gains two expectations: the mask's opening equals the scene's picture in a scene
  with a tall picture, and no speaking figure's foot lies beside it.
- Check, locally, on the Android phone and tablet emulators and, because a shader changes, on the iPhone simulator
  that `python3 .github/scripts/pick_simulator.py phone` picks and an iPad simulator:
  `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/<file> -d <device>` for the seven
  files. Portrait and landscape are covered by the tests' own legs ("turned upright"); look at their screenshots at
  each size: black beside the picture, no cream, no cone, no stripes, no sun, moon or stars that weren't drawn,
  figures inside the picture.
- Stop if: a test fails on every device at the same line (a real bug, fix it); an infrastructure failure is retried
  once.

### T7 — Not slower
- Behaviour: none. "Measure all" as in T1 on the same simulator with the branch's build; summary in
  `build/eval/lights-quick-wins/after.md`. Compare the cases present in both runs.
- Acceptance: per lab, the median of the raster p90 is at most the baseline's + 0.5 ms; no case that was at or under
  16.7 ms is over it; build p90 likewise. Cases that only measured removed things (a lab's corner sky or time cone) are
  dropped from the lab or changed to what the stage now does, and named.
- Paths: `docs/evaluations/effects.md`: a short section "Lights quick wins (2026-12-…)" after "A real low-end Android
  tablet (2026-12-25)" with the two runs' per-lab medians and ranges, the device and build mode, and the sentence that
  the physical tablet and iPad were not measured (the tablet's numbers above remain the reference; the change removes
  a blurred layer, a component and a shader branch and adds two rectangles).
- Stop if: a lab is slower beyond the rule → find the cause (the mask must not use a layer) before the PR.

### T8 — Docs
- `docs/modules/theater.md`: the effects part's file list, "The time's light", the pools, the drawn lights and sky,
  the stage opening and the rest rule, the probe; `docs/effects-catalog.md`: the rows "Corner sky" (removed, with the
  date), "The time's light", "Pools", `darkRoom`, and a row for the stage opening; `docs/glossary.md` if it names the
  corner sky; `docs/architecture/adr/0007-theater-stage.md`: a dated note (the letterbox is black; the picture's
  rectangle is the stage opening; figures rest inside it); `docs/architecture/adr/0028-looks-are-data.md`: a dated note
  (`corner` and `spreadDeg` are accepted and unused; the stage adds no sky bodies); `docs/architecture/architecture.md`
  where it lists the corner bodies as renderers; `docs/plans/m4-single-shadows.md` is a record and stays; `TASKS.md`
  (this plan's line ticked; follow-ups found); `docs/log.md`; `FIRST_DRAFT.md`, "Lights round": "quick wins BUILT".
- Then `document-with-okf` as an impact check on the branch's diff.
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` (no new warning),
  `python3 scripts/check_boundaries.py` (0 violations; the level-2 diagram of `theater` is unchanged).

## Verification
| Acceptance | Check |
| --- | --- |
| No cone, no hatch (Outcome 1) | T5's tests; T6's screenshots of a sunset and a night in `crayon` style |
| No added sky (2) | T4's tests; `effects_round_2_test` and `shadows_test` on devices |
| Black frame, clipped stage (3) | T2's tests; T6's screenshots at phone and tablet, portrait and landscape |
| Figures visible (4) | T3's tests; `sample_show_test`'s new expectations |
| Shadows as today (5) | T4's tests; the shadow inventory's counts unchanged |
| Not slower (6) | T7 |

Project gates before the PR, all from the repository root: `flutter pub get`,
`dart format --output=none --set-exit-if-changed lib test integration_test test_driver`, `flutter analyze`,
`flutter test`, `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`, `scripts/check_licenses.sh`,
the OKF validator. CI on the PR: `checks` and `platform` (Android phone and tablet). Pending manual acceptance, listed
in the PR: the owner's look at a sunset, a night, a tall picture and a clear day on a phone and a tablet; the physical
tablet's "Measure all" (not part of this plan).

## Authority
Edits to the paths named in the tasks, adjacent tests, `tool/story_player/`, the docs named in T8; the listed local
commands, simulator and emulator runs and their ordinary build outputs. No AI call (0 USD), no new dependency, no
account, secret or repository setting, no change to another module. Keep 10 GB of disk free (delete
`.dart_tool/hooks_runner` only if a native build fails as CLAUDE.md describes).
Delivery as a single plan (CLAUDE.md "Batch pipeline"): branch `feat/lights-quick-wins` from `origin/main`,
Conventional Commits, `/code-review` medium with confirmed findings fixed, PR from `pr-summary` with head-commit links,
CI green, merge with a merge commit, delete the branch, pull `main`.
Stop and wait for the owner only for what CLAUDE.md lists. Blocking questions: none.

## Notes for the owner (none blocks; each has the default this plan builds)
1. **Mild shadows on a clear day without a drawn sun stay** (Decision 1). The corner sun that explained them is gone;
   after the device check say if a clear day should cast none unless a sun is drawn or the weather is `sunny`.
2. **A figure sent beside the picture stands at its edge** (Decision 4), so with a tall picture the cast stands closer
   together until the zoom or the figure balancing exists.
3. **Lamp, window and magic glows lose their crayon strokes too** (Decision 3), not only the beam and the night.

## Review
Revision 1 — self-review (2026-12-25) against the stranger test and `architecture-rules.json` (`parts.theater`): no new
part, dependency or data owner, the public surface changes only in the test probe's lighting record, so an
`isaqb-software-architect` run had nothing to decide. Approved by the owner 2026-12-25 ("Quick wins now -> ok"), scope
= the lights round's items 1–3.

## Execution notes (nonbinding)
- Start (2026-12-26): worktree `../kritzel-theater-next`, branch `feat/lights-quick-wins` from `origin/main` `1e7a2e2a`
  (baseline `3c1156a5` plus this plan's docs PR and the lab app id fix; nothing the plan relies on changed). Clean tree
  before the first edit. The plan's three owner questions have no answer yet: each default is built (Decisions 1, 3
  and 4: mild shadows on a clear day without a drawn sun, a figure beside the picture rests at its edge, lamp, window
  and magic glows lose their crayon strokes too), "default built, owner question open". Extra from the coordinator: the
  nightly iOS failure of issue #68 (iPad: `shadows_test`, `effects_round_2_test`).
- T1 done: "Measure all" on `origin/main`'s state, iPad Pro 13-inch (M5) simulator (iOS 27.2, debug, the lab built
  with `--flavor lab` and the bench defines, `simctl install` + `simctl launch`, the summary from `log stream`): all
  six labs' 85 cases (effects 20, lighting 18, looks 18, lights 6, effects2 6, shadows 6), none over 16.7 ms; kept in
  `build/eval/lights-quick-wins/before.md`.
- Issue #68 cause (before T2): not a slow device and not a stage bug. The iPad simulator keeps portrait ("The current
  windowing mode does not allow for programmatic changes to interface orientation", seen in the lab's log too), so the
  landscape leg's 10-second wait for a turn ran out while the show played on; the first scene (`clear day`, `dark
  room`) was over when the first `pauseWhen` was set, and its moment never came again: "not within 0:01:30". The
  iPhone turns at once, Android too. Fix: both tests pause the stage through the probe until the orientation is
  settled, then resume (`0f4af275`). The later files' "time budget" skips in the nightly shard were the two failures'
  4 × ~110 s.
- T2 + T3 done (one commit, `23b73267`): `stage_opening.dart` (`OpeningRect`, `wholeStage`, `restInOpening`: the margin
  only on a side where the picture ends inside the stage, so `wholeStage` keeps every point), `StageOpeningMask` (even-odd
  path, `Path.combine` only when openings overlap, cached until they change), mounted at priority 200 in `TheaterGame`
  with the views' openings each frame; `_letterbox` and the labs black, the lighting lab (also the looks lab's game)
  and the effects lab mask their picture. Every resting point (placements, travel arrivals, pan targets, enter and move
  targets) goes through `_restAt` with the scene's own picture (from its decoded sprite, `containRect`); the scene start
  view's drag ends there (`TheaterGame.restAt`). Tests in `test/features/theater/effects/stage_opening_test.dart`;
  no existing test expected a figure beside a picture (none updated).
- T4 done (`16977b3c`): corner sky, `SkyCutouts`, `TimeLook.cornerSun/cornerMoon`, the `corner` entries of
  `times.json` and the probe's two fields gone; `SunSignals.clearSky`, `ShadowTuning.minClearSkyGlow`; the inventory's
  signal renamed `clearSky` ("mild by a clear sky alone"), counts unchanged (its test passes with the same numbers).
  The lighting and looks labs lose their corner cases: lighting "corner-day/night" tour shots and the switch, looks
  "variant-…-corner" shots; two lighting bench cases renamed ("glows day (drawn sun)", "night flat (curve 0) + glows").
- T5 done (`4f101450`): no time's `DirectedLight`; `StageLights.timeLightOn` (the `lightOn` role on stage while the
  time shines) gets the grade pool, following it; `timeLight` (the component) and the farthest-figure target gone;
  `castLights()` unchanged in effect (low sun; moon only drawn). `uHatch`/`uUnit` and the noise helpers left
  `stage_grade.frag`; `StageGrade.writeUniforms` (testable) with `uniformFloats = 60`, checked against the parsed
  shader. `paper_light.frag`, `loadLightShader`, `StageEffects.program/devicePixelRatio`, `StageLight`'s shader branch,
  the crayon forms and `style` parameters of `DirectedLight`, `LightGlow`, `MagicGlow` and `StageLights.style` gone
  (`StageLighting.style` reaches only the steps now); `TimeLight.spreadDeg` gone, `times.json` without it.
  `TheaterGame.useStyle` keeps its `Future` signature (no caller change). Bench cases renamed: lighting "night crayon
  (grade, glows)", looks "night strong (grade, glows)" and "sunset (sky grade, low sun)"; the looks lab's time light
  is the pool on its `lightOn` figure too.
- T6 (part): the plan's two `sample_show_test` expectations went into `shadows_test` (`85517166`): the sample show
  has only 16:9 demo drawings. Full `flutter test`: 4615 passed, 29 skipped.
- **Gap found on the iPad run (not fixed here, reported to the coordinator):** a stage set screen reaches the theater
  as a 16:9 flat image (`drawings`' `FlatImages.render`: the plate contained and centred on paper `#FFF8E7`, through
  `stories`' screen resolver), so for every stage-set story (all samples, all made stories) the opening is the whole
  stage: the paper beside a tall plate stays and figures may still stand on it. The plan's count of 18 resting points
  beside the picture assumed the theater sees the plate. The mask and the rest rule work for picture backdrops that
  reach it unflattened. Options: (a) the resolved screen carries the plate's rectangle to the theater (an interface
  change across `stories`/`drawings`/`theater`); (b) flats paint black beside the plate (a `drawings` change; stored
  flats keep paper until re-stamped; figures beside it stay visible on black); (c) leave it with the zoom of Q5.
  `shadows_test` therefore only reports the opening and checks the feet against it.
- `/code-review` (medium) on the branch: one finding, confirmed and fixed (`0cf9603b`): a travel scene's travellers
  rested against the scene's backdrop, not its tile; now the opening backdrop for travellers, the scene's backdrop for
  arrivals, the picture on screen for entrances and moves (test added).
- `sample_stories_test` on the iPad: the grade orientation check "could not measure" (it used the corner moon's pool);
  glow steps now light the kitchen's drawn lights for it (`41c8ab06`).
  That did not help: the kitchen's screen has no drawn lights on stage. Next try: the lit role was shrunk and lifted.
  Then two shots that differ only in one pool the test places, high and then at its mirror image. Both failed, and the
  screenshots showed why: each shot showed the frame before. The paused engine's stepped frame was not yet on screen.
  The second shot does show the first shot's high pool at the top, so the grade is upright. Decision: the check is now
  `expectGradeUprightBetween` (`support/stage_orientation.dart`). It holds the engine still, places a pool high and then
  low through a `GradePoolsFixture`, waits about a second for each frame to show, and compares the same rings across
  both shots, so the picture's content cancels out. It no longer depends on a pool the scene happens to have. An interim
  commit (`5adf2383`) reported the case as pending; it has been replaced.
- T6 (iOS, local, iOS 27.2 simulators iPad Pro 13-inch (M5) and iPhone 18 Pro, the suite built once): all seven files
  pass on both: `shadows_test`, `effects_round_2_test`, `sample_show_test`, `sample_stories_test` (orientation
  pending, see above), `stage_preview_test`, `wide_stage_sets_test`, `speaker_cues_test`. Screenshots: black
  letterbox, no cone, no stripes, no added sky; the paper beside the plate is still visible (the flats gap above).
  `sample_show_test`'s two planned expectations moved to `shadows_test` (opening reported, feet inside it), because
  every sample scene is a 16:9 flat.
- T7: "Measure all" after, twice, and `main` once more for the noise; every lab's raster p90 median stays within the
  baseline + 0.5 ms against the second baseline, and no p90 is over 16.7 ms
  (`build/eval/lights-quick-wins/after.md`, `after2.md`, `before2.md`). Section "Lights quick wins (2026-12-26)" added
  to `docs/evaluations/effects.md`.
- T6 (Android, local, own AVDs Pixel Tablet and Pixel 7, read-only cold boot, animations off, `--flavor play`, the
  suite built once): all seven files pass on the tablet and on the phone; `sample_stories_test` measures upright on
  the tablet (editor +56/+62, show +20/+56). iOS with the final binary: all seven pass on the iPad and the iPhone
  (iPad editor +55/+62, show +38/+58).
- Second `/code-review` (medium) on the branch: three findings. Fixed: entrances, peeks and exits beside a narrow
  picture started at the stage's edge, so a peek stayed behind the black frame; they now start and end just beyond the
  opening's edge (test added, and it fails without the fix). Not fixed, both follow the plan's own rules (Decision 4's
  foot point with a 4 % margin; Decision 1's mild sun with no place): the rest rule ignores the figure's size, and
  mild shadows without a drawn sun lie straight down while the low sun casts sideways at sunrise and sunset. Both are
  in `TASKS.md` for "Lights & stage", and neither shows in today's stage-set stories (whole-stage openings).
- Merged `origin/main` (c2c131cb) into the branch: conflicts only in `TASKS.md` and `docs/log.md`, both sides kept (b861d51b). Full `flutter test` before the merge: 4617 passed, 29 skipped; analyze, format, boundaries, SPDX, licences, OKF clean.
- Intent: push `feat/lights-quick-wins` to `origin` and open the PR (not merged by this session).
- Pushed `feat/lights-quick-wins` at 3bfa2f19; PR https://github.com/AlSherif/kritzel-theater/pull/219 (not merged). Runs: CI 51882461703, Platform 51882461605, CLA 51882461747. This note is committed locally only (no notes-only push).
- Owner's answers to the three questions (2026-12-26, "2. sure", given while the plan was being built): mild shadows on a clear day without a drawn sun, a figure beside the picture rests at its edge, and lamp, window and magic glows lose their crayon strokes. All three are the defaults built here, so they are decided, not open. The flats gap: the owner chose (a), a picture rectangle that reaches the theater, added as tasks P1–P5 at the start of "Lights & stage" plan 1.
- Done: merged as PR #219 (b25b0636) after CI passed (CI 51882461703, Platform 51882461605). Owner's device checks and a "Measure all" on the low-end tablet are pending. Not to be resumed.
