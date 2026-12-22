---
type: Plan
title: "M4 · Lighting & looks · 4/6 · Looks as data: weather, season, time of day and mood looks on the stage"
description: "The theater builds each scene's look from shipped definition files: a new theater part looks (definition model, catalog with fallbacks, the LookSource port with the bundled-asset source as the groundwork for uploads later, a versioned definition format with JSON Schema) turns a v5 scene look (weather, season, time of day and its strength, mood look) into the grade, the weather streams and the effect variants the effects part draws: the much darker night, sunrise and sunset with directed sun light and a sky-region grade, the moonlit night, the seasons, the stronger mood looks, the sarcastically funny 'unbearably boring', storm clouds and the diagonal scary lightning by default with their variants, look changes within a scene, thunder and rainbow. The family's stage setting 'Weather looks: automatic / off' (off: weather, season and mood tints neutral; rain, snow, thunder, time of day and the writer's lights stay). The theater implements stories' LookVocabulary for the writer, wired in lib/app's appOverrides() (review 'One-tap story' E8). Definition files follow ADR-0026 (unknown keys kept, newer files read as far as understood). The looks play outside theater_game.dart (D9)."
tags: [plan, theater, looks, effects, weather, seasons, definitions, extensibility, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T22:00:00Z }
contract_version: 3
plan_id: scene-looks
milestone: M4
batch: "Lighting & looks"
revision: 2
mode: detailed
baseline: 0cfd10e
---
# M4 · Lighting & looks · 4/6 · Looks as data: weather, season, time of day and mood looks on the stage

Ticket: none. TASKS.md, M4, batch "Lighting & looks", line 4 (with the lighting spike's "the theater's looks without a
format field" line, the scene-wide part; the lights are plan 5). Input: the [looks spike](m4-lighting-looks-1-looks-spike.md)
("Definitions", "Parameters for format v5", "Defaults per tone", its draft definitions and prototypes), plan 3's v5
model, and the owner, 2026-12-20 (FIRST_DRAFT.md, "Lighting & looks"): "Extensibility: yes make everything extensible
now if you can, or set the groundwork. What cannot be done via definition files could be done via interfaces or
uploaded resources"; "Night: should be quite a lot darker"; "the default should look more diagonal and scary"; "Storm
clouds: again default a bit more aggressive, the basic clouds just in grey can when also moving very slowly, be a good
fit for 'unbearably boring'"; "For now: creative freedom". Batch plan 4 of 6. Mode **detailed**: a new part with data
files and a format of their own, a new cross-module port implementation, a new stage setting.

## Outcome and scope
- **Outcome:** `lib/features/theater/looks/` (new part, Decision 1) with the definition model, `LookCatalog`,
  `LookSource` and `BundledLookSource`, the definition codec and `looks.v1.schema.json`; the definition files in
  `assets/theater/looks/` (from the spike's drafts); `resolveSceneLook` (pure) turning a scene's `SceneLook`, the
  story's mood and style and the stage settings into a `StageLook` for the effects; the stage plays it per scene and
  crossfades it on a `LookStep`, with the weather streams, clouds, thunder, rainbow and the effect variants of the
  definitions; the stage setting "Weather looks"; `TheaterLookVocabulary implements LookVocabulary`, wired through
  `lookVocabularyProvider` (`stories/writing`) in `lib/app/stage_wiring.dart`'s `stageOverrides()`, which
  `appOverrides()` applies (review "One-tap story" E8); `test/app/app_overrides_test.dart` checks it.
- **Acceptance:** every definition file validates against its schema (test) and every id plan 3's fallbacks name
  exists; an unknown id plays its axis's neutral look (test); widget tests at phone and tablet sizes (portrait and
  landscape) show a sunny summer day, a stormy autumn scene with the diagonal lightning, a sunset, a moonlit night, a
  strong night and an "unbearably boring" scene distinctly (probe values and golden images or pixel checks as the
  lighting spike's tests did); "Weather looks: off" removes the tints and keeps rain and the night; the vocabulary
  lists every definition with its labels and writer hint; the benchmark's worst scene look stays within the spike's
  frame times (± 20 %) on the emulator and the simulator.
- **Non-goals:** no light sources, glows, sky-body hiding, focus, directed light, particles or toolkit (plan 5); no
  writer change (plan 6); no uploaded definitions and no definition editor (the extensibility spike, later); no
  audience limits (the batch "Easy AI access & content safety", plan 2: an optional `forYoungChildren` key on the scary
  variants' definitions, which ADR-0026 lets this plan's reader keep without a version bump) and no epilepsy limits
  (later, `TASKS.md`).

## Repository and architecture
- `theater/effects` after plan 1: the grade (`StageGrade`, `stage_grade.frag`), weather (`scene_weather.dart`
  `AirLook`, `airFor`, `moodLook`), the new time-of-day, season and mood rules, variants, `PaperFog`,
  `GoldenShimmer`, `ThunderFlash`, `PaperRainbow`, clouds, rain and snow in `paper_particles.dart`, `ParticleBudget`;
  `stage/presentation/theater_game.dart` (`StagePort.effect`, the plan-3 no-op for new steps), `stage/data/
  stage_preferences.dart` (`theater.cue`, `theater.caption`, `theater.effectsLook` from plan 5 of "Story writing"),
  `stage_settings_screen.dart` / `stage_settings_section.dart`, `stage_preview.dart`.
- The spike's drafts: `tool/story_player/looks/*.json`, `looks.v1.schema.json`, the lab's reader.
- `stories`: `LookVocabulary`, `LookId`, `SceneLook`, `LookStep` (plan 3); the provider pattern of `StoryStage`
  (`storyStageOverrides`, `UnwiredStoryStage`, ADR-0023); `lib/app/stage_wiring.dart` (`stageOverrides()`),
  `lib/app/app_overrides.dart` (`appOverrides()`, used by `lib/main.dart` and every integration test through
  `integration_test/support/start_app.dart`; D6, E5) and `test/app/app_overrides_test.dart` (every port provider wired,
  the unwired defaults fail visibly).
- Sizes (D9): `theater/effects` about 4,770 lines, `stage/presentation/theater_game.dart` 1,144; the looks go into
  the part `looks` and a stage component, `theater_game.dart` only calls them.
- CI: the emulators run with animations off, which the stage reads as reduced motion (`DEVICE_SETTLE` before the first
  file); a test about motion turns animations on itself (as `integration_test/mouths_test.dart`).
- `architecture-rules.json` `parts.theater` (`effects: []`, `stage: [effects]`, `performance: [stage, effects]`),
  `partDiagrams.theater` → `docs/modules/theater.md` (the checker compares its level-2 diagram with the code).
- `pubspec.yaml` assets (the looks folder), the asset loading precedent `ai_access/data/model_settings.dart`.

```mermaid
flowchart LR
  files[("assets/theater/looks/*.json (new)")] --> source["BundledLookSource (new, looks/data)"]
  source -->|"LookSource port (new, looks/domain)"| catalog["LookCatalog (new): definitions by axis and id, fallbacks"]
  catalog --> resolve["resolveSceneLook (new, pure)"]
  scene["v5 SceneLook + LookStep (stories/script)"] --> resolve
  settings["stage settings: Weather looks (new)"] --> resolve
  resolve --> stagelook["StageLook (new, effects/domain)"] --> game["TheaterGame (changed): grade, streams, variants per scene"]
  catalog --> vocab["TheaterLookVocabulary (new)"] -->|"implements LookVocabulary, wired in lib/app (changed)"| writer["stories/writing provider (new)"]
```

Level 2 of `theater` after this plan (the diagram on `theater.md` gets the same change):

```mermaid
flowchart LR
  performance["performance"] --> stage["stage"]
  performance --> effects["effects"]
  performance --> looks["looks (new)"]
  stage --> effects
  stage --> looks
  looks --> effects
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. A part `looks` | New enforced part `theater/looks` (`domain/` definition model, `LookCatalog`, `LookSource`, `resolveSceneLook`; `data/` `BundledLookSource`, codec, schema; `presentation/` `lookCatalogProvider`, `TheaterLookVocabulary`); part map `looks: [effects]`, `stage: [effects, looks]`, `performance: [stage, effects, looks]`; `effects` stays the renderers and their pure parameter types | `effects` already holds about 4,800 lines of renderers; the definitions, their loading and the choice of a look change for other reasons than drawing (isaqb check: one sentence per part); a part, not a module, so no owner stop | isaqb |
| 2. Definition files | `assets/theater/looks/{moods,weathers,seasons,times,variants,toolkit}.json` (envelope `{"format": "kritzel-theater.looks", "version": 1, "definitions": [...]}`, the spike's parameter names), `looks/data/schema/looks.v1.schema.json` (without `additionalProperties: false`); under ADR-0026 the codec reads every known key, keeps an unknown key with its definition and ignores it (a debug-only note), and reads a file of a newer version as far as it understands it; a definition that is broken (a wrong type, a value out of range) is skipped and the rest load (a debug-only note); the built-in files are tested to load whole and without unknown keys; ids unique per axis | Data the theater owns (read-only, shipped with the app, no family data); the format is versioned like every stored format so uploads can come later without breaking; ADR-0026 (accepted after revision 1) makes a newer or richer file readable instead of skipped | owner, isaqb, ADR-0026 |
| 3. Sources | `abstract interface class LookSource { Future<List<LookFile>> files(); }` in `looks/domain`; `LookCatalog` merges sources in order, the bundled one first and authoritative (a later source can add ids, never replace a built-in); only `BundledLookSource` exists now | The groundwork for uploaded definitions (the extensibility spike decides how they arrive and are checked); obvious and cheap now (owner: "what is obvious and possible now, do now") | owner |
| 4. What stays code | Renderers (grade shader, clouds, rain, snow, thunder, rainbow, fog, shimmer, corner bodies, transitions) and their parameter types in `effects`; a definition picks a renderer by name and gives its parameters; a definition naming an unknown renderer is skipped | A shader or renderer can't be safely shipped as data; variants as parameter sets are the extensible part (plan 1 Decision 4); new renderers come through code or, later, the toolkit | isaqb |
| 5. Resolving a look | `resolveSceneLook(SceneLook, {StoryMood storyMood, StoryStyle style, LookCatalog catalog, bool weatherLooks})` → `StageLook` (grade: night darkness by strength, time-of-day grade with the sky region and the sun or moon direction, season grade, weather grade, mood grade, in the spike's order; streams with variants; glow scaling and reach for plan 5; particle factor; transition pace); an unknown or missing id falls back to its axis's neutral entry; a `LookStep` crossfades from the current `StageLook` to the new one over its pace on the stage clock (under reduced motion it switches at once); the stage applies a `StageLook` through a component in `stage/presentation/` (`scene_look_layer.dart`), which `theater_game.dart` only calls (D9) | One pure function, unit-tested, keeps the rules out of the Flame components | ADR-0003 style |
| 6. The family's override | Stage setting **"Weather looks: automatic / off"** (`theater.weatherLooks`, `StagePreferences`, the settings hub's stage section with a live preview; German and English): off plays weather, season and mood looks as neutral (no tints, fog, shimmer, glow dimming) and keeps rain, snow, thunder, the time of day and its strength, and the writer's lights; read when a show starts | The owner decided "only the tints, rain and snow stay" (2026-12-19) for the weather; seasons and mood looks are the same kind of tint, so one switch covers them (a family that wants fewer effects wants fewer tints); the effects look override (paper or crayon) already exists | owner |
| 7. Effect variants on the stage | A lasting stage effect plays the variant its step names (`StageEffectStep.variant`) or else the one the scene's mood look picks or else the definition's default: lightning `diagonal` (scary) by default, `lame` for boring; clouds by weather (storm darker and faster, grey and slow for boring); rain, snow, stars, sun, moon and rainbow as the spike settled | The owner: "have multiple variants … based on the mood"; the writer can name one (the story is king) | owner |
| 8. Vocabulary wiring | `lookVocabularyProvider` in `stories/writing/presentation` (default `UnwiredLookVocabulary`, which throws `StateError('LookVocabulary not wired')`), `lookVocabularyOverrides(LookVocabulary)`; the theater's `TheaterLookVocabulary` reads `LookCatalog` (labels, writer hint, axis, variant's effect kind); `stageOverrides()` adds it, so `appOverrides()` applies it in `lib/main.dart` and in every integration test (`start_app.dart`); `app_overrides_test.dart` gains the provider (wired, and the unwired default throws); unit tests that write stories apply it or a fake | The writer reads the definitions without importing the theater (ADR-0023's pattern); review "One-tap story" E8: the port joins `appOverrides()` and its test | isaqb, review E8 |
| 9. The letterbox | The stage lays its paper under a letterboxed drawing so the grade tints the side bands (lighting spike L7) | Found by the spike; a whole-stage grade needs it | spike |
| 10. Docs | ADR-0028 "Looks are data" (from plan 3) gets its "Definitions and sources" section (Decisions 2–4); `theater.md` (part `looks`, level-2 diagram, "Looks" section: definitions, resolution order, the setting), `architecture-rules.json` (part map), architecture §5 row of `theater`, §8 (looks as data: what is data, what is code, fallbacks), §12; `stories.md` (the vocabulary provider) | Keep docs in step (CLAUDE.md) | rule |

## Tasks
### T1 — The part `looks` and its data
- Decisions 1–4: `lib/features/theater/looks/{looks.dart,domain/,data/,presentation/}`, `assets/theater/looks/*.json`
  (moved from `tool/story_player/looks/`; the lab reads the assets then), `pubspec.yaml` (assets),
  `architecture-rules.json`, `theater.md` level-2 diagram; unit tests (codec, schema validation of every file,
  fallbacks, merge order, a skipped bad definition, a newer file skipped).
- Check: `flutter test test/features/theater/looks`; `python3 scripts/check_boundaries.py` 0.

### T2 — Resolving and playing scene looks
- Decisions 5, 7, 9: `looks/domain/resolve_scene_look.dart`, `effects/domain/` (`StageLook` and the parameter types
  the spike left in prototypes), `effects/presentation/**` (the prototypes made production: grade, streams, variants,
  thunder and rainbow kinds), `stage/presentation/scene_look_layer.dart` (new: per scene, `LookStep` crossfade,
  `thunder` and `rainbow` steps with variants, the letterbox paper), `theater_game.dart` (calls only), `stage/domain/timeline_runner.dart` only if a step needs a new
  port call; unit tests of the resolution (every axis, fallbacks, order, strengths, boring), widget tests of the stage
  (the acceptance scenes) at phone and tablet sizes, portrait and landscape.
- Check: `flutter test test/features/theater`; the lab and the developer player play v5 stories with looks.

### T3 — "Weather looks" and the vocabulary
- Decisions 6 and 8: `stage/data/stage_preferences.dart`, `stage/presentation/stage_settings_*.dart`, l10n (de, en),
  `looks/presentation/theater_look_vocabulary.dart`, `theater.dart` (exports), `stories/writing/presentation/` (the
  provider), `stories.dart` (exports), `lib/app/stage_wiring.dart`, `test/app/app_overrides_test.dart`, widget tests
  of the setting at the four sizes,
  a test that the wired vocabulary lists every definition.
- Check: `flutter test test/features/theater test/features/stories test/app`.

### T4 — Measure, docs and delivery
- The lab's benchmark on the Android emulator and the iPhone simulator (worst scene look), numbers in
  `docs/evaluations/looks.md` ("Built"); Decision 10; `TASKS.md` (this line ticked); `docs/log.md`. Batch pipeline:
  `/code-review` medium, PR, CI green, merge, next branch `feat/lights-and-toolkit`.
- Check: OKF validator; boundaries 0; SPDX; licences (no dependency change).

## Verification
All gates of CLAUDE.md "Build & test"; the definition and resolution tests; the stage's widget tests; Android
integration suite in CI (the settings flow gains the new switch: extend the stage settings integration test, which
starts the app through `start_app.dart`; it checks the switch and the preview's probe values, not motion, so it runs
with CI's animations off). No
native change: no local iOS run (a shader change is Dart-side assets; the nightly runs iOS). Owner acceptance
(optional, on a device): play a story with a stormy scene, a sunset and a night; switch "Weather looks" off.

## Authority
Repository edits as listed (`theater/**`, `assets/theater/looks/**`, `pubspec.yaml` assets, `stories/writing/
presentation/**` and `stories.dart` for the provider, `lib/app/stage_wiring.dart`, `architecture-rules.json`, l10n,
`tool/story_player*`, tests, docs). No new dependency, no AI budget. VCS writes as the batch pipeline describes.
Blocking questions: none.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the new part `looks`
inside `theater` (not a module), the definitions as theater data with a versioned format and a source port as the
upload groundwork, renderers stay code, the vocabulary port implemented by the theater and wired in `lib/app`.

Revision 2 (2026-12-21, before the batch runs) — self-review against what was delivered since:
- format v5 (One-tap plan 1 took v4) and ADR-0028;
- the definition codec under ADR-0026 (Decision 2);
- `LookVocabulary` in `appOverrides()` and its test (review E8, Decision 8);
- the looks played by a stage component, not by `theater_game.dart` (D9, Decision 5);
- the audience limits named as the easy AI access batch's work;
- the integration test through `start_app.dart`, and CI's animation facts.

These changes only apply decisions the owner has already approved: the batch's approval of 2026-12-20, ADR-0026
(2026-12-20), the review fixes ("E1–E8 -> fix everything as recommended", 2026-12-21) and the audience decision
(2026-12-21). The rest adapts the plan to delivered code, so the revision is covered by those approvals. It changes
no product behaviour beyond them.

Approved by the owner 2026-12-20 ("The rest you got right, go ahead, make the plans and implement as planned.");
revision 2 covered by that approval and the owner's decisions named above.

## Execution notes (nonbinding)
- Start 2026-12-22 on `feat/scene-looks` from `origin/main` 1ef7538 (plans 1–3 merged; plan baseline 0cfd10e) plus plan 3's closing notes and the runner follow-up line in `TASKS.md`. Worktree clean before the first edit.
- T1 done: part `theater/looks` (`domain/`: `look_definition.dart` (`DefinitionAxis`, `LookDefinition`, `neutralIds`, the known keys per axis), `look_values.dart` (the typed values of a definition, read from its JSON object), `look_source.dart` (`LookFile`, `LookSource`), `look_catalog.dart` (`LookCatalog.merge`: the first source authoritative, later ones add ids), `resolve_scene_look.dart`; `data/`: `look_codec.dart` (envelope, ADR-0026 reading, `encodeLookFile`), `bundled_look_source.dart` (`BundledLookSource`, `loadLookCatalog`, `lookCatalogOf`), `schema/looks.v1.schema.json`; `presentation/`: `lookCatalogProvider`, `TheaterLookVocabulary`); the six files moved to `assets/theater/looks/` (pubspec assets), the lab's reader and its generated embedded copy deleted, the looks lab and the toolkit eval read the catalog; part map `looks: [effects]`, `stage` and `performance` + `looks`; `theater.md` level-2 diagram. Check: `flutter test test/features/theater/looks test/eval/looks` 22 passed (2 skipped: the paid eval), boundaries 0, analyze clean. Decisions and adjustments:
  - A definition keeps its whole JSON object (ADR-0026: unknown keys stay with it) and its typed values are read from it by the pure `look_values.dart` (the spike reader's rules), not decoded into typed subclasses; the codec in `data/` checks each definition once by reading all its values (reason: one reading path for the stage, the lab and the eval; the eval needs the raw objects).
  - A value out of the schema's range skips the definition for the grade, sky, time, weather and style values (they drive the shader unclamped); the variants' and the toolkit's own types keep the spike's clamping (their types hold their ranges). An unknown closed value (a bolt shape, a motion) takes its fallback instead of skipping (ADR-0026 rule 5), an unknown renderer skips the variant (Decision 4). The plan's T1 line "a newer file skipped" predates ADR-0026: a newer file is read as far as understood (Decision 2 of revision 2; tested).
  - `effects/effects_model.dart` (new model entry of `effects`: domain types only) so the domain of `looks` imports `effects` through an entry, as the checker asks; the `looks` barrel exports no `data/` file (the lab, the eval and the tests import `bundled_look_source.dart` directly).
  - The definitions' own axis enum is `DefinitionAxis` (stories' `LookAxis` splits the toolkit into wash and particles; the same name in both would clash where both are imported).
- T2 done: `stage/presentation/scene_look_layer.dart` (`SceneLookLayer`: per scene `begin`, `LookStep` crossfade, the `night`/`day` steps as a time change, `thunder` and `rainbow` with variants, `rain`/`snow`/`clouds` with variants, the storm's flashes, fog, shimmer); `TheaterGame` wires a `StageGrade` around the scenery, the looks' back layer, the effects' back layer and the figures, hands the look steps to the layer (`plays`/`play`/`end`) and gains `StoryLook look`, `useLooks`, `stageLook`; `LookGrade.lerp`, `SkyGrade.lerp`, `lerpArgb`; `StageEffects.play(light: false)`; `effects.dart` exports the wired components; `TheaterScreen` reads `lookCatalogProvider` and the setting before the show; `TheaterProbe.look`. Tests: `resolve_scene_look_test.dart` (12), `scene_looks_test.dart` (11, the game), `scene_looks_screen_test.dart` (the six acceptance scenes at the four sizes and "off"), `theater_game_test` counts figures among descendants (they sit inside the grade now). Check: `flutter test test/features/theater` passed (after the zone fix below). Decisions:
  - The grade's own easing is off (`fadeSeconds` 0); the layer lerps every grade value itself (cut: at once under the cover; pan: over the pan; `LookStep`: over its pace with ease-in-out; reduced motion: at once, the step still waits its pace) (reason: one crossfade for all values, the scene change covers the snap).
  - The night and day steps with definitions change the time of day (the grade darkens) and keep `StageEffects`' night or day without its stage tint, only the sky cut-outs, so `effects.playing` and the end of a lasting night stay as before; their end restores the earlier time. Without definitions (`useLooks` not called: the editor's views, previews of other modules, older tests) the stage plays exactly as before; thunder and the rainbow still draw with their default variants (reason: no behaviour change where no looks are wired).
  - Sky bodies in the corner (`CornerSky`) are not drawn by this plan: they need the drawn light sources so a drawing's own sun isn't doubled (plan 5's corner rule E1); `StageLook.bodies` already carries them (reason: plan 4 non-goal "sky-body hiding", plan 5 owns lights and bodies).
  - A sky-body variant someone picks wins over the time's bodies, a renderer's default doesn't (the moonlit night keeps its full moon over the default crescent) (reason: found by the resolution test; the lab gave the default precedence).
  - The storm flashes 2 s after the scene starts, then every 11 s (reason: the spike's lab played thunder only on demand; a stormy scene needs it now and then).
  - The look step dispatch lives in the layer (`plays`, `play`, `end`); `theater_game.dart` grew 1,181 → about 1,250 lines for the grade's wiring, `useLooks` and the probe getters (reason: D9, the game only calls the layer).
  - `bundledLookCatalog()` keeps the read catalog, not its Future (reason: a Future kept across widget tests' fake-async zones never completed in the next test; found by the full theater run).
  - The developer player needed no change: it plays `TheaterScreen` inside a `ProviderScope`, so v5 stories play their looks; the looks lab reads the shipped definitions since T1.
- T3 done: `WeatherLooks { automatic, off }` (`stage_style.dart`), `StagePreferences.weatherLooks` (`theater.weatherLooks`), the stage settings' tiles "Weather looks" with a hint (de, en), `StagePreview` in a rainy autumn look that follows the setting at once (`SceneLookLayer.use` re-applies a playing scene's look); `stageOverrides()` adds `lookVocabularyOverrides(const TheaterLookVocabulary())`, `theater.dart` exports `TheaterLookVocabulary`; `app_overrides_test` checks the wired vocabulary and that the unwired one throws; `theater_look_vocabulary_test.dart` (every definition once per axis with labels and hint; effect kinds); `stage_settings_screen_test` covers the tiles at the four sizes in both languages and the preview's look; `integration_test/speaker_cues_test.dart` picks "off", checks the stored setting and the show's probe (looks active, ungraded) and resets it. Check: `flutter test test/features/theater test/features/stories test/app` passed. Decisions:
  - The preview reads the definitions through `bundledLookCatalog()` (a constructor parameter for tests), not a provider (reason: the settings screen and its tests have no `ProviderScope`, and the stage part needs no Riverpod for it).
  - Ids in the vocabulary are unique per axis, not across axes (season and mood both have `none`); the test checks per axis.
- T4 done: the looks lab's benchmark on an own Android emulator (fresh AVD `kt_bench_scene_looks`, Pixel 7, API 34, animations off; deleted afterwards): the worst scene look 241 frames, build p90 1.3 ms, raster p90 17.8 / max 24.6 ms, within the spike's ± 20 % ([looks](../evaluations/looks.md), "Built"); docs: ADR-0028 "Definitions and sources", `theater.md` (parts, "Looks"), `stories.md` (the vocabulary provider), architecture §5, §8, §9, §11, §12, `docs/log.md`, `TASKS.md` ticked. `/code-review` medium: 3 findings, all confirmed and fixed (a step's rain/snow/clouds end left the weather without its stream, and end-all cleared it; a mood or season look step stopped a step's stream; a night/day end undid a time a later look step set), with tests; the full `flutter test` found the no-logging guard on the catalog's `debugPrint` notes (now `LookCatalog.notes` only). Decisions:
  - The iPhone simulator benchmark was left out (no cached OpenCV build for the simulator in this worktree; compiling it would have taken the disk below its 10 GB floor); recorded as a follow-up in `TASKS.md` and in the evaluation (reason: disk rule of the batch run; tablet-effects measures on the owner's iPad).
  - An end of a stream that only the weather plays stops it (the writer's end wins); ending everything brings the weather's streams back (reason: the weather is the scene's state, the steps are the writer's).
- Push intent: `git push -u origin feat/scene-looks`, then the PR "feat(theater): play scene looks from look definitions on the stage" against `main` (after the rerun of the affected test folders: 637 passed, 2 skipped).
- Pushed b1eba1f; PR #175 https://github.com/AlSherif/kritzel-theater/pull/175 opened; CI run 50976788914, Platform run 50976788839 (CLA passed). Not merged: the orchestrator watches CI.
- Done: merged as PR #175 (7fad76b); CI and Platform green on b1eba1f. Not to be resumed.
