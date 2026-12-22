---
type: Plan
title: "M4 · Lighting & looks · 5/6 · Lights, glows, focus and the effect toolkit on the stage"
description: "The stage lights a story: every marked light source glows by its kind, the time of day, the weather and the mood look (the box glow for light sources on the plate, the mask glow for filled cut-outs; tiny centre-only glows for 'unbearably boring'), the rainbow and magic things glow in their colour or changing colours, optional lights only when the writer says so, and the writer can switch all light sources off; sun, moon and stars cut as figures are kept out of a stage set screen's flat image and played as scenery layers the stage hides by day or night (unless the scene keeps them as drawn); the small corner moon and sun only when none is drawn; the v5 steps glow, focus, directed light (directed moonlight on a target at a moonlit night), particles (magic, impact, smoke and custom toolkit particles with a figure's sprite) and the colour wash; the speaker cue darkens the whole stage. Stage set screen resolution (stories) carries the screen's light layers; the theater reads lights through its TheaterImages port."
tags: [plan, theater, stories, stage-sets, lighting, glow, toolkit, particles, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T22:00:00Z }
contract_version: 3
plan_id: lights-and-toolkit
milestone: M4
batch: "Lighting & looks"
revision: 2
mode: detailed
baseline: 0cfd10e
---
# M4 · Lighting & looks · 5/6 · Lights, glows, focus and the effect toolkit on the stage

Ticket: none. TASKS.md, M4, batch "Lighting & looks", line 5 (the light part of the lighting spike's "the theater's
looks without a format field" line, the v5 lighting steps, and the effects follow-up E1, the corner rule). Input: the
[lighting spike](../evaluations/lighting.md) (glows, focus, the speaker darkening, directed light, particles), the
[looks spike](m4-lighting-looks-1-looks-spike.md) (magic glows, the rainbow's glow, boring glows, the toolkit), plan 2
(light and glow words, `FigureCatalog.lights`), plans 3 and 4, and the owner, 2026-12-20 (FIRST_DRAFT.md, "Lighting &
looks"): "if a moon and stars are found and tagged they should be removed during daytime, the same for a tagged sun
during nighttime"; "About the optional light sources … they only glow if the writer says so"; "The focus and directed
light was very nice"; "maybe even use a figure of the background or other figure as sprite for an effect?"; "moonlit
night: strong moon glow softer stars, directed moonlight at the focus maybe (writer decides)". Batch plan 5 of 6. Mode
**detailed**: a change of the play-time interface between `stories` and `theater` and of the stage set flat images.

## Outcome and scope
- **Outcome:** `stories/stage_sets`: `screenRecipe` leaves the screen's light figures out of the flat image;
  `stories/library`: `ResolvedScreen` and `PlayableStory` carry each screen's light layers; `theater/stage`:
  `TheaterImages.lights(DrawingRef)` and the light words on `FigureImage`; `StageTheaterImages` answers both (screens
  from the playable story, whole drawings from `FigureCatalog.lights`); the stage draws light layers, glows, hides sky
  bodies by time, draws the corner sky, and plays `GlowStep`, `FocusStep`, `LightStep`, `ParticlesStep` (built-in and
  custom), `WashStep` and `LightingEnd`; the speaker cue darkens the whole stage.
- **Acceptance:** widget tests (phone and tablet, portrait and landscape): a stage set screen with a sun and a moon cut
  as figures shows the sun by day and the moon and stars at night (and both with `skyBodies: asDrawn`); a lamp glows
  at night, a window marked optional glows only after a `glow` step; `lightSources: off` turns every glow off; a
  rainbow glows; a magic wand glows in changing colours; a focus `spotlight` darkens around its target for one line; a
  directed moonlight lights a pool on a role; custom particles with a figure's sprite stay within `ParticleBudget`; a
  colour wash over the sky region plays and ends on `LightingEnd`; the boring mood's glows are small and centre-only;
  a stored stage set's flat image without light figures is painted once and reused. The benchmark's new worst case
  stays within the spike's frame times (± 20 %).
- **Non-goals:** no writer change (plan 6); hiding a sky body drawn into a whole-drawing backdrop (`ImageBackdrop`:
  the drawing shows as scanned; its light glows by the time rule; stories made with the writer play on stage set
  screens since plan 7 of "Story writing"); no audience limits (the batch "Easy AI access & content safety", plan 2) and
  no epilepsy limits (later); no light editing UI.
- **Since revision 1** (the One-tap plans' notes):
  - One-tap stage sets: the one-tap flow places a sky body cut as a `fixed` figure back onto its screen (One-tap plan
    2, Decision 3). Decision 1 takes it out of the flat image like any other light figure, so the one-tap stage sets
    get their sky bodies as layers too (a test with a one-tap stage set).
  - Mouths: a glowing figure that talks keeps its glow on the base sprite, and the mouth layer draws above it
    (`figure_component.dart`, 810 lines; One-tap plan 6). The glow goes into a component of its own that the figure
    component holds, so the file doesn't grow by the glow's code (D9).
  - `theater_game.dart` (1,144 lines, D9) only calls the light layers' and the steps' components.
  - CI: the emulators run with animations off, which the stage reads as reduced motion; the motion tests turn
    animations on themselves; integration tests start through `integration_test/support/start_app.dart`.

## Repository and architecture
- `stories/stage_sets/domain/stage_set_flats.dart` (`screenRecipe`, `recipeJson`: the stored flat image's key),
  `stage_set.dart` (`PlacedFigure.isLive`), `stage_set_catalog.dart` (`showImages` for Play through),
  `stories/library/domain/screen_resolution.dart` (`ResolvedScreen(flat, palette)`, `resolveScreens`),
  `library/data/stage_set_screen_resolver.dart`, `library/domain/playable_story.dart` (`PlayableStory` read by the
  theater, ADR-0023); `FigureCatalog.figureMetadata` (a figure's description tags with `light` and `glow`, plan 2),
  `FigureCatalog.lights` (plan 2).
- `theater/stage/domain/theater_images.dart` (`TheaterImages`, `FigureImage`), `theater/performance/presentation/
  stage_theater_images.dart`, `stage_set_play.dart`, `story_play.dart`; `theater/stage/presentation/theater_game.dart`,
  `figure_component.dart` (speaker cue and glow), `stage_vignette.dart` (narrator); `theater/effects` (`light_rules.dart`
  `glowFor`, `cornerSky`, `shadedGlow`; `LightGlow`, `CornerSky`, `DirectedLight`, `DirectedParticles`,
  `FocusMarker`, `ColourWash`, `CustomParticles` from plan 1); `theater/looks` (`StageLook`'s glow scaling, plan 4).

```mermaid
flowchart LR
  tags["figure light and glow words (drawings, plan 2)"] --> resolver["StageSetScreenResolver (changed): light figures out of the flat, as layers"]
  resolver --> playable["PlayableStory (changed): screen light layers"]
  platelights["FigureCatalog.lights (plan 2)"] --> sti["StageTheaterImages (changed)"]
  playable --> sti
  sti -->|"TheaterImages.lights, FigureImage.light (changed)"| game["TheaterGame (changed)"]
  steps["v5 steps: glow, focus, light, particles, wash, end"] --> game
  look["StageLook (plan 4)"] --> game
  game --> fx["effects: glows, sky layers, corner sky, directed light, particles, wash (changed)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Light figures leave the flat | `screenRecipe(screen, {Set<FigureId> lights = const {}})` paints no figure in `lights`; the resolver passes the screen's fixed figures whose description has a `light` word; the recipe's key changes for such screens, so their stored flat image is painted once again (the existing key rule) | Hiding a sun at night needs it as a layer; the stored flat image is a cache keyed by its recipe (ADR-0015, plan stage-set-flats), so nothing else changes | owner |
| 2. Light layers in the playable story | `ResolvedScreen.lights` → `List<ScreenLight>` (`FigureRef figure`, `x`, `y`, `scale`, `facing` as placed, `String kind`, `List<String> glow`); `PlayableStory` keeps them per resolved flat `DrawingRef`; additive to the play-time types, never stored; Play through (`stageSetShowImages`) carries the same | The theater reads stage sets only through `stories`' narrow play-time types (ADR-0023); additive, so existing callers keep working | isaqb |
| 3. The theater's port | `TheaterImages.lights(DrawingRef)` → `List<StageLightSource>` (sealed: `PlateLight(box, kind, glow)`, `LayerLight(FigureRef, position, scale, facing, kind, glow)`), empty when none; `FigureImage.light` (`kind`, `glow`, null for none) for cast figures; `StageTheaterImages` answers from the playable story's layers for a flat and from `FigureCatalog.lights` and `figureMetadata` for a drawing and a figure | The lighting spike's recommendation ("through `TheaterImages`, not through the script"); the stage needs no `stories` or `drawings` types | spike |
| 4. Glows by default | A light source glows by its kind (the lighting spike's `glowFor`), the time of day and its strength, the weather and the mood look's glow scaling (plan 4's `StageLook`): box glow for plate lights, mask glow for cut-out figures with filled colour (spike Decision 3, a measure taken once per figure), the boring look's tiny centre-only glows; `rainbow` glows along its bands; `magic` in its colour hint, `changing` cycles hues; a `glow:optional` light only with a `GlowStep` on it; `SceneLook.lightSources: off` silences every default glow (a `GlowStep` still lights its target) | The owner: "Any marked light sources should have a light glow by default" (2026-12-19), "creative freedom" for optional ones, the writer may switch everything off (2026-12-20) | owner |
| 5. Sky bodies by time | With `skyBodies: auto` the stage hides `LayerLight`s and cast figures of kind `sun` at `night` and `moonlitNight`, and `moon` and `star` at `day`; at `sunrise` and `sunset` both show; a `LookStep` that changes the time fades them; `asDrawn` keeps all | The owner's rule (2026-12-20); sunrise and sunset are the in-between | owner |
| 6. Corner sky | The small corner moon (night) and sun (day) only when no sun or moon is drawn in the scene (layer, plate light or cast figure), in the other corner when a drawn light sits in the first (E1); a few stars at night; their variant from the mood look | Lighting spike look 2, effects follow-up E1 | spike |
| 7. The steps | `GlowStep` (target: role, scenery figure, a light source by kind and index, or a point; lasting until `LightingEnd`, a new glow on the target or the scene's end; `off` silences a default glow); `FocusStep` (for the next line, one at a time, the four hints; `spotlight` darkens like the speaker cue); `LightStep` (one directed light at a time, lighting a pool; at a moonlit night from the moon by default when its `from` is the moon); `ParticlesStep` (built-in kinds as the spike drew them; `custom` from `ParticleSpec`, with a figure's sprite through `TheaterImages.figure`, within `ParticleBudget`); `WashStep` (the colour wash over its region until `LightingEnd` or the scene's end); reduced motion: still versions as the lighting spike settled | The v5 model of plan 3; the lifetimes follow ADR-0022's lasting rule | plan 3 |
| 8. The speaker darkens the stage | The speaker cue (stage setting) darkens scenery and figures outside its light (spotlight 0.25 + 0.4 · strength; glow 0.1 + 0.25 · strength with the halo behind; the narrator 0.1 + 0.15 · strength evenly; motion cues none), light sources outside the speaker's light darken with it (`shadedGlow`) | Lighting spike look 7, owner 2026-12-19 | owner |
| 9. Docs | `theater.md` ("Lights": sources, defaults, hiding, the steps; `TheaterImages`), `stories.md` (screen resolution with light layers, the flat recipe rule), ADR-0028 "Looks are data", consequences, architecture §12 ("light layer"); `docs/evaluations/looks.md` ("Built": the frame times); `TASKS.md` (this line and the corner-rule part of the effects follow-ups ticked) | Keep docs in step | rule |

## Tasks
### T1 — Light figures, screens and the playable story
- Decisions 1 and 2: `stories/stage_sets/domain/stage_set_flats.dart`, `stage_set_catalog.dart`, `stories/library/
  {domain/screen_resolution.dart,domain/playable_story.dart,data/stage_set_screen_resolver.dart}`, exports, unit tests
  (recipe without light figures and its key, resolution with layers, a figure whose light word was removed painted
  again into the flat).
- Check: `flutter test test/features/stories`.

### T2 — The theater's port and adapter
- Decision 3: `theater/stage/domain/theater_images.dart`, `theater/performance/presentation/stage_theater_images.dart`,
  every `TheaterImages` fake in tests; unit tests of the adapter.
- Check: `flutter test test/features/theater/performance test/features/theater/stage`.

### T3 — Lights on the stage
- Decisions 4–6 and 8: `theater/effects/**` (prototypes made production), `theater/stage/presentation/**` (layers
  between backdrop and roles, glows, hiding, corner sky, the speaker's darkening of the whole stage); widget tests of
  the acceptance scenes at the four sizes.
- Check: `flutter test test/features/theater`.

### T4 — The lighting steps and the toolkit
- Decision 7: a stage component for the lighting steps in `theater/stage/presentation/` (`lighting_steps.dart`),
  called from `theater_game.dart` where plan 3 left its no-op; `theater/effects/**` (`DirectedLight`,
  `DirectedParticles`, `FocusMarker`, `ColourWash`, `CustomParticles`); the developer player and the lab play v5
  lighting steps; widget tests (each step, its end, reduced motion, the budget).
- Check: as T3; the benchmark (lab) on the Android emulator and the iPhone simulator.

### T5 — Docs and delivery
- Decision 9; `docs/log.md`. Batch pipeline: `/code-review` medium, PR, CI green, merge, next branch
  `feat/writer-looks`.
- Check: OKF validator; boundaries 0; SPDX.

## Verification
All gates of CLAUDE.md "Build & test"; the widget tests above; Android integration suite in CI (Play, Play through,
Try on stage, the stage set editor's flat images, a one-tap story with a sun; through `start_app.dart`). Owner acceptance (optional, on a device): a stage set from a
drawing with a sun, a moon and a lamp played by day and at night.

## Authority
Repository edits as listed (`stories/stage_sets/**`, `stories/library/**`, `theater/**`, `tool/story_player*`, tests,
docs). No new dependency, no AI budget. VCS writes as the batch pipeline describes. Blocking questions: none.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): light layers cross
from `stories` to the theater only through the additive play-time types and the theater's own `TheaterImages` port;
the flat image stays a keyed cache; no data changes owner.

Revision 2 (2026-12-21, before the batch runs) — self-review against what was delivered since:
- format v5 (One-tap plan 1 took v4) and ADR-0028;
- the one-tap stage sets' sky bodies as layers;
- the glow under the mouth layer, in a component of its own;
- the steps outside `theater_game.dart` (D9);
- the audience limits named as the easy AI access batch's work;
- CI's animation facts and `start_app.dart`.

These changes only apply decisions the owner has already approved: the batch's approval of 2026-12-20, the review fixes
(2026-12-21) and the audience decision (2026-12-21). The rest adapts the plan to delivered code, so the revision is
covered by those approvals. It changes no product behaviour beyond them.

Approved by the owner 2026-12-20 ("The rest you got right, go ahead, make the plans and implement as planned.");
revision 2 covered by that approval and the owner's decisions named above.

## Execution notes (nonbinding)
- Start 2026-12-22 on `feat/lights-and-toolkit` from `origin/main` 7fad76b (plans 1–4 merged; plan baseline 0cfd10e) plus plan 4's closing notes. Worktree clean before the first edit.
- T1 done: `stage_sets/domain/screen_lights.dart` (`ScreenLight` sealed: `PlacedScreenLight` (a fixed silent light figure as placed) and `PlateScreenLight` (a light painted on the screen's plate, its box in 0..1 of the screen); the port `LightLookup`; `lightFigures`, `screenLights`), `screenRecipe(screen, {lights})`, `StageSetFlats(…, {LightLookup? lights})` with `lightsOf(screen)` (flat and preview flat leave the light figures out, so every path — the stage set save, Play through, the resolver — paints the same key), `data/library_light_lookup.dart` (`LibraryLightLookup` on `FigureCatalog`: the light and glow words from the description's tags; a plate's `FigureCatalog.lights` mapped into the screen as the flat image lays the plate: contained and centred), `StageSetLibrary.flatOwner`, `StageSetCatalog.flatLights(DrawingRef)`, `StageSetShowImages.lights`; tests `screen_lights_test.dart` (recipe and key, a removed light word painted in again, the catalog's lookup with a one-tap stage set's sun and moon, Play through stored and unsaved, the preview flat) and `library_light_lookup_test.dart`. Check: `flutter test test/features/stories` 1114 passed. Decisions:
  - The theater reads a stored flat image's lights through `StageSetCatalog.flatLights` (by the flat's id: its owner screen as it is now), not through `ResolvedScreen`/`PlayableStory` (Decision 2's carrier) (reason: the editor's scene start view shows stored flat images through `theaterImagesProvider` and lives in the module `editor`, outside this plan's paths; one lookup serves Play, Play through, the editor's views and Try on stage, and stays a narrow read port of `stories` as ADR-0023 asks; Play through's unsaved previews carry theirs in `StageSetShowImages.lights`).
  - A plate screen's own light sources (a lamp painted on the plate) are carried as `PlateScreenLight`s too (reason: Decision 4 "every marked light source glows"; the plate stays in the flat, so only its box is needed).
  - The light words are looked up per show from the figures' descriptions (`LightLookup`), not stored with the stage set (reason: never stored, Decision 2; the family's edits of the light words count at once, and a removed word paints the figure back into the flat).
- T2 done: `TheaterImages.lights(DrawingRef)` → `List<StageLightSource>` (sealed `PlateLight(SpriteBox box, LightWords)`, `LayerLight(FigureRef, LightWords, x, y, scale, facing)`), `LightWords` (kind, glow words, `optional`, `colour`), `FigureImage.light`; `StageTheaterImages` answers a preview's lights from the play-through (`lights:`), a stored flat image's from `StageSetCatalog.flatLights`, a whole drawing's from `FigureCatalog.lights`, a figure's light words from its description's tags (`lightWordsOf`); `playStageSet`/`openShow` pass the play-through's lights; every `TheaterImages` (demo, preview, the developer player's bundle, the test fakes) answers `lights`. Test `stage_theater_images_test.dart`. Check: `flutter test test/features/theater/performance test/features/theater/stage test/features/theater/looks` 349 passed. Decision: the demo meadow's drawn sun is a plate light of `DemoImages` (reason: the first-run sample show stands on it; with it the stage adds no second sun in the corner).
- T3 done: `effects/domain/light_sources.dart` (pure: `lightKindOf`, `lightWordKind`, `skyBodyShown`, `skyTimeOf`, `stageGlow`, `keepsPool`, `glowVariantOf`, `lightStrengthOf`, `rainbowGlow`); the prototypes made production and exported (`LightGlow` with an unowned, mirrored mask and a movable box, `CornerSky` with the bigger sun, `MagicGlow`, `DirectedLight` with a movable target); `BackdropComponent` draws an image backdrop's light layers (`lightItems`); `stage/presentation/stage_lights.dart` (`StageLights`: glows by default, sky bodies by time, the corner sky, the time's light, the pools, the speaker's light); `stage/presentation/figure_light_glow.dart` (`FigureLightGlow`, held by `FigureComponent` behind the art, under the speaker's glow and the mouth layer; `FigureComponent.visibility` for a cast sun at night); the weathers' `sunGlow` (K15: definitions, schema, `WeatherValues`, `StageLook.weatherSunGlow`); `TheaterProbe.lighting`. Tests `stage_lights_test.dart` (game: a sun by day, moon and stars at night, both as drawn, a night step fading, a lamp at night, an optional window after a glow step, `lightSources: off`, a rainbow, a magic wand in changing colours, the boring mood's small glows, the corner sky K9/K15, a sun in snow, no looks, the speaker darkening light sources, the moonlit night's light) and `stage_lights_screen_test.dart` (the theater screen at the four sizes); `speaker_cue_test.dart` reads the grade's shade instead of the dimmed figures. Decisions:
  - The speaker's light replaces the spotlight's per-figure dimming (reason: Decision 8, "the whole screen should darken"; the figures sit in the grade, so they darken with the stage and a second dimming would double it); `setDimmed` stays for the cue's end.
  - Glows, hiding, the corner sky and the time's light play only with the scene looks (`useLooks`); the layers always show and the speaker's light always plays (reason: without definitions the stage plays "as before" (plan 4) and the editor's views stay unlit; the speaker cue is a stage setting of its own).
  - The corner sun is drawn at 96 stage units, the moon stays at 64, both kept 26 units from the edges (reason: K9 "the corner sun is small"; the moon was fine).
  - No corner sun when the weather's `sunGlow` is below 0.5 (cloudy, foggy 0.6 keep it; rainy, snowy, stormy 0.3 don't), no corner moon when the weather hides the stars (reason: K15; one factor per weather, data not code, ADR-0028).
  - A light lit by a glow step glows as at night (an optional window by day too) (reason: the writer asked for it; a window's own rule glows only at night).
  - The scene drawings' light sources and the layers' sprites are read once before the show, the layers' sprites kept like the cast's (reason: small images; the stage's image lifecycle holds only drawings and canvas items per scene).
- T4 done: `stage/presentation/lighting_steps.dart` (`LightingSteps`: glow through `StageLights`; focus for the next line, one at a time, a spotlight's shade winning over the speaker's; one directed light with its pool, following its target; particles built-in (`DirectedParticles`) and custom (`customParticles`, a toolkit preset or the step's values, a figure's cut-out, preloaded with the cast) from the stage's shared `ParticleBudget`; one wash; `LightingEnd` by kind and target; a new scene ends all), called from `theater_game.dart` where plan 3 left its no-op; the developer player plays v5 stories' steps through the stage, its bundle may carry light sources and light words (optional index keys), and `--dart-define=STORY_PLAYER_LIGHTS_BENCH=1` runs `tool/story_player/lights_bench.dart` (the built stage, six cases). Tests in `stage_lights_test.dart` (focus spotlight for one line, the other hints, a directed light and its pool, built-in and custom particles with a sprite within the budget, a wash over the sky ended by `LightingEnd` and by the scene's end, reduced motion). Decisions:
  - The benchmark measures the built stage (`TheaterScreen` with the demo meadow), not the looks lab (reason: the lab draws its own composition of the same components; the plan's question is the stage's cost).
  - A custom stream without a duration runs 4 s (reason: the format's doc, "null: 4 s").
- T4 benchmark: the lights benchmark on an own Android emulator (fresh AVD `kt_bench_lights`, Pixel 7, API 34, animations off with the bench's motion on; deleted afterwards): the worst case 229 frames, raster p90 18.0 / max 29.1 ms (spike 17.9 / 28.8), within ± 20 %; build p90 1.9 ms (spike 1.4), one 74 ms build frame when the storm's streams and the particles start together; the particle cap held at 300 ([looks](../evaluations/looks.md), "Built: lights"). The bench's first build broke the script limits (six scenes, two toolkit uses a scene; a sprite particle needs the `sprite` shape): fitted to six scenes. Decision: the iPhone simulator run is left out as in plan 4 (reason: no cached OpenCV simulator build in this worktree, the disk floor; tablet-effects measures on the owner's iPad).
- T5 done: docs: `theater.md` ("Lights", the parts table, speaker cues, "Depends on" with `resources`), `stories.md` (light layers, what the theater reads), ADR-0028 consequence (light colours and kinds through the catalog, the weathers' `sunGlow`), architecture §5 (the level-1 edge `theater → resources`, an allowed dependency now used: reason, the boundary check compares the diagram with the code) and §12 (light layer, speaker cue), `looks.md` ("Built: lights", the weather key `sunGlow`), `TASKS.md` (the plan's line ticked, the corner rule noted in the effects follow-ups), `docs/log.md`. `/code-review` medium: 2 findings, both confirmed and fixed with tests (the time's light faded out and in on every glow step or lighting end: now keyed like the corner sky; a lighting end on a target never ended a wash or particles there). Docs validator conformant (2 known warnings). Deviation: no new integration test "a one-tap story with a sun" (reason: the recorded scan answers predate the light words and the cat photo has no sun; a new recorded answer would need the eval key; the one-tap stage set's sky bodies as layers are covered by `screen_lights_test.dart`, the existing Android suite runs Play, Play through, Try on stage, the editor's flat images and the one-tap flow over the new code).
- Gates after the review fixes: `flutter pub get`, `fetch_assets.py --check` (20 verified), `build_runner` (no diff), `dart format` (0 changed), `flutter analyze` (no issues), `flutter test` (3696 passed, 20 skipped), `check_boundaries.py` (0 violations), `check_spdx.py` (0 missing), `check_licenses.sh` (all permissive), docs validator (conformant, 2 known warnings). Intent: push `feat/lights-and-toolkit` and open the PR.
- Pushed `feat/lights-and-toolkit` at 460f1bd; PR https://github.com/AlSherif/kritzel-theater/pull/176 opened (title "feat(theater): light the stage and play the lighting steps"). Waiting for CI; this note is a local, unpushed commit.
- CI regression (Platform run 50990500727: `android-test (tablet 2/3)`, `speaker_cues_test` "line for cue-narrator: not within 0:03:00"; phone 63 → 93 s): reproduced on own emulators the way CI runs (fresh AVDs Pixel Tablet and Pixel 7, API 34, `-gpu swiftshader_indirect`, animations off, `android_settle.sh`; deleted afterwards) with a temporary probe test (not committed) counting the stage's updates and raster times over 20 s of the sample show. Cause: the speaker's light (Decision 8) made `StageGrade` draw the whole stage into its shader layer on every line (the glow and spotlight cues darken for every line, the narrator evenly), which before ran only for graded looks; the drawn sun's glow added two full-strength gradients per frame. The test freezes a line after 20 stage updates, and the narrator lines no longer got 20 under software rendering. Fix: a shade alone is now an overlay (plain dark rectangles and the ellipse's edge as an image drawn once per softness, faded by the darkness), the shader layer only when something else is graded; a light glow's halo and core are images drawn once per colour, then only faded. Updates in 20 s (glow part / spotlight part), tablet: main 605–699 / 1088–1176, PR head 412 / 738, fixed 577–590 / 945–962; phone: main 886 / 1414, PR head 395 / 942, fixed 721 / 1242. `speaker_cues_test` wall time on the tablet emulator: main 66 s, PR head 67 s, fixed 66 s (locally the show's timeline sets it; on CI the frame rate does). Tests: the overlay's darkness inside, outside and on the edge, the narrator's even shade, the glow images kept on a strength change and redrawn on a colour change. The rest (about 15 %) is the drawn sun's new glow itself.
- `/code-review` medium on the branch after the fix: 4 more findings, all confirmed and fixed with tests: a fading mask glow drew the scene drawings' image after they disposed it (the glow now holds its own clone); after a pan the time's light started from where the view stood mid-pan (`StageLights.settle` at the pan's end); a layer figure that is also a role was decoded twice and one image leaked (layer sprites skip the role figures); lighting steps on a scenery figure without a light word did nothing (its bounds come from the canvas items, a glow step lights it with a magic glow only while the step holds).
- Gates after the regression fix and the second review: `pub get`, `fetch_assets --check` (20 verified), `build_runner` (no diff), `dart format` (0 changed), `flutter analyze` (no issues), `flutter test` (3702 passed, 20 skipped), `check_boundaries` (0), `check_spdx` (0), `check_licenses` (ok), docs validator (conformant, 2 known warnings). Intent: push the fix commits with the earlier notes commit 4d5866d and refresh the PR body's head links.
- Pushed 7c1139e (the fix commits with the earlier notes commit); PR #176 body refreshed (head links, the regression and the second review). CI 51008339615, Platform 51008339406, CLA 51008334902 queued. This note is a local, unpushed commit.
- Done: merged as PR #176 (9113922); CI and Platform green on 7c1139e after fixing the speaker_cues regression (d97d57c) and the second review's findings (ba82753). Not to be resumed.
