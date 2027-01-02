---
type: Module
title: theater
description: Performs a story script as a paper-puppet show on a Flame stage, with captions and voices kept in sync.
tags: [module, core, player]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T20:00:00Z }
---

# theater
**Responsibility:** the performance ([ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md)): loads what a show needs (the script and the stage sets from `stories`, figures and pictures from `drawings`, voices and recordings from `audio`) and performs it as a paper-puppet show on a Flame stage, with captions and voices kept in sync; owns the screens Play, Try on stage and Play through.
**Owns data:** the family's stage settings in `shared_preferences` (speaker cue style `theater.cue`, caption style `theater.caption`, caption font `theater.captionFont`, caption background `theater.captionBackground`, weather looks `theater.weatherLooks`; the retired `theater.effectsLook` is never read and taken away with the next write, plan [effect-looks](../plans/m5-effect-pieces-props-1-effect-looks.md)) and the device's measured detail level (`theater.stage.detail` with `.version` and `.goodShows`, [ADR-0037](../architecture/adr/0037-stage-detail-by-measured-speed.md)); the per-role voice settings travel inside the script's cast. The voice choices (`theater.voice.*`, `theater.narratorVoice.*`, `theater.tempo`), the own voices' packs and the clip cache moved to [`audio`](audio.md) with their keys and paths unchanged (plan [audio-voices](../plans/m4-story-writing-1-audio-voices.md), [ADR-0019](../architecture/adr/0019-sounds-and-voices-live-in-audio.md)).
**Public interface:** `lib/features/theater/theater.dart`: `TheaterScreen(script: ValidScript, language: BCP 47 tag of the story text, images: TheaterImages, voice: VoiceSource?, cueStyle: SpeakerCueStyle?, captionStyle: CaptionStyle?, clips: TheaterClips?, playback: AudioPlayback?)` (the style types `SpeakerCueStyle` and `CaptionStyle` are exported by the stage entry `theater_stage.dart`, not by `theater.dart`: a module passes null and the stage settings apply; plan [module-model-entries](../plans/m5-single-module-model-entries.md), review M9) (null playback with clips = the player the stage's sound port makes, freed with the screen) (a Riverpod consumer: it needs a `ProviderScope` with the stage's sound port `StageSound` / `stageSoundProvider` wired (ADR-0040; unwired it throws a `StateError`): in the app `stageSoundOverrides()` of `lib/app/stage_wiring.dart`, part of `appOverrides()`, fills it from `audio`'s voice of a show, sound focus and device player (`DevicePlayback`); null clips = no recorded lines; null voice = the port's voice, in the app the own voice or the device's text-to-speech as the family chose; null styles = the stage settings; `audience: StoryAudience?`, null = a show without a story, which plays for the family's audience setting through the port `ShowAudience` / `showAudienceProvider` the app shell wires), and for tests only `onProbe` / `TheaterScreen.probeOf(context)` giving a `TheaterProbe` (`@visibleForTesting`: `sceneIndex`, `softStage`, `activity` (`StageActivity`), `activityProgress`, `transitionCovered`, `speakerCue`, `talkOf`, `pauseWhen`, `resume`); `TheaterImages` (port: `figure(FigureRef)` → `FigureImage` (sprite PNG bytes + `SpriteOrientation`: `SpriteView` side/top/front/none and heading, [ADR-0012](../architecture/adr/0012-figure-orientation.md), + the mouth as a `SpriteBox`, null = none, plan [mouths](../plans/m4-one-tap-story-6-mouths.md)), `drawing(DrawingRef)` whole cropped drawing, null = not found; `palette(DrawingRef)` the drawing's main colours as ARGB for the effects, null = none; `setting(DrawingRef)` its setting words, empty = unknown, plan light-sources-and-shapes; `clouds(DrawingRef)` its drawn clouds, `FigureImage.sky` a figure that is a cloud, plan drawn-clouds, see [Lights](#lights)); `TheaterClips` (port: `clip(ClipRef)` → `audio`'s `Clip?`, a recorded line, [ADR-0022](../architecture/adr/0022-story-script-format-v2.md); implemented by `performance`'s `RecordedClips` over `audio`'s `RecordingCatalog`); `SceneStartView(cast, scene, images, look, mood, selected, onTap, onMove, onScale)` (a scene's start with its look as the show draws it, for the story editor, [Scene start view](#scene-start-view); for tests `weatherLooks`) with `theaterImagesProvider` (the library's `StageTheaterImages`); `StageSettingsScreen()` ("Stage" in the settings hub: speaker cue, caption style, font and background and weather looks with a live preview; for tests only `stagePreferences` and `livePreview`); `TryOnStageScreen(choice: ShowChoice?, voice: VoiceSource?)` with `ShowChoice` (`PaperShow`, `ImageShow(DrawingId)`, `StageSetShow(StageSetId)`; opened by the app shell's library); `TheaterStoryStage({VoiceSource? voice, AudioPlayback? playback})`, the theater's side of `stories`' `StoryStage` port (wired by the shell, [Performance](#performance)).
**Depends on:** `stories` (the script model and `validateScript`, the playable story, the `StageSetCatalog`, `stageSetCasting` and `ShowFigure`, the stage set canvas; the `StoryStage` port it implements), `drawings` (`FigureCatalog`: sprites, drawings, orientation, measured colours; the chooser widgets of Try on stage) and `audio` (`VoiceSource` with `SpokenLine`, `AudioPlayback`, `Clip` and `SoundFocus` through `audio_model.dart`; the device's voice of a show, its player and the one sound focus only through the stage's sound port `StageSound`, which the app shell fills from `audio`; the show claims the `SoundFocus` while the theater is open; "Try on stage" has a `ScreenHint`); `resources` (`TagSet` and `LightTags`: a figure's light and glow words, plan lights-and-toolkit, read as `LightTags` since review "Lighting & looks" F2); Flame and Riverpod in `presentation/`.
**Invariants:** a missing or undecodable sprite shows a placeholder instead of failing, a missing drawing plain paper; at most two scenes' scenery images are decoded at a time; the first scene's images are decoded before the show starts (as part of loading), every later scene waits at most 1.5 s (game time) for its images; the next timeline step starts only when the current line has been spoken; a voice failure falls back to timed captions (the line's estimated length on the stage clock) for the rest of the show; the stage clock (Flame game clock) drives all timing; the stage is a fixed 16:9 box of 1600 × 900 units ([ADR-0007](../architecture/adr/0007-theater-stage.md)); a speaker cue and the talking (mouth or wobble) live exactly as long as its caption and always leave the figure at rest; a show doesn't change its styles mid-run.
**Internal layout:** nine parts ([Structure (level 2)](#structure-level-2)): `performance/` (`domain/` the show builders `buildPreviewScript` with `ShowTexts`, `buildStageSetShow`, `recorded_clips.dart` (`RecordedClips`); `presentation/` `TryOnStageScreen`, `show_choice.dart` (`ShowChoice`, `resolveBackdrop`, `showFigure`), `stage_set_play.dart` (`showTexts`, `playStageSet`, `openShow`), `story_play.dart` (`playStoredStory`), `StageTheaterImages` (with `spriteOrientation`, `drawingColours`, `scriptFacing`, `theaterImagesProvider`), `TheaterStoryStage`); `effects/` ([Effects](#effects)); `particles/` (the engine that moves and draws particles); `weather/` (the weather renderers, the materials, their recipes and the stage effects player, [Weather renderers](#lights)); `stage/` with `domain/` `TimelineRunner` (pure: plays a `ValidScript` through two ports), `StagePort` (all visuals and stage-clock waits; `effect` for stage effects), `theater_clips.dart` (`TheaterClips`), `stage_style.dart` (`SpeakerCueStyle`, `WeatherLooks`), `role_voices.dart` (`roleVoices`, `defaultRoleVoices`), `TheaterImages` with `FigureImage` and `SpriteOrientation` (re-exporting `lighting`'s light sources, `scene_look`'s drawn clouds and `effects`' `SpriteBox`, `SpriteView`), `sprite_turn.dart` (the display rule `spritePose`, `enterFacing`, `moveRotationDeg`, `turnDuration`, `bobsWhenWalking`); `timeline_runner.dart` also holds `voiceShapeOf` and `lineLength`; `data/` `StagePreferences` (`shared_preferences`); `presentation/` `TheaterScreen` (with `TheaterProbe` in its part file `theater_probe.dart`), `StageSettingsScreen` with `StageSettingsSection`, `TheaterGame` (Flame, implements `StagePort`) with `lighting`'s `StageLighting` (its lighting wiring), `StageOpenings` (the stage opening) and `stage_image_loading.dart` (which images to decode, the decoder), `SceneDrawings` (the per-scene image cache), `FigureComponent` (with the speaker cue layer and glow, the talk layer and the mouth, `TalkMotion`; implements `lighting`'s read-only `LitSprite` and mounts the `SpriteLight` it builds from its art, holding no light itself), `StageVignette` (the narrator's cue), `PlaceholderSprite`, `BackdropComponent` (implements `LitBackdrop`), `SceneChange` (the opening, the scene changes and the closing over `StageTransition`), `CaptionStage` (gathers the stage's facts for the captions), `StagePreview` (the settings' live stage), `SceneStartView` (a scene's start for the editor); `StageGeometry` and `StageTween` sit in `effects/presentation/` (the effects draw on the same stage); `captions/` the subtitle and the speech bubble with their rules, and the dress port `StageDress` ([Captions](#captions)); `lighting/` holds the lights, the lighting steps and the shadows ([Lights](#lights)); `scene_look/` the scene look layer and the drawn clouds.

**Stage entry (ADR-0040):** `lib/features/theater/theater_stage.dart`, the stage alone for a composition root outside
the modules (the app's, and the web stage's in `webplayer/webstage`): `TheaterScreen`, `TheaterProbe`, `TheaterImages`
and its value types, `TheaterClips`, `StageSound`, `StagePlayback`, `stageSoundProvider`, `ShowAudience` /
`showAudienceProvider`, the styles (`SpeakerCueStyle`, `CaptionStyle`, `CaptionBackground`,
`WeatherLooks`), the dress port (`StageDress`, `stageDressProvider`, `PlainStageDress`, `StageMark`, `CaptionInks`,
`CaptionLight`; ADR-0043), `LookCatalog` and `StageDetail`, exported from the eight stage parts, never `performance`. Only code outside `lib/features` imports
it (`rootEntries` in `architecture-rules.json`); modules use `theater.dart`, which also exports the sound port. The
stage parts (`stage`, `captions`, `lighting`, `scene_look`, `effects`, `looks`, `particles`, `weather`) import other modules only through their model entries
(`stories_model.dart`, `audio_model.dart`, the pure `resources.dart`), so the entry's compile closure (234 files since
plan [module-model-entries](../plans/m5-single-module-model-entries.md), which added `drawings`' pure model to
`stories_model.dart`'s closure; 182 before) holds no widget, provider or adapter of another module;
`test/architecture/stage_closure_guard_test.dart` checks it. The part `stage` has a model entry
`stage/stage_model.dart` (`TheaterClips`) for `performance`'s `domain/`, which reaches `stories` and `audio` through
their model entries too, so every `domain/` file of the theater is pure as compiled.

## Structure (level 2)
Refines the `theater` block of the level-1 view ([architecture §5](../architecture/architecture.md#5-building-block-view)).
`theater` is one module with one public entry (`theater.dart`; beside it the stage entry `theater_stage.dart` for composition roots, ADR-0040), split into **parts** ([ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md),
plan [theater-performance](../plans/m4-story-writing-2-theater-performance.md), 2026-12-19), as `stories`, `drawings`
and `audio` are: each part is a folder `lib/features/theater/<part>/` with its own `domain/` (pure), `data/` (private)
and `presentation/` as it needs, and an entry `<part>/<part>.dart` (exports with `show`) that the other parts use;
`theater.dart` exports from the parts' files directly. `python3 scripts/check_boundaries.py` enforces them (config
`parts.theater` in `architecture-rules.json`) and compares this diagram with the code.

```mermaid
%% arch:level-2 theater
flowchart LR
  subgraph theater_["theater (level-1 block; public entry theater.dart)"]
    performance["performance<br/>Play, Try on stage, Play through<br/>TheaterStoryStage, StageTheaterImages<br/>show builders (domain)"]
    stage["stage<br/>TimelineRunner, StagePort, TheaterImages, TheaterClips<br/>TheaterGame, figures, CaptionStage, TheaterScreen<br/>stage settings, StageOpenings"]
    captions["captions<br/>Caption, CaptionStyle, caption rules (domain)<br/>CaptionOverlay, CaptionFacts<br/>port StageDress, PlainStageDress"]
    lighting["lighting<br/>StageLightSource, PlateLight, LayerLight (domain)<br/>StageLighting, StageLights, WindowLights<br/>NightStars, LightingSteps<br/>StageShadows, PlateSkyCover<br/>SpriteLight, SpriteArt<br/>ports LitSprite, LitBackdrop"]
    scene_look["scene_look<br/>StageCloud, CloudWeather (domain)<br/>SceneLookLayer, DrawnClouds"]
    looks["looks<br/>LookCatalog, LookSource, resolveSceneLook (domain)<br/>BundledLookSource, the definitions' codec (data)<br/>lookCatalogProvider, TheaterLookVocabulary"]
    weather["weather<br/>LitRecipes, bolt, rainbow, scene weather (domain)<br/>the materials: looks and recipes (domain)<br/>StageEffects, MaterialField, Fire, Trail, LightBow, ThunderFlash"]
    particles["particles<br/>LitRecipe, PaperRecipe, ParticleLight (domain)<br/>LitParticles, LitPaper, LitField<br/>WeatherAtlas, LitPaperAtlas"]
    effects["effects<br/>looks, light model, palettes, replacedBy, ParticleBudget, StageLook, SpriteBox (domain)<br/>figure effects, StageGrade, StageGeometry, StageTween"]
  end
  performance --> stage
  performance --> lighting
  performance --> effects
  performance --> looks
  stage --> captions
  stage --> lighting
  stage --> scene_look
  stage --> effects
  stage --> looks
  stage --> particles
  stage --> weather
  captions --> effects
  lighting --> scene_look
  lighting --> effects
  lighting --> looks
  lighting --> particles
  lighting --> weather
  scene_look --> effects
  scene_look --> looks
  scene_look --> particles
  scene_look --> weather
  looks --> effects
  weather --> particles
  weather --> effects
  particles --> effects
```

| Part | Holds | Uses |
| --- | --- | --- |
| `effects` | `domain/`: `effect_look.dart` (`EffectKind`, `EffectLook`, `EffectMood`), `effect_palette.dart` (`effectPalette`, `FallbackColours`), `effect_rules.dart` (`replacedBy`: one light at a time, one stream per weather kind, sparkles stack; `ParticleBudget` with the caps 300 and 150, ADR-0022), the looks' parameter types (`stage_look.dart` `StageLook`, `look_grade.dart`, `light_rig.dart` (`LightRig`, `KeyLight`, `Practical`, `TimeLook`, `WeatherLook`, `NightStrength`, `rigOf`, `mixRigs`; plan [light-rig](../plans/m5-lights-stage-2-light-rig.md), ADR-0036), `kelvin.dart` (`kelvinColour`), `light_source_look.dart` (`LightSourceLook`, `builtInLightSources`), `practical_choice.dart` (`choosePracticals`, `lightLevelAt`, `contourGlowOf`), `indoors.dart` (`isIndoors`, `indoorTimes`), `look_style.dart`, `effect_variants.dart` (with the rainbow's `BowLook`, moved from `light_bow.dart` with the part `weather`), `toolkit.dart`, `light_rules.dart`, `light_sources.dart`, `cast_shadow.dart` (`castShadowOf`, `keyShadowShape`, `mildSunOf`, `loomingOf`, `ShadowTuning`), `stage_opening.dart` (`OpeningRect`, `restInOpening`), `sprite_geometry.dart` (`SpriteView`, `SpriteBox`; plan [lighting-part](../plans/m5-lights-stage-1-lighting-part.md)); the model entry `effects_model.dart` for the other parts' domain); `presentation/`: `StageLight`, `StageGrade`, `StageOpeningMask`, `LightGlow`, `MagicGlow`, `DirectedLight`, `FocusMarker`, `ColourWash`, `FigureEffectLayer`, `ShadowSilhouette`, `ContourGlow`, `StarLights`, `LoomingShadow` and `PassingShadow` (`shadow_shapes.dart`), `StageGeometry` (the 16:9 stage of 1600 × 900 units, ADR-0007), `StageTween` (a visual's progress on the game clock). Both entries show only what the other parts use (review "Lights & stage" H3, guard `test/architecture/theater_entries_test.dart`) | none |
| `weather` | review "Lights & stage" H3 (2026-12-29): the weather renderers of plan [weather-renderers](../plans/m5-lights-stage-5-weather-renderers.md) and their recipes. `domain/`: `weather_recipes.dart` (`LitRecipes`, `PaperRecipes`: the weather's own recipes), `bolt.dart` (`buildBolt`, `strokesOf`), `light_bow.dart` (the rainbow's place `bowOf`, ramp, shimmer, appearing, `afterRainBow`), `scene_weather.dart` (`SceneWeather`, `airFor`, `moodLook`); `presentation/`: `StageEffects` (the stage effects player: plays a look on its layers and ends what `replacedBy` names), `variant_recipes.dart` (the toolkit's custom particles, `customLitLook`), `LightBow` with its `BowRamps`, `ThunderFlash` and `GoldenShimmer` (`weather_extras.dart`); since plan [effect-looks](../plans/m5-effect-pieces-props-1-effect-looks.md) also `fire.dart` (domain: the forms' recipes and light over time; presentation: `Fire`), `Trail`, `MagicStream`, `materials.dart` (`materialBurst`, `smokeColumn`, `builtInImpact`; since plan [effect-forms](../plans/m5-single-effect-forms.md) `MaterialField`, one cell of the materials' table), in `domain/` `material_looks.dart` (`EffectMaterial`, `EffectForm`, the table `materialLayers`, `materialGlow`) and `material_recipes.dart` (see [Effects](#effects)); its entry `weather.dart` shows only what `lighting`, `scene_look` and `stage` use | `particles`, `effects` (domain through `particles_model.dart` and `effects_model.dart`) |
| `particles` | the named cut of plan [effect-forms](../plans/m5-single-effect-forms.md) (2027-01-02, a pure move out of `weather`): the engine that moves and draws particles; it knows no weather, material or effect. `domain/`: `lit_recipe.dart` (`LitRecipe`, `LitKind`, `LitBlend`, `LitLayer`, `PuffLook`: how a field of light is described), `particle_light.dart` (`ParticleLight`, the light particles take, and the colours a spark and a flame have over their lives), `lit_paper.dart` (`PaperRecipe`, `PaperPiece`, `paperShade`), the model entry `particles_model.dart`; `presentation/`: the interface `LitField` every field stops by, `LitParticles` with `material_pieces.dart` (how a drop, its ring, a bubble and a clump of snow are drawn) and `WeatherAtlas`, `LitPaper` with `LitPaperAtlas` | `effects` (domain through `effects_model.dart`) |
| `looks` | `domain/`: `look_definition.dart` (`DefinitionAxis`, `LookDefinition` with its whole JSON object, `neutralIds`), `look_values.dart` (a definition's typed values, read from its object), `look_source.dart` (`LookFile`, the `LookSource` port), `look_catalog.dart` (`LookCatalog`: the sources merged, the fallbacks), `resolve_scene_look.dart` (`resolveSceneLook`, `lookAfter`, `stepVariant`), `effect_materials.dart` (`crossMaterials`: the lists of forms and materials as one definition a pair; plan effect-forms); `data/`: `look_codec.dart` (the file envelope, ADR-0026 reading), `bundled_look_source.dart` (`BundledLookSource`, `loadLookCatalog`), `schema/looks.v2.schema.json` (`schema/looks.v1.schema.json` for the files of version 1, still read); `presentation/`: `lookCatalogProvider` (the one way to the catalog), `TheaterLookVocabulary` | `effects` (through `effects_model.dart`) |
| `stage` | `domain/`: `TimelineRunner`, `StagePort`, `TheaterImages` (it implements `lighting`'s readers of the light sources and the setting words and `scene_look`'s of the drawn clouds and re-exports the light sources and the clouds, with `effects`' `SpriteBox` and `SpriteView`), `TheaterClips`, sprite turn, stage style (`SpeakerCueStyle` with `shadeCue`, `WeatherLooks`), role voices; `data/`: `StagePreferences`; `presentation/`: `TheaterScreen` (with `TheaterProbe`), `TheaterGame`, `stage_readouts.dart` (`StageReadouts`: what the probe and the tests read off the game, review "Lights & stage" H1), `stage_clock.dart` (`StageClock`: the device tests' cap on a frame's stage time), `AfterBuildWriter` (`speaker_head_writer.dart`: a write to a listenable outside the build phase), `CaptionStage` (`caption_stage.dart`: gathers the captions' facts from the figures, the speaker and the openings), `show_pause.dart` (the held show's veil, "Go on" and keys), `StageOpenings` (the stage opening and the rest rule), `stage_image_loading.dart` (which images a scene and the roles need, the decoder), `script_twins.dart` (the mood), the components (`FigureComponent` implements `LitSprite`, `BackdropComponent` implements `LitBackdrop`), `StageSettingsScreen`, `StagePreview`, `SceneStartView` | `captions`, `lighting`, `scene_look`, `effects`, `looks`, `particles`, `weather` |
| `captions` | the named cut of plan design-settings-theater (2026-12-31): the line being spoken on screen ([Captions](#captions)). `domain/`: `caption.dart` (`Caption`), `caption_style.dart` (`CaptionStyle`, `CaptionBackground`, `captionFontOf`), `caption_rules.dart` (tone, places, the tail, pages), the model entry `captions_model.dart` (`Caption` and the two styles, for `stage`'s `StagePort`, runner and preferences); `presentation/`: `CaptionOverlay` with `CaptionLayout`, `CaptionFacts` (what it reads of the stage), `stage_dress.dart` (the port `StageDress` with `stageDressProvider` and `PlainStageDress`, the frame's marks included, [ADR-0043](../architecture/adr/0043-the-stage-is-dressed-through-a-port.md)); nothing in it imports `stage` | `effects` |
| `lighting` | plan [lighting-part](../plans/m5-lights-stage-1-lighting-part.md) (review "Easy AI access & content safety" G2): `domain/`: `stage_light_source.dart` (`StageLightSource`, `PlateLight`, `LayerLight`, `LightWords`, `StageLightReader`, which `TheaterImages` implements), `stage_setting_reader.dart` (`StageSettingReader`, the setting words for the room decision; review "Lights & stage" H1), `window_shaft.dart` (where a window's shaft and patch land, how strongly a shaft shows), `sky_claims.dart` (`SkyClaims`, which claim on the sky counts), `one_sun.dart` (`distinctSuns`, which sun is drawn twice), the model entry `lighting_model.dart`; `presentation/`: the ports `LitSprite` (a figure, 11 read-only members since plan [figure-light-owned-by-lighting](../plans/m6-single-figure-light-owned-by-lighting.md): `role`, `isMounted`, `stageBounds`, `absolutePosition`, `currentWidth`, `currentHeight`, `lift`, `view`, `mirror`, `art` (a `SpriteArt`: the art component, its size at size 1, the mouth as an overlay, `paint` through `renderTree`) and `light` (the hook, a `SpriteLight`)) and `LitBackdrop` (the picture: `backdrop`, `drawingRect`, `items`, `lightItems`, `isMounted`, `absolutePosition`), `StageLighting` (the lighting wiring and the room decision: whether a scene plays indoors), `StageLights` with its jobs of their own (review of the lighting code S2, S3): `DrawnSources` and `DrawnSource` (`drawn_source.dart`: the drawn light sources now, each with its glow and whether it shows), `WindowLights` (the windows' light), `NightStars` (the night's stars) and `LightsNow` (`lights_now.dart`: the look, the scene and the claims they all read), `LightingSteps` with `light_twins.dart` (the lighting enums' twins, review F8), `StageShadows`, `SpriteLight` (`sprite_light.dart`: everything the lights do to one figure, the key's light map, the glow behind the art (`FigureLightGlow`, its layer `behind`), the contour glow's strength and bake, the night lift on the paints of the art and its overlays, the visibility of a sky body; the figure mounts `behind` and `over` in its turn layer and fades by `visibility`; only this part writes it, guard `test/architecture/sprite_light_writes_test.dart`), `ContourGlows` (draws each figure's `SpriteLight.contour`, plan light-sources-and-shapes), `PlateSkyCover` (the cover over a painted sky body); nothing in it imports `stage` | `scene_look` (the cloud values, through `scene_look_model.dart`), `effects`, `looks`, `particles`, `weather` |
| `scene_look` | [review of the lighting code](../evaluations/architecture-review-lighting-size.md) S1 (2026-12-31): how a scene looks. `domain/`: `stage_cloud.dart` (`StageCloud`, `PlateCloud`, `LayerCloud`, `StageCloudReader`, which `TheaterImages` implements, `CloudHold`, `CloudWeather`, `cloudHoldOfStep`; plan drawn-clouds), the model entry `scene_look_model.dart`; `presentation/`: `SceneLookLayer` (resolves a scene's look and is the rig's one writer, ADR-0036), `DrawnClouds` (plan drawn-clouds); nothing in it imports `lighting` or `stage` | `effects`, `looks`, `particles`, `weather` |
| `performance` | `domain/`: `buildPreviewScript` with `ShowTexts` (`stage_preview.dart`), `buildStageSetShow` (`stage_set_show.dart`), `RecordedClips` (`recorded_clips.dart`); `presentation/`: `TryOnStageScreen`, `ShowChoice` (`PaperShow`, `ImageShow`, `StageSetShow`) with `resolveBackdrop`, `playStageSet` and `openShow`, `playStoredStory`, `StageTheaterImages`, `TheaterStoryStage` (implements `stories`' `StoryStage`) | `stage`, `lighting`, `effects`, `looks` |

**Size** (2026-12-23, hand-written lines, `*.g.dart` left out, measured on the branch of plan
[editor-scene-looks](../plans/m4-single-editor-scene-looks.md)): `theater` 17,907; `stage` 7,951, `effects` 7,397,
`performance` 1,319, `looks` 1,196; `theater_game.dart` 1,245 (1,353 before that plan: the lighting wiring went to
`StageLighting`, the image loading helpers to `stage_image_loading.dart`). Rules (review "Lighting & looks" F6;
[architecture §11](../architecture/architecture.md#11-risks-and-technical-debt)): `theater_game.dart` stays under
about 1,250 lines; a new stage feature comes as its own layer or component, not into the game; `stage` is revisited
when it passes about 9,000 lines (the candidate: a part `lighting` with `StageLighting`, `StageLights`,
`LightingSteps`, `FigureLightGlow` and `SceneLookLayer`, done by plan lighting-part). The script's enums reach the
stage through exhaustive switches (`stage/presentation/script_twins.dart`: the mood; `lighting/presentation/light_twins.dart`: the seven lighting enums; review F8), so a
value the script adds fails the theater's build; `twin_enums_test.dart` maps every value. After plan [shadows](../plans/m4-single-shadows.md) (2026-12-24): `theater` 21,176; `stage` 9,747 (past the
revisit mark, a `TASKS.md` follow-up), `effects` 8,521, `looks` 1,545, `performance` 1,319; `theater_game.dart` 1,220.
After plan [lighting-part](../plans/m5-lights-stage-1-lighting-part.md) (2026-12-26, `wc -l`, `*.g.dart` left out):
`theater` 21,017; `stage` 6,829, `lighting` 3,011, `effects` 8,222, `looks` 1,567, `performance` 1,344;
`theater_game.dart` 1,211 (the stage opening went to `StageOpenings`). New marks: `stage` is revisited again at about
9,000 lines (the next candidate: its screens, `TheaterScreen`, `StageSettingsScreen`, `StagePreview`,
`SceneStartView`), `lighting` at about 6,000 (the batch "Lights & stage" builds the rig in it); `theater_game.dart`
stays under about 1,250.
After plan [review-fixes-lights-stage](../plans/m5-single-review-fixes-lights-stage.md) (2026-12-28, `wc -l`,
`*.g.dart` left out): `theater` 28,692; `effects` 12,345, `stage` 7,785, `lighting` 4,975, `looks` 2,116,
`performance` 1,422; `theater_game.dart` 1,235 (1,381 before: the readouts went to `stage_readouts.dart`, the room
decision to `StageLighting`, the rainbow warm-up to `SceneLookLayer.use`, the speaker head's write to
`SpeakerHeadWriter`). **The rules, once:** the marks are data, `sizeMarks` in `architecture-rules.json`
(`theater_game.dart` 1,250, `stage` 9,000, `lighting` 6,000, `effects` 13,000 by the owner's decision of 2026-12-28 on
review H3), and `scripts/check_boundaries.py` prints every mark past it; a new stage feature comes as its own layer or
component, not into the game; a plan that leaves a marked path past its mark records it with the named next cut, and
setting or raising a mark is the owner's decision. The named cuts: `effects` the part `weather` (review H3, before plan
B; done, below), `stage` its screens.
After the part `weather` (review "Lights & stage" H3, 2026-12-29, `wc -l`, `*.g.dart` left out): `theater` 28,626;
`effects` 9,070 (12,345 before), `weather` 3,168, `stage` 7,824, `lighting` 4,977, `looks` 2,116, `performance` 1,422;
the entries `effects.dart` 181 → 138 names, `effects_model.dart` 108 → 50, `weather.dart` 17. `weather` has no mark of
its own (the owner's decision); `effects` keeps its 13,000.
After plan [figure-light-owned-by-lighting](../plans/m6-single-figure-light-owned-by-lighting.md) (review "Lights &
stage" H5, 2026-12-30, `wc -l`, `*.g.dart` left out): `theater` 28,709; `stage` 7,733 (7,824 before), `lighting`
5,145 (4,977 before, with `sprite_light.dart`), `effects` 9,076; `figure_component.dart` 865 (956 before);
`theater_game.dart` 1,238, untouched. Seven exact stage goldens (`test/features/theater/goldens/`, tolerance 0, Linux,
written from the code before the move by `goldens.yml`'s job `write-stage-goldens`) guard how a figure is lit.
After the part `scene_look` ([review of the lighting code](../evaluations/architecture-review-lighting-size.md) S1, a pure move out of `lighting`,
2026-12-31, `wc -l`, `*.g.dart` left out): `theater` 32,019; `lighting` 4,785 (6,144 before), `scene_look` 1,380,
`stage` 9,264, `effects` 9,713, `weather` 3,168, `looks` 2,131, `performance` 1,458. `lighting` keeps its mark of 6,000
and `scene_look` gets one of 2,000 (the owner's decision, 2026-12-31). **`lighting`'s next named cut** (S7): the shadows
(`StageShadows`), a part above `lighting`, since they need `LitSprite`; `cast_shadow.dart` in `effects/domain` would
then be split.
After T1 to T4 of plan [effect-looks](../plans/m5-effect-pieces-props-1-effect-looks.md) (2026-12-31, `wc -l`; the old
paper looks still there): `weather` 5,615 (3,168 before) with a mark of 7,000 (the owner's decision, 2026-12-30),
`stage` 8,553, `lighting` 4,880, `effects` 9,756, `looks` 2,159; `theater_game.dart` 1,240, untouched. After T5
(2027-01-01, the paper and crayon looks deleted, with `main`'s cuts of `stage` and `lighting`): `weather` 5,530, `effects`
8,630, `stage` 8,375, `lighting` 5,150.
After plan [effect-forms](../plans/m5-single-effect-forms.md) (2027-01-02): `weather` 6,970 of its 7,000 (5,488 before), so
its named cut was taken in the same plan, a pure move: the engine (`LitParticles`, `LitPaper`, `LitField`, the atlases,
how a field is described and the light it takes) is the part `particles`, below the recipes. Right after it: `weather`
4,069, `particles` 2,956 (no mark: setting one is the owner's decision). After the owner's
looks of the same day and the review's fixes: `weather` 4,213, `particles` 3,053. The rainbow's colour ramps left the atlas
(`BowRamps` in `weather`); every recipe, wind's included, stayed in `weather`.
After the part `captions` (the named cut of plan [design-settings-theater](../plans/m5-themes-design-13-design-settings-theater.md), a pure
move out of `stage`, 2026-12-31, after plan [player-pause](../plans/m5-single-player-pause.md); `wc -l`, `*.g.dart` left out): `theater`
32,365; `stage` 8,327 (9,564 before), `captions` 1,286; the other parts unchanged. `stage` keeps its mark of 9,000;
`captions` gets one of 2,000 (the owner's decision, 2027-01-01).
After S2 to S4 of the [review of the lighting code](../evaluations/architecture-review-lighting-size.md) (2027-01-01, a
split inside the part, `wc -l`): `lighting` 5,134 of its 6,000 (4,785 before); `stage_lights.dart` 948
(1,846 before), `window_lights.dart` 471, `drawn_source.dart` 341, `night_stars.dart` 236, `lights_now.dart` 116,
`lighting_steps.dart` 801 (873); `stage` 8,270 (8,327), since the player only says what a `light:window` asks for.

## Performance
The part `performance` holds the shows the family starts ([ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md),
plan [theater-performance](../plans/m4-story-writing-2-theater-performance.md); in `stories` until then):
- **Play** (`playStoredStory`): `stories`' `PlayableStories.byId` gives the story with its play-time script (screens
  resolved), the palettes and the voice language; the theater validates (`validateScript`) and opens `TheaterScreen`
  on `StageTheaterImages` with those palettes and the story's recorded lines (`RecordedClips` over `audio`'s
  `recordingCatalogProvider`; a recording that is gone or unreadable lets the voice speak the line; plan
  [record-in-place](../plans/m4-story-writing-8-record-in-place.md)). Play draft (`playDraftStory`, the review's and the editor's "Play") does the same for an
  unstored story. A gone story does nothing; one that can't be read or breaks a rule
  shows "This story can't be played".
- **Play through** (`playStageSet`): `stories`' `stageSetCasting` says who plays, its `StageSetCatalog.showImages`
  looks up or paints the screens' images (`stored: false` for an unsaved draft), `buildStageSetShow` (pure,
  `performance/domain`) builds the script (see [stories, "Path of screens"](stories.md#path-of-screens)), `openShow`
  validates and opens the theater; a failed image tells with a snack bar and plays paper. Nobody set a time for these
  scenes, so the whole show plays at the one its drawn sky suggests (`showLook` over `stories`' `skyTimeHint`; owner,
  2026-12-31: "stars and moon are a hint that the time of day is probably night"): a moon or stars without a sun say
  night, else the plain clear day. Everything the show displays counts: the screens' lights
  (`StageSetShowImages.lights`), the ways' tiles (`plateLightKinds`), the cast and the extras (`figureLightKinds`), and on a whole drawing its painted
  lights and its cut-outs (`drawingLightKinds`), so a sun that plays is never hidden by a night nobody chose. One time
  for all screens: a moon on one screen and a sun on another give the day.
- **Try on stage** (`TryOnStageScreen` with a `ShowChoice`), below.
- **`TheaterStoryStage`** implements `stories`' `StoryStage` (and so `ShowStage`): `playStory`, `playStageSet` and
  `tryOnStage` call the above with the providers of the caller's scope; the app shell wires it
  (`lib/app/stage_wiring.dart`, `stageOverrides()`); its optional `voice` is for tests.

### Try on stage
The first show screen (M2, nothing is saved; in `stories` until plan theater-performance): the family picks a backdrop (`ShowChoice`: plain paper, a stage
set or a whole drawing; M2.5's "original setup" is gone with plan default-roles: placing figures is the stage set
editor's job) and up to four figures from any drawings, then "Play" builds a script, checks it with `validateScript`
and plays it in `TheaterScreen`. Plans
[backdrops-and-preview](../plans/m2-capture-extract-8-backdrops-and-preview.md), [stage-sets](../plans/m2.6-library-stage-sets-3-stage-sets.md), [default-roles](../plans/m2.6-library-stage-sets-4-default-roles.md), [wide-stage-sets](../plans/m2.6-library-stage-sets-6-wide-stage-sets.md).
- `resolveBackdrop` turns paper or a drawing into a scene backdrop (a drawing becomes an `ImageBackdrop`). A stage
  set plays through as described in [stories, "Path of screens"](stories.md#path-of-screens), its live figures over all screens preselected as cast
  cards, the chosen extras entering on its first screen; a wide one carries the "N screens" badge.
- The cast choice offers every figure ([ADR-0011](../architecture/adr/0011-figures-with-suggested-roles.md): the
  script decides who acts): figures whose default role is actor first, then the rest; figures placed in the chosen
  stage set are left out, so none shows twice. A chosen figure `speaks` if it makes sounds (`showFigure`). Unnamed
  figures are numbered ("Figure 1", "Figure 2"); on paper or a drawing "Play" stays off, with the hint "Tap at least one
  figure", until someone is chosen (a stage set plays with its own figures). The backdrop heading says "Background", as
  everywhere else (usability review U15).
- `buildPreviewScript` (pure): a cut (the show's opening covers it), a narrator line, figures in place start there at their mapped size
  (`Placement.scale`, `placementScale` clamps it to 0.1–3.0), the others enter from alternating sides;
  each cast figure says a localized hello with its name ("Hi, I'm {name}!", a fallback without a name) if it `speaks`,
  otherwise it wiggles; figures in place that don't act only stand; nobody bounces; the narrator ends and every
  figure that moves exits (`ShowFigure.moves` false: it stays). The cast is at most `ScriptLimits.maxCharacters` (6).
- `StageTheaterImages` implements the stage's `TheaterImages` on `drawings`' `FigureCatalog` and `stories`' `StageSetCatalog`
  (with `palette`: a resolved screen's palette, else the drawing's measured colours, `drawingColours`):
  `FigureRef(id)` / `DrawingRef(id)` name `FigureId(id)` / `DrawingId(id)` (or a stage set flat image or a preview);
  a sprite comes as `FigureImage` with the figure's orientation mapped to the theater's `SpriteOrientation`
  (`spriteOrientation`); missing files read as null (the theater shows placeholders). Show figures carry their wanted
  look (`scriptFacing`; a figure in place: its drawn look).

## Playing a script
`TimelineRunner.play(validScript)` plays the scenes in order, the script's opening (`StagePort.open`) after the first
scene is shown under its cover and its closing (`StagePort.close`) after the last. Per scene: `StagePort.beginScene`
performs the transition into the scene (the first scene's at once); if the scene has a travel, its scroll (`StagePort.scroll`) and its `during` steps start together and
the travel ends when both have ended; then the timeline steps play one after another. A `TogetherStep` starts all its
children and ends when the last one has ended. A line shows its caption (`speakerName` null for the narrator, else the
cast name), is spoken by `audio`'s `VoiceSource` as a `SpokenLine` with the speaker's voice shape (narrator:
`NarratorSpeaker`, so the family's narrator voice can speak it) and the show language,
and only then is the caption cleared and the next step started. `WaitStep` waits on the stage clock
(`StagePort.wait`); enter, exit, move and gesture steps (figure effects and transformations included) go to
`StagePort.animate`; `StageEffectStep` and `StageEffectEnd` go to `StagePort.effect`, which completes after the
step's own time (a lasting kind's 1 s fade-in, a sparkle's burst, an end at once) while a lasting effect plays on.
The lighting steps of format v5 (`LookStep`, `GlowStep`, `FocusStep`, `LightStep`, `ParticlesStep`, `WashStep`,
`LightingEnd`) and the stage effects thunder and rainbow go to `StagePort.effect` too; `SceneLookLayer`, `StageLights`
and `LightingSteps` draw them (see "Looks" and "Lights"; a lighting step takes no time, a look step its pace).
A figure effect's duration is exact (the mood's pace doesn't stretch it). The domain has no timers: every wait
completes on the stage clock. A step this app version can't play (`OpaqueStep`, story format v4, ADR-0026) is skipped: it
takes no time and makes no port call; the script's other steps play as written.

If the voice throws (no engine, language not available), the runner waits the line's estimated length on the stage
clock instead (words at `ScriptLimits.wordsPerMinute` × voice speed, the formula of `estimateLength`) and does so for
every further line of the run. `cancel()` stops the voice; the runner then makes no further port calls and `play`
completes at once without error. A runner plays once; errors of the stage propagate out of `play`. A line with a `recording` asks
`TheaterClips.clip`; when a clip resolves, `AudioPlayback.play` plays it from its trim start raced against the stage
clock (its played length, `Clip.playedLength`, plus 1 s, then it is stopped); no clips port, no clip, no playback or an error: the voice speaks the line.

**Pause** (plan [player-pause](../plans/m5-single-player-pause.md)): `pause()` holds the show and `resume()` goes on
from where it was (`paused` reads it). The runner closes a gate before every port call (each scene's `beginScene`,
the opening, a travel, each step, the closing), so no step starts while held, and holds the three ports themselves:
`StagePort.pause` (the `TheaterGame` stops its engine, `StageClock.pause`, so every visual and every stage-clock wait
stops; a test's `resumeEngine` through the probe can't undo it), `VoiceSource.pause` and `AudioPlayback.pause` (see
[audio](audio.md)). A pause before `play` holds the show before its first scene; a pause after the end or a cancel
does nothing; `cancel()` ends a held show at once. The runner itself has no timer.

How the voices set language, voice, pitch and rate, and how they fail, is `audio`'s ([audio](audio.md), "The system
voice's adapter"); the runner only needs `speak` to complete or throw.

```mermaid
sequenceDiagram
  participant R as TimelineRunner
  participant S as StagePort
  participant V as VoiceSource
  Note over V: audio (RoutingVoice: own voice or device text-to-speech)
  R->>S: beginScene(i, scene)
  S-->>R: transition done
  par travel
    R->>S: scroll(travel)
  and during steps
    R->>S: animate / showCaption
    R->>V: speak(line)
  end
  R->>S: showCaption(name, text)
  R->>V: speak(SpokenLine: text, language, speaker with shape)
  V-->>R: spoken (or throws, then S.wait(estimate))
  R->>S: clearCaption()
  R->>S: animate(step) for enter, exit, move, gestures
```

## Lines and voices
The theater speaks through `audio` ([audio](audio.md), "Voices"): `TheaterScreen` takes the voice of its sound port
`StageSound` (ADR-0040; in the app `audio`'s `deviceVoiceProvider`, the own voice or the device's text-to-speech, as
the family chose in "Voices") unless a test passes a `VoiceSource`, and plays recorded lines with the port's player
(in the app `audio`'s `DevicePlayback`). The runner maps each `SayStep` to an
audio `SpokenLine` without script types: the narrator is `NarratorSpeaker`; a role is `RoleLineSpeaker(role id,
voiceShapeOf(effective voice))`. **Role voices** (owner, 2026-12-18) are the theater's rule: `roleVoices`
(`domain/role_voices.dart`) gives each role whose script voice is the standard (1.0/1.0) a distinct default from a
fixed table in cast order (pitch 1.0, 1.2, 0.85, 1.3, 0.78, 1.1; speeds 0.9–1.1); a script voice of its own wins; the
narrator stays standard. `audio`'s `VoiceLimits` agree with `ScriptLimits.minVoice`/`maxVoice`
(`test/features/theater/audio_mapping_test.dart`).

## The stage
`TheaterScreen` lays out the largest 16:9 box that fits the screen, centered on a black letterbox (`#000000` since
plan [lights-quick-wins](../plans/m5-single-lights-quick-wins.md)), with the
`GameWidget` inside, the caption overlay over the whole screen (a subtitle may hang in the black frame under the
picture) and the frame's marks on top. **The frame's dress** (plan
[design-settings-theater](../plans/m5-themes-design-13-design-settings-theater.md),
[ADR-0043](../architecture/adr/0043-the-stage-is-dressed-through-a-port.md)): the close mark (top-left, at least
48 dp), the end actions and the "turn the device" note are drawn by the stage's port `StageDress`
(`stageDressProvider`); the app fills it with the family's look (`lib/app/stage_dress.dart`: overlay marks, the
look's buttons and paper note; where no look is around, as in a test that builds the theater in a bare app, it wears
`PlainStageDress` too), unwired the stage wears `PlainStageDress` (Material glyphs and buttons). The marks
fade three seconds after the last touch and come back with a tap on the stage; a faded close mark still takes its
tap; they never fade for a screen reader or at a show's end. **Pause** (plan
[player-pause](../plans/m5-single-player-pause.md)): while a show plays, the pause mark stands top right, opposite the
close mark (`StageMark.pause`; held, `StageMark.play` labelled "Go on"). It holds the show (`TimelineRunner.pause`);
held, the marks don't fade, a veil (`PausedVeil`, `show_pause.dart`) dims the stage under the captions and a big
"Go on" (the dress's primary `endAction`) stands in the stage's middle (`PausedGoOn`; a tap anywhere on the stage goes
on too); the frame's play mark, the space bar (while no control has the keyboard focus) and the media play/pause key (`PauseKeys`) go on as well. A tap on the
playing stage only shows the marks. The app no longer shown (`AppLifecycleListener.onHide`: background, a call taken,
the app switcher) holds the show, and it stays held on return (not `inactive`: Android passes through it when the
theater turns the screen, and with a pulled-down shade); the screen turns off Flame's own background pause
(`pauseWhenBackgrounded = false`). The caption overlay holds a long line's page (`CaptionOverlay.paused`), and the
`GameWidget` takes no focus (it would swallow every key). The probe reads `showPaused`. At the end the ways on ("Play again", "Edit", "Made
together") stand below the stage where the frame leaves at least 104 points there (a phone in portrait, a tablet),
else on the stage's lower edge. While it is open the
app is landscape-only and immersive; on close both return to the app defaults (Flutter can't read the previous
preference). An iPad with multitasking ignores the landscape lock, so in portrait the band below the stage says "Turn
the device for a big stage." (`turnDevice`, usability review U15); requiring full screen in `Info.plist` would lock it
but turns off Split View for the whole app, so it stays a hint. It creates a `TheaterGame` and a `TimelineRunner(stage: game, voice: voice ?? the sound port's voice,
language)`, starts `play` once the game has loaded, shows a replay button when `play` completes (a new runner from
scene 0) and cancels the runner on close and on dispose. Beside "Play again" the end of a show offers the ways on it
was given (`TheaterScreen.endActions`, `ShowEndAction`: an id, a label, an icon and what a tap does; the row `showEnd`
wraps and scrolls on a low stage at a large text size). The stage knows none itself: `performance` gives a **stored
story's** show "Edit" (`showEndEdit`) and "Made together" (`showEndMadeTogether`) from the doors the shell fills
(`ShowEndDoors`, `showEndDoorsProvider` in `performance/presentation/show_end_doors.dart`; unwired, and for a draft
played from its review or a stage set tried on stage, "Play again" stands alone); each closes the theater and opens
its screen where the show was started (plan [made-together](../plans/m5-themes-design-9-made-together.md)).

`TheaterGame` is a `FlameGame` with a fixed-resolution camera (1600 × 900, origin top-left). It decodes the images from
`TheaterImages` as described under "Image lifecycle" (drawings scaled down to at most 2048 pixels on the longer side); a
missing or broken sprite gets a `PlaceholderSprite` (a paper cut-out silhouette in a color hashed from the figure id,
labelled with the role name; backdrop items unlabelled). Its `StagePort` behaviour:
- `beginScene` performs the scene's transition and `scroll` the travel, as described under "Scenes" below.
- `animate`: enter starts just outside the stage toward `from` and walks to `to` at the step's `scale` (format v3):
  from the left or right beyond that edge at the target's height, from above with its feet just above the top edge,
  from below with its top just below the bottom edge (a top view, which turns upright along the move, by its
  half-diagonal), both at the target's x (a straight vertical walk); exit walks
  off toward `toward` the same way from where it stands and removes the figure; move walks to `to`. How a figure turns depends on how its sprite is drawn (see "Orientation").
  Bounce jumps `times` times 10 % of the stage height; wiggle swings ±8°; spin turns about the figure's center; flip
  runs the mirror through 0 (for every view); scale changes the size factor and keeps it until the next scale step of the role in the scene. A
  figure effect plays on the figure's `FigureEffectLayer` (about the feet; a kept pose until `rest`, the next figure
  effect or the scene end); a transformation swaps the role's figure for this scene with its look (a sparkle around
  it, a spin, or at once), keeping position, facing, size, a kept pose and a walk in place. Each Future completes when its effect ends (Flame
  effects; the exact end state is set on completion).
- `effect`: a stage effect on `StageEffects` (back layer behind the figures: clouds, moon, sun, stars; front layer
  over them: light tints, rain, snow, wind, sparkles), with its colours from the scene drawing's palette (asked once per drawing while loading), the story's
  mood and style (`TheaterGame(mood:, style:)` from the script); a sparkle with a target plays around that figure; an
  end fades the named kind (or all) out. Effects end with their scene.
- `wait` is a `TimerComponent` on the game clock; `showCaption` / `clearCaption` set a `ValueNotifier` the overlay
  listens to and start / end the speaker cue (see "Speaker cues").

`FigureComponent` sits at the foot point; its scale is the size factor (base height 315 units, 35 % of the stage),
starting at the placement's `scale` (a role entering later: its enter step's `scale`) and kept while the role exits,
pans and travels in the scene, until a scale step changes it, so scaling keeps the feet on the line. The stage keeps
every size the script asks for (a placement's, an enter step's, a scale step's) and the effects `figure:grow` and
`figure:shrink` within 0.10–1.00 of the stage height (`FigureHeightLimits` in `effects/domain/effect_rules.dart`; the
grow/shrink's range through `FigureEffectLayer`'s `sizeFactor`); the script stays as written (plan
[figure-balancing](../plans/m5-lights-stage-7-figure-balancing.md)). A placement's `figure` plays the role in this scene instead of the cast figure. Inside, back to front `this → effect → hop → cue → talk → heading → turn → art, mouth`: a hop layer lifts
the figure (bob, bounce), a cue layer at the foot point carries the speaker cue, a talk layer at the foot point the talk
wobble (see "Talking"), a heading layer at the figure's center
holds the rotation of a sprite drawn from above, and a turn layer inside it rotates the figure (wiggle, spin; both
reset only this layer, so the heading stays) and mirrors it, and holds the glow behind the art and the mouth over it.

**Orientation** ([ADR-0012](../architecture/adr/0012-figure-orientation.md)). The script's `Facing` is the look on
stage; the sprite's `SpriteOrientation` from `TheaterImages` says how it is drawn (a placeholder or a figure without
information: side, looking right). The display rule `spritePose` (the same case table as `drawings`' `displayPose`)
shows a wanted look: side views are mirrored iff the drawn look differs; top views are rotated by (wanted angle −
heading), 0° for right and 180° for left; front and undirected figures are mirrored iff the wanted look is left. It
applies to placements, the pan carry-over and backdrop items. `Facing.asDrawn` shows the sprite as drawn until the
figure first moves (`drawnFacing` names the look it has then, for flips and sides). On moves: a side view turns to look along x and bobs; a
top view turns the shortest way to point along the move (start to target, y up) over min(250 ms, a quarter of the
move), keeps that rotation and glides without a bob; front and undirected figures never turn (they also enter as
drawn) and bob. Entering from above or below (`enterFacing`), a side or top view keeps its drawn look (a straight
vertical walk doesn't turn a side view; a top view then points along the move, up or down). `CaptionOverlay` draws the subtitle or the speech bubble (see "Captions").

### Scene start view
`SceneStartView` (part `stage`, plan [manual-adjustment](../plans/m4-story-writing-9-manual-adjustment.md),
[ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md): the editor is composed of the theater's
stage) is a `TheaterGame` cut into a copy of a scene without travel and steps: its backdrop (a screen resolved by
`stories` first), its scene look and its `onStage` roles at their start place, size, facing and figure, exactly as the
show's first frame after a cut (a travel scene shows the stage after its travel). Since plan
[editor-scene-looks](../plans/m4-single-editor-scene-looks.md) it shows the look as the show does: the colours of the
scene's time, season and weather and the story's `look` and `mood`, the drawn lights' glows, the sky bodies by time,
the time's light and the weather's streams as their first (pre-filled) frame, inside the stage opening (a dragged
role ends inside the picture, plan [lights-quick-wins](../plans/m5-single-lights-quick-wins.md)); not the look steps, the
speaker's light, thunder flashes or the opening's cover. Before its first frame it reads `lookCatalogProvider` (an
error: the empty catalog, reported) and the stage setting "Weather looks", so it never shows the scene without its look first. The game stays paused and draws one frame per change
(after loading it waits until the game widget has attached the stage, and draws once more when the grade's shader has
loaded); a change of the scene's look begins the scene again, and the game is rebuilt when the figures to decode or the
story's look, mood or style change. It never edits a script: a tap reports the role under the
finger (targets at least 48 px), one finger dragging a role reports its new start place (`onMove`, stage shares,
rounded to 0.001, kept on the stage), two fingers size it about its foot point (`onScale`, 0.1–3 and within the stage's 0.10–1.00 of its height
(`FigureHeightLimits`, plan figure-balancing), rounded to 0.01; a
pinch beside the figures sizes the `selected` role). When the parent keeps the scene as it was (a refused edit), the
figure goes back. The chosen role is outlined.

## Effects
What the stage can show and what is wanted, with ids, settings and code paths, is listed in the
[effects catalog](../effects-catalog.md); a change to effects, looks or lights updates it.

**Effect ids on the stage (format v6, plan [effects-round-2](../plans/m4-single-effects-round-2.md),
[ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md)).** A stage or figure effect step names an
open `EffectId`; the stage resolves it (with its stored `more` words) by `stories`' `resolveEffect` over the catalog's
`effects` and plays the definition's renderer parts (`looks`: `effectPartsOf`, the own parts or the nearest ancestor's).
`effect_plays.dart` plans a step (`planStageEffect`, `planFigureEffect`): each part's strength by precedence (the
step's own field, then a setting, a tail word, the definition's default), its variant by step > detail > part >
strength (`strengthVariants`: rain drizzle/downpour, snow light/heavy, clouds fluffy/rain, lightning sheet/forked), a
detail naming another renderer's variant adds that renderer (`weather:storm:rain:lightning` flashes), and the key it
replaces (`replaces`, else the renderer; a shadow area keys by its role, point or region, at most three);
without definitions the v5 ids play their renderers. `StageEffectPlayer` (`stage_effect_player.dart`) plays the plan on
`StageEffects`, `SceneLookLayer` (`playStream`, `thunder`, `storm`, `rainbow`, `fog`, `changeTime`, `endTime`) and
`LightingSteps` (`effectWash` with its pool, `effectBeam`, `presetParticles`): a new part replaces the part under its
key, an end ends by id, by category or by the ended effect's part keys ("the rain stops" ends a storm's rain), a stream
only the scene's weather plays stops too; a state id (`time:`, `dark:`) plays as its look step; a change of light
(`timeChange`) runs its path (`via`, `to`) over its duration while the scene plays on, at once under reduced motion,
and its end brings the earlier time back; a figure effect maps to a `FigureEffectLayer` move by renderer name
(`float` a slow lift and bob; `float` with `away` drifts out over the top and leaves the role off stage). The light
effect (`_light`): `wash` over the stage or, from `sky`, from above; `glow` around its source; `pool` with a
`LightPool` the dark grade keeps; `beam` a `DirectedLight` from its source to the step's target; the default `glow` on
a placed source and `wash` for `scene`/`sky`; glow blend only, so it never darkens (a test over six presets in day,
night and the dark room); `LightFlicker` (none, soft, normal, strong, stutter) and a hard edge on `ColourWash` and
`DirectedLight` (a `light` step's `flicker` and `edge` too); the tint from `effects/domain/light_tint.dart` (`tintOf`:
the rule table under the category `light`, first match wins: the source figure's glow colour, the preset, the mood, the
weather and the time for `scene`/`sky`, warm last). The shadow area plays a `wash` part with blend `shade` around its
role, at its point or over a region. The shadow renderers (plan [shadows](../plans/m4-single-shadows.md), see
"Shadows" under "Lights"): `castShadow` forces a role's (or every figure's) cast shadow on (`source`, `length`, `edge`)
or, with `off: true` (`shadow:none`), off, keyed by its role, lasting until an end or the scene's end; `loomingShadow`
lays a big shadow of a role (also off stage) or a shape on the back wall; `passingShadow` sweeps a shape across (a
burst). New renderer pieces: hail as bouncing pellets (since plan weather-renderers `LitRecipes.hail`, light that
bounces once), falling leaves (`particles.fallingLeaves`), the peek (an `EnterStep` with `peek`: a third
of the way in and back, off stage), a move's `arc` and `roll` (`FigureComponent.walkTo`), a colourful `MagicGlow`
(every colour at once), the cover colours `day` and `sunset`. `theater_game.dart` only hands the steps over
(`effectPlayer`). The developer player's effect ids lab (`tool/story_player/effect_ids_lab.dart`) plays every id as a
chip on the real stage; `LightsBench(round2: true)` measures six round-2 cases (`STORY_PLAYER_LIGHTS_BENCH=round2`;
[evaluation](../evaluations/effects.md), "Effects round 2 on the stage"). For tests: `TheaterGame.effectPlayer`
(`playing`: the lasting parts' keys), `lightingSteps.pools`, `looks.sceneLook`; the integration test
`effects_round_2_test` plays a v6 story on the sample pack's kitchen.

The effects spike ([evaluation](../evaluations/effects.md), plan effects-spike) built stage and figure effects as Flame
components (since plan theater-performance the part `effects`: the pure rules in `effects/domain/`, the components in
`effects/presentation/`; since review "Lights & stage" H3 the weather renderers, their recipes and `StageEffects` in the
part `weather`); the M4 script format change
([script-format-change](../plans/m4-story-foundations-4-script-format-change.md), [ADR-0022](../architecture/adr/0022-story-script-format-v2.md))
wires them in: `TheaterGame` holds `StageEffects.back` (behind the figures) and `.front` (above them), every
`FigureComponent` a `FigureEffectLayer`; `StagePort.effect` and `animate` drive them from the script's steps.
- `effects/domain/` (pure Dart): `effect_look.dart`, `effect_palette.dart` and `effect_rules.dart` (`replacedBy`: a
  light replaces every light, a weather kind its own stream, a sparkle nothing; `ParticleBudget`: 150 per effect, 300
  per stage, ADR-0022): `EffectKind` (stage: sparkle, night, day, light, rain,
  wind, clouds, snow; figure: bow, stretch, squash, tilt, shake, wobble, hop, fall over, grow, shrink, spin, since
  plan effects-round-2 float; the renderers, which the effect definitions name),
  `EffectMood` (speed, overshoot, darkening), `EffectLook` (kind, intensity, palette,
  mood, duration, direction, point), and `effectPalette`: the effect's colours from the drawing's main colours
  (`TheaterImages.palette`, from `drawings`' measurement) by one rule per kind, with crayon fallback colours. The
  script's `StoryMood` maps to `EffectMood`; its `StoryStyle` is no longer read (plan
  [effect-looks](../plans/m5-effect-pieces-props-1-effect-looks.md)).
- `stage_light.dart`
  (`StageLight`: multiply and screen tints and a lamp's light pool, flat since plan
  lights-quick-wins, which removed `shaders/paper_light.frag` and the sky cut-outs), `weather/presentation/stage_effects.dart` (`StageEffects`: plays a look on its layers and ends what
  `replacedBy` names) and `figure_effects.dart` (`FigureEffectLayer`: a layer between the foot point and the art
  that turns and scales about the feet; lasting poses until a new effect or `reset`).
- Reduced motion: particle fields become a few still pieces or lights that fade; figure one-shots don't move; lasting poses are
  taken in 0.2 s.
- The developer story player (`tool/story_player_main.dart`, debug builds; profile builds too since plan
  [tablet-effects](../plans/m4-single-tablet-effects.md); built as the developer lab, flavour `lab` with its own app id,
  since 2026-12-25) has an effects lab and plays the story spike's answers
  mapped to format v2 (see the evaluation, "How to watch the effects"); "Measure all" runs the effects, lighting and
  looks labs' benchmarks and the lights on the built stage in turn and shows one summary (evaluation, "On a tablet").
- **Lighting** from the lighting spike (on the stage since plan
  [lights-and-toolkit](../plans/m4-lighting-looks-5-lights-and-toolkit.md); see "Lights" below) ([evaluation](../evaluations/lighting.md), plan
  [lighting-spike](../plans/m4-single-lighting-spike.md), 2026-12-19), for format v4: `effects/domain/light_rules.dart`
  (pure: `LightSourceKind`, `LightStrength`, `SkyTime`, `StageWeather`, `glowFor` per kind, strength, mood, time and
  weather, `nightFactor` (lighter colours darken
  more), `speakerShade` per `ShadeCue`, `FocusHint`, the transitions (`TransitionKind`, `TransitionPace`,
  `TransitionColour`, `TransitionSoftness`, `coverAt`, the defaults) and `ThunderRules`), `weather/domain/scene_weather.dart` (pure: `SceneWeather` with `neutral`, `airFor` per weather, time of day and mood, the setting "Weather looks", `moodLook` per story mood) and, in
  `effects/presentation/` (`StageGrade`, with `ThunderFlash`, `LightBow` (until plan weather-renderers `PaperRainbow` and
  `PaperFog`) and `GoldenShimmer` in `weather/presentation/` since review H3, on the stage
  and exported by `effects.dart` since plan scene-looks, `LightGlow`, `DirectedLight`,
  `FocusMarker`, `MagicGlow` and `ColourWash` since plan lights-and-toolkit): `StageGrade` (the image-filter shader
  `shaders/stage_grade.frag` over the scenery and the figures: since plan
  [light-rig](../plans/m5-lights-stage-2-light-rig.md) the scene's light rig in one pass (drawing × (the ambient pair
  mixed by height + the key by its side falloff), of whose dark each of up to six practicals, the night's pools among
  them, takes its share (`withPracticals`) × level, then
  the rig's and the look's saturation and contrast, the mood tint, hue bands, split tone, the weather's fog veil and
  sky band, the edge glow from the key's side, the shade around the speaker or a focus, the vignette; 114 floats of
  uniforms, `StageGrade.uniformFloats`); a change of rig eases over `fadeSeconds` through `mixRigs`; a multiply,
  fog and glow fallback without Impeller), `LightGlow`, `DirectedLight`,
  `ThunderFlash`, `LightBow`, `LitParticles` and `GoldenShimmer`, `FocusMarker`, and `StageTransition` (`shaders/stage_transition.frag`: fade,
  cross-fade, paper dissolve, iris, paper wipe). Both filters turn their coordinates and their input only where `filter_orientation.dart`
  measured them upside down (`shaders/filter_probe.frag`, once, before either shader loads; a failed measurement is
  tried again), not by a fixed rule for OpenGL ES: the flip dart:ui's docs ask for there turned the stage upside down with Flutter 3.50's Impeller (plan
  [editor-scene-looks](../plans/m4-single-editor-scene-looks.md); `sample_stories_test` checks it on a device, on a screenshot through a fresh image view: on the CI's x86_64 emulator
  `integration_test`'s image view went stale and its screenshots showed the graded stage black, while the app's own surface
  drew it right). The developer player's lighting lab (`tool/story_player/lighting_lab.dart`)
  shows them on the demo meadow, paper or the test photos' sheets with light sources (the made-up set since plan replace-real-drawings).
- **Looks** from the looks spike, on the stage since plan [scene-looks](../plans/m4-lighting-looks-4-scene-looks.md)
  (the grade, the weather streams with their variants, fog, shimmer, thunder and the rainbow; see "Looks" below; the
  magic glows and the toolkit since plan lights-and-toolkit, see "Lights"; its corner sky bodies went with plan
  lights-quick-wins). The prototypes ([evaluation](../evaluations/looks.md), plan
  [looks-spike](../plans/m4-lighting-looks-1-looks-spike.md), 2026-12-21), for format v5: in `effects/domain/` (pure)
  `look_grade.dart` (`LookGrade` with hue bands, split tone and vignette, `LookGrade.combine` in the order
  season → mood, `GlowScale`), `light_rig.dart` (since plan light-rig: the rig, the time's and the weather's looks,
  `NightStrength`; it replaced `scene_time.dart`'s closed `SceneTime` and `SkyGrade`), `look_style.dart` (`LookStyle`, `variantFor`, `scaledGlow`),
  `effect_variants.dart` (`LightningLook`, `CloudLook`, `StreamLook`, `SkyBodiesLook`, `GlowHint`,
  `MagicGlowLook`; the rainbow's `BowLook` in `light_bow.dart` from plan weather-renderers to review H3, here again since) and `toolkit.dart` (`ColourWashSpec`, `ParticleSpec` with their ranges); in `effects/presentation/`
  `ColourWash`, `MagicGlow` and (in `weather/presentation/` since review H3) `variant_recipes.dart` (the toolkit's particles as lit paper, a
  figure or a backdrop box as sprite; its spark, flake and drop and the presets fireflies and rising stars as light: `customLitLook`), and variant
  parameters on `StageGrade` (the shader's new uniforms), `ThunderFlash` (bolt shapes) and `LightBow` (a sun's ray
  count and droop went with its rays, 2026-12-30: `rays` and `droop` in a definition are ignored). The developer player's looks lab (`tool/story_player/looks_lab.dart`) reads the shipped
  definitions (`assets/theater/looks/`) through the part `looks`.

### Fire, materials and trails, and lit paper (plan effect-looks)
Plan [effect-looks](../plans/m5-effect-pieces-props-1-effect-looks.md) (2027-01-01): the pictures before
and after are in the [comparison](../evaluations/effect-looks.md).

- **Lit paper.** Hearts, confetti, leaves, wind's scraps, the toolkit's paper shapes, a figure's copies and the
  built-in impact are `LitPaper`: eight turning frames a half turn, a lit and a shaded side, a bright edge toward the
  key light and a glint, in the scene's light (`paperShade`); by moonlight paper keeps its colour, in pitch black it
  goes dark with the rest (`ParticleLight.inTheDark`). `paperTurn` lets a piece linger on its faces.
- **Light.** Fireflies, rising stars, the magic stream (`MagicStream`) and the focus shimmer are points and glints of
  light: added in the dark, drawn over a pale picture.
- **The built-in impact** is one word, `builtInImpact` in `materials.dart` (paper, the owner's choice of 2027-01-01; with
  `sparks` the burst would light the stage for a moment too).
- **The new effects.** `StageEffectPlayer` plays the renderer `material` (a `form` and a `material`) and fire's own forms
  through `MaterialPlays`, as fields of the lighting layer (`LightingSteps.playField`). Fires,
  smokes and trails key by their role or point. `LightingSteps.fieldLight` gives a fire's or a material's light: one more candidate for
  the practicals (`choosePracticals`: the strongest stay), read each frame from `Fire.glow` or `Trail.glow`. Lights that
  overlap never bleach the picture: each takes a share of the dark
  ([ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md), "Amendment (2027-01-02)"). Stars and sparkles
  only shimmer, in a pale tone (`materialGlow`, `materialShine`); by day every effect's light keeps an eighth of its
  strength (`effectLightAt`), a hint on the paper.
- **Movement** comes only from `update`, so the player's pause holds every one of them. A `Trail` reads its figure's
  box and foot each frame, emits from a speed of 40 units a second, ignores a jump and ends by itself 0.2 s after the
  role has left. Under reduced motion the tongues stand and fade. Fire's trail leaves its flames on the ground (`_flame`,
  one every 24 units of the way) unless the figure flies; its stop is `burnOut`, which waits until they have burnt down,
  so its light has a key of its own; only a scene's end cuts them off.
- **Budget.** Every tongue, ember, spark and puff comes out of the stage's one `ParticleBudget` (150 an effect, 300 a
  stage); the detail levels thin them ([effects catalog](../effects-catalog.md#detail-levels-adr-0037)).
- **Bursts.** The script knows the bursts and their lengths (`StageEffectStep.burstLengths`, `TimingDefaults`); a test
  keeps them equal to the definitions' `lasting: false` and `seconds`.
- **Materials and forms** (plan [effect-forms](../plans/m5-single-effect-forms.md), 2027-01-02;
  [pictures](../evaluations/effect-forms.md)). Twelve materials in five
  forms (it stays, comes once, bursts, hits, trails) are one table, `materialLayers`: a cell is a few layers of light or
  lit paper, each with a recipe, where it starts and a delay. `MaterialField` plays a cell in a box it reads every frame
  (who's, or a place's) and `Trail` the cells of the form `trail`; six cells keep a renderer of before (flames, the
  fire burst, the presets, the sparkle). **`MaterialPlays.play`** (`stage/presentation/material_plays.dart`) plays any
  pair from plain values (who or a place, direction, strength, size) without a story step: the seam for effects a
  figure's own actions set off. A pair the definitions name and the stage doesn't know plays nothing and is kept in
  `StageEffectPlayer.unknownMaterials`.
- **Words.** A definition whose id is a bare word (`fire`) wins over another's alias of that word in the stage's
  vocabulary; the writer's (`LookCatalog.writerEffects`) leaves out a category nothing is offered of, so its `fire` is
  still `light:fire`.

## Looks
Each scene's look comes from data, the theater's look definitions ([ADR-0028](../architecture/adr/0028-looks-are-data.md),
plan [scene-looks](../plans/m4-lighting-looks-4-scene-looks.md)); the renderers stay code in `effects`.
- **Definitions.** `assets/theater/looks/{times,seasons,weathers,moods,variants,toolkit,effects}.json`, each an envelope
  `{"format": "kritzel-theater.looks", "version": 2, "definitions": [...]}` with the schema
  `looks/data/schema/looks.v2.schema.json` (version 2 since plan [light-rig](../plans/m5-lights-stage-2-light-rig.md),
  ADR-0028 amendment "the rig": a time is a rig definition with `ambient` sky and ground, `key` (`kelvin` or `colour`,
  `strength`, `arc`), `glow`, `night`, `sky`, `order`, `moon`, `drawnMoon` (the light a drawn moon gives a time without a key),
  `offered` and `aliasOf`; a weather the rig's
  multipliers, `saturation`, `contrast`, `shadows`, `fog`, `skyBand` and the drawn clouds' `cloudDark` and `cloudDrift` (plan drawn-clouds); a version 1 time or weather is read through
  `rigFromVersion1` and `weatherFromVersion1`, noted on the catalog). Fourteen times: `noon` (the neutral one, the
  default), `day` (its alias), `dawn`, `sunrise` (dawn's alias with a stronger, higher key), `morning`, `afternoon`,
  `goldenHour`, `sunset`, `blueHour`, `dusk`, `night`, `moonlitNight`, `darkRoom`, `pitchBlack`; all are offered to the
  writer and the editor since plan [writer-lights](../plans/m5-lights-stage-8-writer-lights.md) (`offered: false` stays
  a definition's way to be played by id before it is offered; no shipped definition uses it now). A definition has an `id` (unique per axis), an `axis`, `labels` (`de`, `en`),
  a `writerHint` and its axis's parameters; a variant names its `renderer` (lightning, clouds, rain, snow, stars, sun,
  moon, rainbow, glow) and one per renderer is the `default`. The codec reads them under ADR-0026: an unknown key stays
  with its definition and is ignored, a newer file is read as far as understood, a broken definition (a wrong type, a
  grade, sky, time, weather or style value out of the schema's range, an unknown renderer) is skipped and the rest
  load, an unknown closed value (a bolt shape, a motion) takes its fallback; each note stays on the catalog (`LookCatalog.notes`, for the tests and the labs), nothing is logged.
- **The audience's limits** (plan [audience-setting](../plans/m5-easy-ai-access-content-safety-2-audience-setting.md),
  T3; plan [story-audiences](../plans/m5-single-story-audiences.md), ADR-0039: the owner, 2026-12-27, the soft stage
  "only for the youngest"): `limitsFor(StoryAudience)` (`effects/domain/audience_limits.dart`, a `switch` over the
  four known ids) gives `AudienceLimits.youngChildren` for a `little` story and for an audience the app doesn't know
  (fail closed), `AudienceLimits.asWritten` for `child`, `teen` and `adult`. The little
  ones see every variant marked `scary: true` as its `gentle` one (`LookCatalog.forAudience`, only when the gentle
  variant belongs to the same renderer: `lightning.diagonal` and `lightning.forked` → `lightning.sheet`,
  `clouds.storm` → `clouds.rain`), a flash of at most 0.6, no snap-on flash and a sky at most 0.2 dark. They apply where
  the stage resolves variants: `resolveSceneLook` (the scene's variants and its lightning), `stepVariant` (a look or
  thunder step's variant) and the layer's step lightning. `TheaterScreen.audience` reaches `SceneLookLayer.use` through
  `TheaterGame.useLooks`; `story_play` passes the story's own audience. A show without a story (a stage set's
  play-through, "Try on stage", the built-in sample show) passes none and plays for the family's audience setting
  (the owner, 2026-12-27; ADR-0039, "As built"): the screen asks the port `ShowAudience` (`showAudienceProvider`,
  `stage/presentation/show_audience.dart`) once when it opens. The app shell wires the port to `ai_access`'s setting
  "Who are the stories for?" (`lib/app/stage_wiring.dart`; `theater` does not use `ai_access`) and hands over the id
  as it is stored, so "For the little ones" and an id the app doesn't know play the soft stage; an unwired port
  or a setting that can't be read plays for the little ones. `TheaterProbe.softStage` tells a test which stage plays. Below `TheaterScreen` the limits have no
  default (plan [review-fixes-easy-ai-access](../plans/m5-single-review-fixes-easy-ai-access.md), review G1: fail
  closed): `resolveSceneLook`, `stepVariant`, `SceneLookLayer.use` and `TheaterGame.useLooks` require them, and a layer
  whose `use` never came holds `youngChildren`. The editor's still view (`SceneStartView`) takes the story's
  `audience` (required) and calls `limitsFor` itself, so a `little` story's storm shows its gentle variants there as in
  the show (a story not loaded yet: the little ones' limits); the stage settings' preview (`StagePreview`) has no story and plays for the little ones; the developer
  lab `effect_ids_lab.dart` shows every variant as written on purpose.
- **Effects** (axis `effect`, `effects.json`, plan [effects-round-2](../plans/m4-single-effects-round-2.md),
  [ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md)): the categories (`weather`, `light`,
  `transition`, `magic`, `figure`, `shadow`, with aliases and a default id; `time` and `dark` as state categories
  without definitions) and 58 definitions with labels, writer hint, German and English aliases, `on`, `lasting`,
  `seconds`, declared settings, details, `replaces` and `plays` (renderer parts: `effectRenderers` in
  `looks/domain/effect_definitions.dart` names each renderer with the settings it reads; an unknown renderer skips the
  definition with a note, a missing parent or category is a note); the light tint rules under the category `light`.
  The times carry `tags` (their state ids) and `aliases`; the catalog builds the state entries from them, so the scene
  look reader and the effect resolver read one list. The time `darkRoom` (dark without sky: no sky bodies, no corner
  sky; drawn lamps, candles, fire and windows glow and pool) is a time without `sky`. `variants.json` has the glows
  `yellow`, `orange`, `colourful`, `cold` and `rain.hail`, `toolkit.json` the particles `fireflies`, `confetti` and
  `risingStars`. `LookCatalog.effects` is the script's `EffectVocabulary`; `effectPartsOf(id)` and `tintRules` are the
  theater's reading of it.
- **Sources.** `LookSource` (`files()`) is the port; `LookCatalog.merge` reads the sources in order, the bundled one
  (`BundledLookSource`, the asset files) first and authoritative: a later source may add ids, never replace a built-in.
  Only the bundled source exists; uploads come with the extensibility spike. `lookCatalogProvider` is the one way to
  the catalog (review "Lighting & looks" F5): its private loader reads the bundled files once per app run; the theater
  screen reads the provider before a show, the stage settings' preview gets it from its caller
  (`StageSettingsSection`), and the writer's vocabulary reads it through `TheaterLookVocabulary.of`.
- **Resolution.** `resolveSceneLook` (pure) turns a scene's `SceneLook` (with the story's `StoryLook` for the mood and
  season the scene doesn't name) into the effects' `StageLook`: the light rig (`rigOf`: the time's ambient pair by its
  night strength (soft 1.25, normal 1, strong 0.8, never under luminance 0.20) and a spooky look's extra darkening,
  under the weather's multipliers; the key by its kelvin, strength and arc; the weather's fog, sky band and edge glow;
  plan [light-rig](../plans/m5-lights-stage-2-light-rig.md)), its darkness (`clamp((0.9 − ambient luminance) ÷ 0.75)`,
  what pools, stars and lamps read), the season's and mood's grade after it, eased for the night, the weather's
  clouds, rain and snow with their variants (counts scaled by the mood's particle factor) and thunder, and per
  renderer the variant: the scene's pick, else the mood's, the season's, the weather's, else the default (the
  diagonal lightning; the lame one for "unbearably boring"). An unknown or missing id plays its axis's neutral entry
  (`neutral` weather, `none` season and mood, `noon`). A scene built without a look is a clear day at noon
  (`SceneLook()`'s weather is `clear`); a stored `neutral` weather at the neutral time plays as drawn (no rig, the
  owner's Decision 13: old stories are not migrated). "Weather looks: off" keeps the time's rig under a clear sky:
  the rain, snow, clouds and thunder stay without their tints.
- **On the stage.** `SceneLookLayer` (`scene_look/presentation/scene_look_layer.dart`) plays it; `TheaterGame` only calls it.
  The grade (`StageGrade`) holds the scenery (the paper under a letterboxed drawing included), the looks' back layer
  (the rainbow), the effects behind the figures and the figures; the flashes go over it. The layer is the rig's one
  writer (ADR-0036, L2): it sets `StageGrade.rig` and the look's grade; a weather's fog and sunny glow are the rig's
  (the paper fog and golden shimmer of the weathers went with plan light-rig). A scene starts its look at once under its cover (over the pan for a pan); a `LookStep` changes the
  axes it names and crossfades the grade over its pace (600, 1100 or 1800 ms) on the stage clock, at once under reduced
  motion, and restarts the streams only when the weather, mood or season changes; a stormy look flashes after 2 s and
  then every 11 s. The `weather:thunder` and `weather:rainbow` effects play their variant (the step's, else the scene's
  pick, else the default); rain, snow and clouds play theirs; a change of light (`transition:*`, the v5 night and day
  migrated to `transition:day-to-night` and `night-to-day`) changes the time of day along its path and its end brings
  the earlier time back (see "Effects"); since plan light-rig the path runs through the times between by their
  `order` (`SceneLookLayer.timePath`: from `morning` to `night` through `noon`, `afternoon`, `goldenHour`, `sunset`,
  `blueHour` and `dusk`), the rig eases leg by leg with the key travelling along its arc (forward under the stage
  from night to morning), the scene's time follows each leg, and a look step on the way keeps the journey; under
  reduced motion the rig goes straight to the last time. `TheaterProbe.rig` reads the rig shown, `TheaterProbe.suns`
  the sun bodies shown (at most one per scene, plan light-rig Decision 12; `one_sun_test.dart` walks the packs). **One stage mode**
  (review "Lighting & looks" F6, plan [editor-scene-looks](../plans/m4-single-editor-scene-looks.md)): the stage
  always plays looks. Until `useLooks` gives the definitions it holds `LookCatalog.empty()`, whose looks are each
  axis's neutral one (no time of day: every sky body shows) and whose variants and glows are the renderers' defaults;
  the theater screen keeps it when the definitions file can't be read (the error is reported). Every caller with a
  show (the theater screen, the settings preview, the editor's `SceneStartView`) gives the definitions;
  `TheaterProbe.look.defined` says whether it has them.
- **The setting.** "Weather looks" (`theater.weatherLooks`: as the story says, or off) in the stage settings, with the
  live preview in a rainy autumn look; read when a show starts.
- **For the writer.** `TheaterLookVocabulary` implements `stories`' `LookVocabulary` from the catalog (labels, writer
  hint, axis; a variant names its stage effect kind: lightning is `thunder`; `effects()` the effect vocabulary with the
  states built from the times); `lib/app/stage_wiring.dart` wires
  `TheaterLookVocabulary.of` (on `lookCatalogProvider`) in `appOverrides()`, so an override of the provider reaches the
  stage and the writer alike.

## Lights
The drawn lights and the lighting steps of format v5 (plan
[lights-and-toolkit](../plans/m4-lighting-looks-5-lights-and-toolkit.md)); `TheaterGame` only calls the two components
`StageLights` (`lighting/presentation/stage_lights.dart`, the glow layer over the grade) and `LightingSteps`
(`lighting/presentation/lighting_steps.dart`); the pure rules are in `effects/domain/light_sources.dart` (`lightKindOf`,
`lightWordKind`, `skyBodyShown`, `stageGlow`, `keepsPool`, `rainbowGlow`).
- **Sources.** `TheaterImages.lights(DrawingRef)` gives a scene drawing's light sources (sealed `StageLightSource`:
  `PlateLight(SpriteBox box, LightWords)`, painted on the drawing, its box in 0..1 of the image; `LayerLight(FigureRef,
  LightWords, x, y, scale, facing)`, a stage set screen's light figure the flat image left out); `FigureImage.light`
  gives a figure's light words (`LightWords`, a typedef of `resources`' `LightTags` since review "Lighting & looks"
  F2, the one reading of the words in `drawings`, `stories` and `theater`: the first `light` word as `kind`, the `glow`
  words with `optional` and a colour hint; `lightWordsOf(tags)` is `LightTags.of`). What a kind does on stage
  (`lightKindOf`) stays the theater's rule.
  `StageTheaterImages` answers a stored flat image's lights through `StageSetCatalog.flatLights`, Play through's
  previews through the play-through's `lights`, a whole drawing's through `FigureCatalog.lights` and a figure's words
  through its description's tags. The stage reads them once before the show and loads the layers' sprites with the
  cast's.
- **Layers.** `BackdropComponent` draws an image backdrop's light layers over the drawing as canvas items stand, placed
  in the drawing's rectangle (`lightItems`); they pan and travel with their view, inside the grade.
- **Glows by default** (always; with the empty catalog's fallbacks until `useLooks`): every light source glows by its kind, the time, the
  weather and the mood look (`stageGlow`: the lighting spike's `glowFor` scaled by the look's `GlowScale`, the time's
  factor and the weather; a sun with its variant's glow and the weather's `sunGlow` (its glow alone: the stage draws no rays since the owner's decision of 2026-12-30), so no sun glows
  through snow and storm, looks spike K15): a box glow for a plate light, a mask glow (the cut-out's silhouette,
  mirrored with the figure; a lamp's, window's and moon's drawn once into pictures) for a layer or a canvas item; `rainbow` glows along its bands, `magic` (and the colour
  hint `changing`) as a `MagicGlow` cycling its colours; an `optional` light glows only after a glow step;
  `lightSources: off` silences every default glow. A cast figure with a light word glows behind its art in its turn
  layer (`FigureLightGlow`, the `behind` layer of the figure's `SpriteLight`, under the speaker's glow and the mouth layer).
- **Sky bodies by time** (`skyBodies: auto`; owner, 2026-12-31: "If we have figures recognized as stars in the sky,
  moon and sun, then by default they should be hidden if the time of day changes to one where they are notmally not
  visible."; before that: "the sun should not be visible at night even a drawn one"). One rule, `skyBodyShown`
  (`effects/domain/light_sources.dart`), for every drawn sun, moon and star: a plate light, a layer, a canvas item
  or a cast figure with that light word.
  - **Which time shows what.** A sun shows while the time's sun is up (`TimeLook.sunUp`): `day`, `dawn`, `sunrise`,
    `morning`, `noon`, `afternoon`, `goldenHour`, `sunset`. A moon and stars show except in full day
    (`TimeLook.fullDay`): `dawn`, `sunrise`, `goldenHour`, `sunset`, `blueHour`, `dusk`, `night`, `moonlitNight`. So
    at dawn, sunrise, golden hour and sunset both show (a moon is seen in a low sun's sky), in the blue hour and at
    dusk the sun is gone, and a room without a sky (`darkRoom`, `pitchBlack`) shows none. A test pins the two lists
    to the shipped times.
  - **How it hides.** A layer, a canvas item and a cast figure fade by their opacity (1.2 s, at once under reduced
    motion). One painted on the plate hides under a cover of sky: `PlateSkyCover`
    (`lighting/presentation/plate_sky_cover.dart`), mounted by the backdrop view over its drawing and under
    everything else (the drawn clouds too), inside the grade, at the light's box widened by `skyCoverMargin`
    (the soft edge lies in the widening; at the drawing's edge the cover ends hard). A view reads its drawing's
    pixels once for all its covers (`drawingPixels`), and a cover stands as the time has it the moment its picture
    is there, without a fade at a scene's start. The cover with its soft edges is baked into one image (144 pixels
    along its shorter side) the first time it shows; a frame draws that image with `hidden` as its opacity, without a
    blur. When that image can't be made or drawn (no drawing context just then: the web's renderer throws at once,
    a device's only when it draws), the frame blurs the cover anew instead, so the sun stays covered, and the next
    frame bakes again. Its picture is `skyPatch`
    (`lighting/domain/sky_patch.dart`): the drawing's colours from a ring around the box, continued across it; a
    ring step far from the ring's median colour (a ray, a neighbouring drawing) takes the median. The lights set the
    cover's `hidden` as they set a layer's opacity, so it fades the same way, and the body's glow goes with it. The
    port `LitBackdrop.skyCovers` hands the covers to the lights. The plate itself is not painted again (ADR-0015's
    paint-out needs the cut-out's mask and makes a new stored plate; the cover needs only the light's box, works for
    a whole drawing too and changes nothing stored). The trade-off: what crosses the box is covered with it (in the
    boats sample the upper part of a wind swirl beside the sun; a cloud in front of a sun would be), and strokes
    that reach far past the box stay. The cover is a fallback: the owner's goal (2026-12-31: "Our goal is to have
    everything as cutouts so that the problem never arrives. A sun should be recognized as scenery.") is that the
    scan cuts sky bodies and other scenery out as scenery, played as layers, so only pictures without such cut-outs
    need a cover (`TASKS.md`, "Sky bodies and scenery are cut out as scenery, so nothing has to be covered"). A box with no room around it gets no cover and
    stays as drawn.
  - **`asDrawn` keeps all,** under any time and any added light.
  - **Whether a body shows** is one question with one answer, `DrawnSource.shows` (at least half visible; a painted
    one by its cover): the key from a drawn sun or moon, the mild sun and `TheaterProbe.suns` all ask it, so a
    painted sun under its cover counts for none of them (review of the lighting code S4).
  - **A drawn moon lights a plain night** (owner, 2027-01-02). `night` and `dusk` have no key of their own; while a
    drawn moon glows (plate, layer, canvas item or cast figure; `StageLights._drawnMoon`) it is their key from its
    place, with a halo round it, by the time's `drawnMoon` values and the one rule `withDrawnMoon`
    (`effects/domain/light_rig.dart`). The picture, the figures, the cast shadows and a room's windows
    (`StageGrade.outsideKey`) read it. Its shadow leans clearly away from it (`moonShadowShape`). It comes and goes in 1.2 s; `lightOn` lays no pool from it.
  - **Sunshine and night exclude each other** (owner, 2026-12-31: "if we add sunshine to a scene we should hide moon
    and stars and vice versa"). While a light effect of the sun lasts (`light:sun` and its details, or a light whose
    source is a drawn sun) the drawn sun shows, at night too, with the glow of its day, and the drawn moon and stars,
    the stars a step added and the night's own hide. While one of the moon lasts (`light:moon` and its details, or a
    light on a drawn moon or star) the drawn moon and stars show, by day too, and the drawn sun hides. `light:star`
    and its details do the same, but only while the time shows stars: by day the effect shows none, so it takes no
    sun away (at sunset it does). The rule is `skyBodyShown`'s `claim` (`skyClaimOf`, `StageLights.claimSky`, kept in `SkyClaims`); the
    claim made last counts, and it ends with its effect and with the scene. Everything fades as with the time. A
    room without a sky shows none whatever is added. A change of time (a `LookStep`'s time, a `time:` state or a
    transition such as `transition:day-to-night`; "daylight" is the time `day`) claims nothing: the new time hides
    what it does not show, by the lists above. Every other light (lamp, candle, fire, window, torch, cool, magic,
    lightning, the plain `light`) claims nothing.
- **No added sky, except small stars of light** (plan [lights-quick-wins](../plans/m5-single-lights-quick-wins.md),
  2026-12-26; amended by the owner 2026-12-30). The stage adds no sun, moon or clouds of its own (the corner sky
  went): only drawn ones show, hide and glow by the time. A night whose picture shows no drawn stars gets a few faint
  stars of light ("The night's stars", below). A `corner` entry in a time's definition is accepted and unused
  (ADR-0026).
- **The time's light.** No beam: while the scene's `lightOn` role is on stage and the rig's key shines, the grade
  draws a spot on it (plan [light-sources-and-shapes](../plans/m5-lights-stage-4-light-sources-and-shapes.md): an
  ellipse 0.2 × 0.34 of the stage height on the figure and the floor, inner 0.55, strength 0.85, the key's colour;
  `StageLights.spotRx` …), following it; without a `lightOn` role the time adds none. The key (the sun by day, the
  moon at night; plan light-rig) places the cast shadows from its arc; the moon's key casts without a drawn moon.
- **Light sources by colour temperature** (plan light-sources-and-shapes, ADR-0030 amendment "Light sources and
  shapes"). `toolkit.json`'s `sources` (read into `LookCatalog.lightSources`, `LightSourceLook` in
  `effects/domain/light_source_look.dart`, `builtInLightSources` for the empty catalog) give each source its Kelvin and
  on-stage colour, radius (a share of the stage height), inner edge and flicker: a bare light 4500 K (neutral, no
  longer warm), candle 1900 K, fire 2000 K, lamp 2800 K, cool 5000 K, torch 6000 K (a spot), moon 4100 K, lightning,
  magic, star, window. A light's colour (`lightColourOf` in `light_tint.dart`): a tint word, a glow tag, `kelvin`,
  the source's Kelvin, the scene's tint rules (no warm default), the bare light's.
- **Practicals.** The picture's own lights are the rig's practicals (`StageGrade.lights`, stage fractions): each frame
  `StageLights` chooses (`choosePracticals`, `effects/domain/practical_choice.dart`) the steps' pools, the light
  effects' practicals (`LightingSteps.effectPracticals`), `lightOn`'s spot, the drawn lights and, in a room, the
  windows' patches; the strongest by their light over their area light the picture (`DetailBudget.practicals`: 6, 4, 3), the rest
  keep their halo and are named (`StageLights.haloOnly`, `litNames`). A drawn lamp, candle, fire, magic or other light
  that glows lifts its box to "as drawn" in the dark (strength one minus the ambient's luminance, its source's colour,
  reach and flicker). In the pass each takes its share of the dark (`practicalShare`, `light_share.dart`; `uDark` makes a point practical fade
  by `darkFade` in the dark).
- **Light effects as the rig** (`StageEffectPlayer._light`): `wash` lifts the ambient pair (`StageGrade.skyLift`,
  `groundLift`), `glow` is a practical at its source (with a `LightGlow` halo on a placed source), `pool` an ellipse
  on the floor under its target, `beam` a spot on its target (a torch's 0.17 × 0.26, hard edge 0.5; the
  `DirectedLight` drawn only with `beam: visible`), `patch` a window's light on the floor beside its source, `side`
  replaces the key while it lasts (`StageGrade.keyEffect`, its arc from `from`); `light:sun` and `light:moon` are the
  key itself (no body, rays or second glow); `light:lightning` flashes the ambient twice (`StageGrade.flash`);
  `light:star` plays the renderer `stars` under its own key (the night's stars, below; it no longer replaces the one
  light effect). A practical casts shadows over twice its radius; a
  `glow`'s halo follows its source. A lightning light flashes by its strength, within the audience's `maxFlash`. A
  step's pool lights as strongly as the stage is dark, so by day it takes no practical's place.
- **The key from a drawn sun or moon.** The larger drawn sun (by day) or moon (at night), a plate area, a layer, a
  canvas item or a cast figure, sets the key's arc (`StageGrade.drawnArc`, `arcOfPlace` in the picture); on a change
  of time's way (`SceneLookLayer.journeying`) the key follows the time and a sun or moon layer travels along the arc
  (`placeOfArc`), standing at its drawn place again at the next scene; one painted on the plate only dims. A drawn
  rainbow lights only itself and reports itself (`StageLights.drawnRainbow`).
- **Drawn windows** (owner, 2026-12-31: "windows can be considered a light source too, by default the should have a
  mild glow and light shining out of them based on thr time of day. And stronger variants avsilable if the writer
  calls for it"; no plan). The rule is `windowLook` (`effects/domain/window_light.dart`, pure): from the time, whether
  the scene is a room (`StageGrade.indoors`), whether a moon shines and what a story asked, it gives a window's glow
  factor, whether the glow is the cold light from outside, how much light it casts around itself (`spill`) and the
  patch it lays in a room. `WindowLights` (`lighting/presentation/window_lights.dart`, held as `StageLights.windows`)
  applies it to every drawn source of kind `window` and is the one owner of their light: the glow (`glowOf`), the
  practicals and patches (`practicals`), what a story asks (`ask`, `end`) and every shaft, the room's own and the
  asked ones (`ownShafts`, `askedShafts`), which it draws in `LightingSteps`' layer, where the steps' beams lie:
  - **By itself, a house** (not a room): under a dark sky (`darkSky`: blue hour, dusk 0.7; night 1) a warm glow
    (`windowGlow`: a window's glow as at night, by the mood, the look's glow scale and the weather) and, for the
    biggest three windows (`WindowLights.maxLit`), a practical around and a little below the window
    (`window#n`, 0.2 to 0.3 of what the dark lacks), which takes part in the choice of practicals by the detail
    level (ADR-0037). By day and at the neutral time nothing.
  - **By itself, a room:** by day the patch of the key's light on the floor beside each window (every window, as
    before), and no glow; under a dark sky a cold glow (`coldWindowColour`; 0.6, under a shining moon 0.8 in the moon's colour), and
    the moon's patch as before.
  - **A room's shafts, by themselves** (owner, 2026-12-31: "when inside and light shines in from the window, we
    always want to see the beam"): every room window that lays a patch (by day, under a moon, or as a `light:window`
    asks) also shows a shaft from the window down to its patch, with no story step: the two biggest windows
    (`WindowLights.maxShafts`), by the same per-window rule as the patches, each with its patch's strength (0 to
    0.7) and `shaftColour`, or an asked window light's tint. One `DirectedLight` per window at
    `LightStrength.normal` times `windowShaftGain` (`lighting/domain/window_shaft.dart`: 0.6 + 0.6 × the patch, at
    most `maxWindowShaftGain` 0.8, so always softer than an asked `sunbeam` or `moonbeam` at full), following its
    window as the picture pans, its patch's strength (eased over `WindowLights.shaftSeconds`, 1.2 s) and colour as
    the time changes; a new one fades in (at once when a scene begins), one no longer wanted fades out.
    The daylight's shaft colour leans toward a pale gold (`daylightShaftOf`, seven tenths of the way to
    `daylightShaftColour`) so it shows on white paper; under a moon it is the moon's colour. Windows a `light:window`
    draws its own shafts from have none of these and count toward the two. No shaft where no light comes in: a
    moonless night (its faint cold glow lays no patch), a dark room or pitch black, `lightSources: off`, the rig "as
    drawn", a window a glow step switched off, outdoors. Unlike an asked shaft they cast no shadow of their own (the
    room's cast shadows stay as they were); like it they keep still under reduced motion (no sway) and play at every
    detail level (ADR-0037).
  - **Every beam from a window is as wide as the window** (owner, 2026-12-31: "yes, full window width without the
    dot"): `windowShaftLanding` also gives the width it leaves the window at (the window's, at most
    `maxWindowShaftWidth`, 0.45 of the stage's height, about its patch's width), and the room's shafts
    and an asked `light:window` shaft pass it as `DirectedLight.originWidth`. With it a `DirectedLight` is a band
    across the beam, that wide at the origin and the cone's width at the far end when that is wider, blurred like
    the cone; its alpha follows `bandAlphas` (0.06, 0.4, 0.3, 0.12 of its strength at 0, 0.2, 0.6 and 1 of its
    length: faint at the window, so the drawing stays clear, and nowhere brighter than the cone at the same
    distance), thinned when the band is wider than twice the cone's far width; it draws no spot at its origin. A
    `DirectedLight` without `originWidth` (spotlights, torches, every other beam) paints exactly as before.
  - **A time without a sky** (dark room, pitch black) keeps what it had: a window glows unless the scan marked it
    `optional`.
  - **`optional` no longer keeps a window dark** where the time has a sky: the scan marks nearly every window so.
    `lightSources: off`, the rig "as drawn" and a glow step with strength off keep it dark (and without light
    around it); a window whose glow colour is `changing` keeps the magic glow of an ordinary light; a glow step lights it by
    day as before.
  - **Asked for** (`light:window`; the player's `_windowLight` passes the strength, the colour,
    the edge and the target on to `WindowLights.ask`; the step asked last counts): on a picture with drawn windows, without a `shape` and not on a role or a point, the
    windows give light at any time of day: faint, mild or bright by the step's strength (under 0.35, from 0.8;
    `askedWindowLight`), warm from a house, as light coming in for a room (a patch even at night, cold under a dark
    sky), in a tint when named. A light aimed at a role without a visible beam plays on the role, as before. With `beam: visible` a `DirectedLight` falls from each of the two biggest windows
    (from the one the step's source names) to the floor beside it, or onto the step's target
    (`windowShaftLanding`, the one place rule the room's own shafts use too);
    it follows its window and its target each frame (a pan, a walking role). A step whose source names one window
    (`lightsource:window 2`) lights only that one; a window a glow step switched off gets neither light nor shaft.
    The definition's details are presets: `sunbeam` (visible, golden), `moonbeam` (visible, silver), `moonlight`
    (silver), `shaft`, and `sonnenstrahl`, `mondstrahl`, `mondlicht`, `lichtstrahl`; `faint` and `bright` are the
    resolver's strength words. With a shape, on a role or point, or in a picture without drawn windows the light
    plays as any other light. Reduced motion keeps all of it (the shaft loses its sway).
  - **Limit:** the scan marks whole figures, so a house tagged `window` glows as one box; windows as parts are a
    follow-up (`TASKS.md`, with the cut-out goal).
- **The night's stars** (owner, 2026-12-30: "The small light glwoing stars may be added though if no stars exist.";
  no plan). Points of light, rendered, no paper sprites: `StarSky` (`effects/domain/star_sky.dart`: how many, the
  glow `StarShine`, whether they light the scene, a brightness level, a colour) drawn by `StarLights`
  (`effects/presentation/star_lights.dart`: a seeded scatter in the picture's upper three tenths, 0.35 for a sky full
  of stars, since the stage knows no sky area of a picture; one `drawRawAtlas` call from a sprite painted once; above
  the grade like the glows). `NightStars` (`lighting/presentation/night_stars.dart`, held as
  `StageLights.stars`) decides each frame which sky stands:
  - **By itself** (`defaultStarSky`): when the time has a dark sky (`darkSky`: a night, or blue hour and dusk, whose
    sun is down; never the neutral time or a dark room) and the picture shows no drawn stars
    (`NightStars.drawn`: a plate light, layer or canvas item of the view or a cast figure on stage of kind
    `star`, an `optional` one too), about 12 faint stars that give no light. The weather's star factor
    (`AirLook.stars`) scales their number (a clear night 19, clouds 4, rain and storm none), the time's `stars` value
    their brightness (dusk 0.8). None in a room, with `lightSources: off` or `skyBodies: asDrawn`.
  - **Asked for** (`askedStarSky`; a `light:star` step or a scene's `stars` variant; the step asked last wins over the variant, being the later, named wish): three
    settings, each by itself: `stars` few, some, many (12, 30, 80; without it the step's strength picks: under 0.45
    few, from 0.8 many), `shine` faint, twinkling, shining, and `starlight` yes or no (a cold, faint lift of the
    ambient through `NightStars.starlight`, which `LightingSteps` multiplies into the grade's lifts, at most 0.3).
    The presets are the definition's details: `faint`, `twinkling`, `starry` (many, twinkling) and `shining` (many,
    shining, starlight yes), with German words beside them; a number named beside a preset holds ("a few shining
    stars"). No alias of the stars holds a time's word: "starry night" turns the scene to night, which brings its own stars. A tint word or the step's colour colours them. They
    play beside drawn stars and with the light sources off, at night only (`skyBodyShown`), dimmed by the weather's
    and the time's star factors.
  - **Where they stand.** `starRegion(sky)` (`star_sky.dart`) is the one place that says where in the picture
    stars may stand: today the upper part over the whole width (`StarSky.skyShare`), later a picture's own sky zone
    (its `zone` parameter; scans find none yet). Inside it both kinds keep clear of what is drawn in the sky
    (owner, 2026-12-30): the view's drawn lights (a sun, a moon, drawn stars, a lamp, a rainbow; on the plate, as a
    layer or a canvas item; not one the time or an added light hides, such as a sun at night, whose sky is free for
    stars, nor scenery only a glow step lights) and its drawn clouds (the port `LitBackdrop.cloudBoxes`), each box with a margin
    (`starClearance`: 15 % of its longer side, 24 to 64 stage units). A star that finds no free place in 24 tries
    is left out: fewer stars, never one on a drawing. Each star draws its places from its own seed, so another
    view's picture, or a sky body the time shows or hides, moves only the stars that have to move (placed once the
    view stands on the stage); what moves afterwards (a drifting cloud, a sun on its way in a change of time, which
    counts at its drawn place) hides the stars it passes. Plain scenery painted on the plate (a tower, hills) is not known to the stage
    and waits for the sky zone.
  - They stand behind the figures (a star inside a figure's box is not drawn) and off a canvas picture's items; one
    sky fades out while the next fades in (1.5 s, its starlight with it; a cut takes the old sky along at once), and none of the night's own while the view is detached (a travel's strip). Reduced motion: no twinkle, no fade. The detail level (ADR-0037)
    scales their number by its particle factor (1, 0.6, 0.35) and drops the halos at `minimal`.
- **Rooms.** `TheaterImages.setting(drawing)` (`lighting`'s port `StageSettingReader`; `StageLighting` reads it before the show and decides the room in `begin`) gives a drawing's setting words (`StageTheaterImages`: a whole drawing's own
  description's setting, or none; a stage set's flat image or preview the setting the caller passes: the story's one
  stage set's, the played stage set's); a scene whose
  setting names a room (`isIndoors`, `toolkit.json` `indoorWords`) plays with `StageGrade.indoors`: no key, no edge
  glow, the ambient at 85 %, each drawn window a patch in the key's colour; a `lightOn` role keeps the time's spot
  (both from the time's own key). `darkRoom` and `pitchBlack` are rooms by
  themselves and keep their rig.
- **Pitch black.** The time's `dark` block (`TimeLook.dark`, `DarkLook`; the dark room's holds the neutral values)
  shortens point practicals (`reach` 0.7, applied in `StageGrade.practicals`; spots keep their size), steepens their
  fade (`practicalFalloff` 4, `uDark`) and gives each figure a contour glow: `StageLights` sets the figure's `SpriteLight.contourGlow`
  to `contourGlowOf(0.2, L)` (0.32 for the speaker), L being the practicals' level at the figure (`lightLevelAt`), and
  `ContourGlows` (`lighting/presentation/contour_glows.dart`, above the grade) draws each figure's
  `ContourGlow`, baked by its `SpriteLight` at the first draw per scale and released with the figure (`effects/presentation/contour_glow.dart`: the mask blurred, thinned inside, a quarter of its size at
  `full`, an eighth below) once per frame with `BlendMode.plus` in the glow colour, along the art's own axes (its turn,
  tilt and mirror). A child's story plays pitch black
  as a strong night (`LookCatalog.timeForAudience`).
- **One look.** A story's `style` (paper or crayon) changes nothing on the stage: the light since plan
  lights-quick-wins, the weather since plan weather-renderers, the particles and the focus marker since plan
  effect-looks.
- **The weather renderers** (plan [weather-renderers](../plans/m5-lights-stage-5-weather-renderers.md), ADR-0036,
  ADR-0037): the weather is light, not paper. `WeatherAtlas` (`weather/presentation/weather_atlas.dart`) draws its
  white sprites (a streak, discs, a four-point glint, a pellet, splash frames, a fog disc) into one 384 × 128 image
  before the show (`StageEffects.load()` from `TheaterGame.onLoad`) and keeps the rainbow's colour ramps (warmed for
  every catalog rainbow in `useLooks`). `LitParticles` (`lit_particles.dart`) draws rain (three depths, the far one in
  `StageEffects.back` inside the grade, splashes and glints at `full`), hail (pellets that bounce once), snow (soft
  discs that sway, sparkles in the key's colour), sparks (the toolkit's `spark`, `sparks`, `impact:sparks`, fire's; white to red,
  added light), sparkles and fog's three drifts with one `drawRawAtlas` per depth, coloured by `ParticleLight` (the
  rig's sky and key, lightning's flash) through the atlas colours, its blend (plus or over) on the paint,
  never a colour filter and never an advanced blend (a screen through `drawRawAtlas` drew nothing on the
  Android emulator's Impeller, so the recipes' screen draws as plus); counts from `LitRecipes` (`weather/domain/weather_recipes.dart`) × the level's particle
  factor within the caps. The weather's clouds draw nothing (a family's drawn clouds react, below): `StageGrade.cloudBand` darkens the sky's top (`CloudLook.skyBand`);
  the fog part is the grade's veil (`StageGrade.effectFog`) plus the drifts. `ThunderFlash` bakes the forked bolt
  (`buildBolt`, `weather/domain/bolt.dart`) once into two half-size images and draws them added at each stroke's
  brightness (`strokesOf`); its flash lights the stage through the grade (`StageGrade.boltFlash`), bolts at least
  2.5 s apart. `LightBow` (`weather/presentation/light_bow.dart`, the rules in `weather/domain/light_bow.dart`) draws the rainbow's ramp
  along its arc with `drawVertices` (multiply and screen strips, the shimmer and the bloom as vertex colours, glints
  from the atlas); `SceneLookLayer` mounts it for `weather:rainbow` and, fainter, by itself when rain ends under a low
  sun (`afterRainBow`), or raises a drawn rainbow's glow instead (`StageLights.drawnRainbow`, `rainbowBoost`). A
  burst's light (`LightingSteps.burstLight`) is a practical for 0.4 s. The probe reports `weather` (rain, the most the
  rain's fields keep alive at the detail level (`rainTarget`, which a device test waits for a share of), snow, hail,
  sparks, fog, cloud band, flash, bolt) and the rainbow in `look`.
- **The drawn clouds** (plan [drawn-clouds](../plans/m5-lights-stage-6-drawn-clouds.md)): the clouds a family drew
  react to the weather. `TheaterImages.clouds(DrawingRef)` (`StageCloudReader`, `scene_look/domain/stage_cloud.dart`)
  gives a scene drawing's clouds, sealed `StageCloud`: `PlateCloud(SpriteBox)`, painted on the plate (`stories`'
  `PlateScreenCloud` through `StageSetCatalog.flatClouds`, a whole drawing's through `FigureCatalog.clouds`), and
  `LayerCloud(FigureRef, x, y, scale, facing)`, a screen's fixed silent figure whose kind words name a cloud
  (`resources`' `SkyTags`), which the flat image left out; `FigureImage.sky` marks a figure the script places that is
  a cloud. `DrawnClouds` (`scene_look/presentation/drawn_clouds.dart`), one per backdrop view between the drawing and
  the canvas items, inside the grade (a lightning flash and the rig light it), clipped to the picture: a layer moves
  along the wind at the weather's drift and wraps at the picture's edge, and darkens through `ColorFilter.mode(#3A4254,
  srcATop)` on its sprite (never a colour matrix, the paint stays source-over); a plate cloud stays and darkens through
  a soft ellipse multiplied over its box (a radial gradient). The values: `weathers.json`'s `cloudDark` and
  `cloudDrift` (cloudy 0.2/6, rainy 0.3/10, snowy 0.15/6, stormy 0.62/60 units a second) while the scene's weather
  streams play, a step's by its renderer and variant (`cloudHoldOfStep`: clouds, rain, hail and snow take their
  weather's, a downpour darkens 0.4, a wind drifts 30, a storm's wind (strength ≥ 0.9) 60), the largest of each in
  the wind look's direction (`CloudWeather.of`; the scene weather's only while its own streams play, not a step's);
  they ease over 1.5 s (the drift 1 s), and a view built while the weather holds (a pan or travel in a storm) starts
  where it stands. With "Weather looks: off" the clouds drift but don't darken, a step's darkening included; a canvas
  item that is a cloud and a light stays where it is drawn, with its glow; a scene with `SkyBodies.asDrawn` and reduced motion keep them still (reduced motion
  darkens at once). The probe reports `clouds` (origin, box, darkening and the most, how far it moved).
- **The speaker's light** (Decision 8; always, looks or not): the grade's shade darkens the stage outside a soft
  ellipse around the speaker (spotlight 0.25 + 0.4 · 0.6, glow 0.1 + 0.25 · 0.6, the motion cues none) or evenly for
  the narrator (0.1 + 0.15 · 0.6, with the vignette); the other figures darken with the stage and light sources
  outside the ellipse with it (`shadedGlow`). A focus spotlight wins over it. When nothing else is graded the shade
  is not a shader layer but a dark overlay (plain rectangles and the ellipse's edge, an image drawn once per
  softness), and a light glow's halo and core are images drawn once per colour, then only faded: a full-stage shader
  layer and per-frame gradients made every line several times slower under software rendering (the emulators).
- **The steps** (`LightingSteps`, each takes no time): `glow` lights, dims or puts out its target (a role's magic glow
  in its colour, a light source by kind and index, a scenery figure, a point) until a lighting end, a new glow on it
  or the scene's end; `focus` marks its target for the next line (one at a time: glow, shimmer, pointer, or a
  spotlight darkening around it), ending when that line is cleared; `light` (one at a time) shines from a target onto
  a target with a pool where it lands, following it; `particles` plays the built-in magic, impact and smoke or custom
  ones (`customLitLook`: a toolkit preset or the step's values, a figure's cut-out as the particle, preloaded with
  the cast), all from the stage's shared `ParticleBudget`; `wash` lays one colour wash over its region; `LightingEnd`
  ends a kind (or all) on a target (or all). A new scene ends them all. Reduced motion plays the still versions.
- **Wiring.** `StageLighting` (`lighting/presentation/stage_lighting.dart`, review F6) builds `StageLights` and
  `LightingSteps`, reads the scene drawings' light sources before the show (each once; a failing read gives none) and
  gives the light layers' figures to load, keeps each figure's light words, gives a backdrop's light layers and passes
  the catalog and reduced motion on; `TheaterGame` holds one and mounts its two components.
- **Shadows** (plan [shadows](../plans/m4-single-shadows.md), ADR-0030 amendment "Shadows"). `StageShadows`
  (`lighting/presentation/stage_shadows.dart`), built and held by `StageLighting`, mounted by `TheaterGame` in the grade
  after the effects' back layer and before the figures (priority −1, so under them and darkened with the stage). Each
  frame it reads the lights (`StageLighting.castLights()`: the rig's key from `StageLights` (`CastLightKind.key`, its
  arc and strength; plan light-rig), at night the drawn sources that keep a pool and glowing cast figures as point lights, the mild sun; from
  `LightingSteps` a light step's beam, the light effects' beams and their placed sources) and gives every figure on
  stage its shadow by the pure rule `castShadowOf` (`effects/domain/cast_shadow.dart`, all numbers in `ShadowTuning`):
  the strongest light that reaches the foot casts a real shadow (mirrored below the foot line, squashed, sheared away
  from the light, longer the lower the light; a beam only inside its lit ellipse; alpha and blur by the light's
  strength there); the key's shadow leans away from its side by the arc (`keyShadowShape`: straight under the feet,
  a contact shadow, at noon; longer the lower the key; none in dull weather, soft in snow); a `light:sun` effect
  turns the key; without a rig, a drawn sun gives a mild contact shadow; else none. A sky body or a
  light figure that isn't optional casts none; a figure in the air fades its shadow; a figure seen from above gets an
  offset drop shadow. `shadow:cast` and `shadow:none` force or suppress it per role or for all. Looming shadows
  (`LoomingShadow` in `effects/presentation/shadow_shapes.dart`: grows in 1.2 s, sways, fades in 0.8 s) stand off
  stage at the step's point, else on the side the role first enters from in the scene (`StageShadows.enterSideOf`),
  else in the middle, away from the strongest placed light, and follow the role once it is on stage; at most two (a
  third ends the oldest). Passing shadows (`PassingShadow`: bird, wings, cloud, blob, paper-cut paths; a bird and wings
  flap) cross from the step's side at a height in the step's time (default 2.5 s). Reduced motion: no growth, sway or
  flap; a passing shadow fades in and out in the middle. A new scene clears them (`StageShadows.endScene`).
  Silhouettes are baked once (see "Image lifecycle"). **In the ambient's colour** (plan
  [lit-figures-and-shadows](../plans/m5-lights-stage-3-lit-figures-and-shadows.md), Decision 2; ADR-0036): a key's
  shadow and the mild one multiply what lies under them by `shadowTintAt(rig, x, y)` at the feet (per channel the
  ambient ÷ (ambient + key × side falloff), as the grade adds them), so under the grade they remove the key and
  leave the ambient (blue at sunset, never grey or black); the drawn alpha is the shadow's alpha ÷ how much the tint
  darkens (at least 0.02), capped at 1, so a shadow darkens as before but never past the ambient and fades with a
  faint key. The multiply is drawn as `BlendMode.modulate` of the silhouette turned around (white, its alpha
  `1 − m`, baked at the first tinted draw) through a `dstOver` blend filter of `ShadowSilhouette.tintColour` (what a
  full silhouette keeps of each channel), so the factor is `1 − alpha·m·(1 − tint)`, white where it is empty: a
  multiply blend reads the destination back, which cost about 1 to 1.5 ms raster p90 per shadow case on the iPad
  simulator (see [effects](../evaluations/effects.md), "Detail levels"); modulate is the GPU's fixed-function blend.
  **Never a colour matrix with a blend mode on an image** (fix lit-figure-blends, 2026-12-27): Impeller draws an
  image through a matrix colour filter on a fast path (`ColorFilterAtlasContents`) that takes its pipeline from the
  pass alone and drops the paint's blend mode, so the draw is source-over; a Porter-Duff blend filter (up to
  `modulate`) keeps it. Software rendering (`flutter test`) blends either as asked, so unit tests guard the paints
  (`test/features/theater/effects/image_draw_recorder.dart`) and `shadows_test` measures the device screenshot. A lamp's or a beam's shadow stays
  black (the pool lights around it). The detail level decides the bake size and the ovals (see "Detail levels").
  For tests: `TheaterGame.shadows` (`shadows`, `looming`, `passing`, `silhouettes`, `ovals`, `paintOf`).
- **The figure's light** (plan [lit-figures-and-shadows](../plans/m5-lights-stage-3-lit-figures-and-shadows.md),
  ADR-0036 option 3; the lights round, 4.1). A cut-out figure in a key with real shadows gets a lit edge on the key's
  side (5 stage units, the key's colour at 45 %), is 12 % brighter on the lit half and, at full detail, 22 % darker on
  the far half; the edge moves round the figure as the sun travels. `FigureLighting`
  (`lighting/presentation/figure_lighting.dart`, built by `StageLighting`, mounted by `TheaterGame`) sets each
  figure's `SpriteLight.key` (`FigureLight(arc, colour, strength)`, `figureLightOf(rig)` in
  `effects/domain/figure_light.dart`: the key's shining ÷ 0.3, at most 1; none in dull weather, snow, at night
  without a moon, for a sky body or a light figure glowing by itself), `detail` and `nightLift` every frame.
  The figure's `SpriteLight` draws its light map in its `over` layer (`SpriteLightMap`, `effects/presentation/sprite_light_map.dart`: baked once per
  level at the first lit draw: three grey weight tiles side by side, lit from the left, from the right and from
  above, each with the sprite's alpha) over its art and mouth in the turn layer: each tile the key weighs
  (`lightMapWeights(arc)`, `max(cos, 0)`, `max(−cos, 0)`, `sin`; at most two) once with `BlendMode.plus` through a
  `modulate` blend filter in the key's colour times that weight (`litPasses`; a mirrored sprite swaps the left and
  the right tile), and at full the lit side's tile once more through a matrix drawn source-over (`farPass`: black,
  the ramp turned around). Grey tiles because a blend filter can't move one channel into another and a matrix with
  `plus` is drawn source-over on Impeller (see the shadows above). No layer and no shader per figure. **The night lift:** from blue hour on (darkness 0.40 to 0.50, eased) figures are drawn up to 8 % brighter
  than the backdrop (`nightLiftOf`), a colour scale on the art's and the mouth's paint. Figures painted on the plate
  are part of the picture: the grade lights them.
- **Detail levels** (plan [lit-figures-and-shadows](../plans/m5-lights-stage-3-lit-figures-and-shadows.md),
  [ADR-0037](../architecture/adr/0037-stage-detail-by-measured-speed.md)). The stage plays at `full`, `lean` or
  `minimal` (`StageDetail`, `effects/domain/stage_detail.dart`); `DetailBudget.of(level)` is the one table: shadow
  bakes 1, 0.5, ovals; silhouettes unlimited, 4, 0 (the figures furthest from the casting light get a soft oval under
  the feet, one shared baked oval); the figures' light edge and halves, edge only (a quarter-size map without ramps),
  none; particle factor 1, 0.6, 0.35, glints and splashes on, off, off, blurred glows on, on, off and practicals 6,
  4, 3 (read by plans light-sources-and-shapes and weather-renderers; `StageEffects.detail`). The meter
  (`StagePace`, `stage/presentation/stage_pace.dart`, owned by `TheaterScreen` while a show plays) reads the engine's
  frame timings (`SchedulerBinding.addTimingsCallback`) in windows of 120 frames against the display's frame
  (`View.display.refreshRate`, 60 Hz when unknown): a window whose raster p90 is above 0.9 of a frame asks for one level
  down (`nextDetail`), applied at the next scene change or at the end of a window while nothing one-shot runs
  (`TheaterGame.calmForDetail`: no opening, change, pan or travel, no sparkle burst); never up within a show. The level
  is a device preference (`StagePreferences.detail`: `theater.stage.detail`, `.version`, `.goodShows`), written after
  a show that measured at least one window; the next show starts there (`startDetail`): one level up after three good
  shows in a row (every window under 0.6 of a frame) or once for a new app version (`stageAppVersion`, kept equal to
  `pubspec.yaml` by a test). A first show starts at `full`. `TheaterScreen.detail` pins a level (tests, the labs); no
  family-facing setting. `TheaterGame.detail` hands the budget to `StageLighting` (shadows, figures) and
  `StageEffects`. Tests and `flutter test` have no frame timings: the level stays where it starts.
- **For tests.** `TheaterGame.lights` and `lightingSteps`, `TheaterGame.openingMask`; `TheaterProbe.detail` (the
  level), `TheaterProbe.figureLights` (each lit figure's side, strength and whether its light map is baked),
  `TheaterProbe.shadows` (each casting role and whether its shadow is an oval); `TheaterProbe.lighting`
  (sources, whether the time's spot lights a role, shade, focus, light, wash, particles), `TheaterProbe.rig` (the rig
  shown), `TheaterProbe.practicals` (the practicals drawn, their names and the halo-only ones),
  `TheaterProbe.contourGlows` (each glowing figure's strength), `TheaterProbe.figureHeights` (each figure's height as
  a share of the stage height, its size factor included; plan figure-balancing) and `TheaterProbe.suns` (`StageLights.suns`: origin `plate`, `layer` or `figure`, box, `repeated` when a
  second copy stands over more than half of it). `TheaterGame.maxFrameStep` and `played` (`StageClock`, fix
  lights-stage-device-tests): a device test may cap the stage time one frame plays (CI's software-rendered emulators
  stall for up to 13 s a frame, which steps over a spark or a shadow's side during a change of time), so a slow device
  plays the show in slow motion, and waits by the show's time; unset (the app), a frame plays the time it took.
  The developer player plays v5 stories with their steps and runs the lights'
  benchmark on the built stage (`--dart-define=STORY_PLAYER_LIGHTS_BENCH=1`, `tool/story_player/lights_bench.dart`).

## Speaker cues
While a line plays, the stage shows who speaks (plan [speaker-cues](../plans/m2.5-figure-model-library-1-speaker-cues.md)). The runner puts the
speaking role into `Caption.role` (null for the narrator); `TheaterGame.showCaption` starts the cue, `clearCaption`
ends it (it fades out over 200 ms; the cue layer then rests at angle 0, scale 1, no offset). All cues run on the game
clock in `FigureComponent.update`, independent of the step effects, so they compose with any gesture or move of a
`together` group. Styles (`SpeakerCueStyle`, app setting `theater.cue`, default `glow`):
- *glow:* the art's silhouette, widened, blurred and tinted warm gold `#FFC94D`, drawn twice behind the art inside
  the turn layer: a soft halo reaching 7 % of the art height (`FigureComponent.glowReach`) and a tight rim at a third
  of that; alpha pulses 0.7 ↔ 1.0 at 1.2 Hz (owner's phone check 2026-12-14: the 3 % halo was barely visible).
- *wiggle:* the cue layer rocks ±3° about the foot point at 2.5 Hz.
- *spotlight:* the stage darkens outside a soft ellipse around the speaker (the grade's shade, 0.49 at normal
  strength, eased over 350 ms; plan lights-and-toolkit, Decision 8), every other figure with it, also one entering
  during the line; the glow cue darkens it a little (0.25), the narrator evenly (see "Lights").
- *breathe:* the cue layer's scale pulses 1.0 ↔ 1.04 at 1.2 Hz about the foot point.
- *hop:* one hop of 4 % of the stage height over 300 ms when the line starts.
- *none:* nothing.

The narrator gets `StageVignette` (edges darkened up to 25 % alpha, pulsing at 0.6 Hz, above the roles and below the
cover of a scene change) for glow and spotlight and nothing for the moving styles. A role that is not on stage gets no cue; a speaker
entering during its own line gets it (and its spotlight) when it appears, a hop only once it has arrived; a speaker
leaving mid-line ends the cue (the stage brightens again); a figure removed mid-cue is reset at once. When the platform
asks for reduced motion (`MediaQuery.disableAnimationsOf`), wiggle, breathe and hop show as glow.

### Talking
While a role's line plays its figure also talks (plan [mouths](../plans/m4-one-tap-story-6-mouths.md)):
`TheaterGame` calls `FigureComponent.startTalking(cueMoves:)` beside `startCue` and `stopTalking()` beside `endCue`
(also for figures leaving with the old view), so it lasts exactly as long as the line, a recorded clip included. A
sprite with a mouth (`FigureImage.mouth`, a `SpriteBox` in 0..1 of the sprite, filled by `StageTheaterImages` from the
figure's description, which the parts request fills) gets a mouth layer: the mouth's slice of the sprite drawn over the
art at the same place (invisible while closed), stretched down from its top edge (scale y 1.0 to 1.35,
`FigureComponent.mouthOpenMax`) by turns open and nearly closed about five times a second with a little randomness, and
closed at once when the line ends. A figure without a mouth (none found, a placeholder) wobbles ±3° about its feet at
3 Hz on the talk layer, fading in and out over 200 ms, unless the shown cue already moves it
(`SpeakerCueStyle.moves`: wiggle, breathe, hop). The narrator moves nobody; under reduced motion neither the mouth nor
the wobble moves (the reduced-motion setter also closes a mouth mid-line). The probe's `talkOf(role)` reports
`hasMouth`, `talking`, the `TalkMotion` (mouth, wobble, null) and `mouthOpen`.

### Captions
Plan [design-settings-theater](../plans/m5-themes-design-13-design-settings-theater.md) (revision 3; the owner,
2026-12-26: captions "should not hide too much of the scene" and be "in the style of the ui theme"). The rules are
pure Dart in `captions/domain/caption_rules.dart`; `CaptionOverlay` (`captions/presentation/caption_overlay.dart`) measures
the text and lays it out; the [stage's dress](../architecture/adr/0043-the-stage-is-dressed-through-a-port.md) draws
the plate, the bubble and the letters.

- **Settings** (`StagePreferences`, reads never fail; the constructor's values override them): the style
  (`CaptionStyle`, `theater.caption`: `band`, the subtitle, or `bubble`), the font (`theater.captionFont`: none is
  "As the look", else the family of one of the dress's caption fonts, in the app the bundled reading fonts; a stored
  family the dress doesn't offer reads as "As the look") and the background (`CaptionBackground`,
  `theater.captionBackground`: `soft`, the default, `solid`, `textOnly`). With the system's high contrast the
  background is `solid`.
- **Size.** A unit is 5 % of the stage's height; the system's text size counts up to 1.3 times. A subtitle is as wide
  as its text, at most 20 units of text wide and two lines high; a bubble at most 14 units wide (less 1.4 units of
  padding) and three lines high. The width is the narrowest that keeps the line count.
- **Pages.** No text is cut: a line that needs more lines is shown in pages (`captionPages`: split at a sentence's
  end where one lies in the later part of what fits, else at a clause mark, else between words; a word that doesn't
  fit by itself is split between letters; where not even one letter fits, the rest is one page). A subtitle leaves
  out a speaker's name that alone fills its two lines (a cast name may be long). The pages share the line's expected length (`Caption.length`: a recording's
  played length, which the runner resolves before it shows the caption, else the estimated speaking time) by their
  letters (`pageTimes`) and turn a little early (the pages take 85 % of the length, `CaptionOverlay.pageLead`), so a
  page is up as its words are spoken; without a length the first page stays. A role's name stands underlined before every page; the narrator has none.
- **Tone** (`captionToneFor`): the scene's light decides between a paper-coloured caption with dark letters (day,
  dusk) and a dark one with light letters (night, a dark room, pitch black); read once per line, so a caption doesn't
  flip while it is read.
- **Background.** `soft`: the plate or the bubble's fill is 60 % opaque (bright) or 70 % (dark), the letters fully
  opaque with a halo in the plate's colour; `solid`: 94 %; `textOnly`: no plate and no fill, the letters carry an
  opaque outline in the plate's colour (a bubble keeps its line and tail). What lies on the black frame hides nothing
  and is drawn solid; a plate across the picture's edge is drawn in two parts.
- **The subtitle's place** (`subtitleTop`): it hangs in the black frame under the picture (0.4 units below it) where
  the frame down to the screen's safe edge is high enough, else it lies on the picture, 0.4 units above that edge;
  centred on the stage.
- **The bubble's place** (`bubblePlace`: of five places around the speaker, above first, the one that hides least of
  the figures on stage, their heads counting three times, and was moved least to stay on the stage) stays for a page unless the speaker moves more than the bubble is wide
  (`bubbleKeepsSpot`); the tail ends at the speaker's mouth (`tailTip`; without a mouth a fifth down its box). The
  narrator, an off-stage speaker and a speaker that just left get the subtitle.
- **The stage's facts** (gathered by `CaptionStage`, `stage/presentation/caption_stage.dart`): `TheaterGame` gives the overlay the line they belong
  to, the tone, the stage opening, the figures' boxes and the speaker's box and mouth point as one listenable
  (`CaptionFacts`), written after the frame like `speakerHead` (`AfterBuildWriter`), so no listener is notified
  during a build. The overlay shows nothing until the facts of its line are there, so a bubble never shows as a
  subtitle for a frame. `TheaterProbe.captionLayout` reports what was laid out (the plate's rectangle, lines, page and
  pages, tone, fill, the bubble's place and tail tip).
- **Checks:** the rules in `test/features/theater/captions/caption_rules_test.dart`, the layout in the plain dress in
  `caption_overlay_test.dart`, the app's dress with the bundled fonts (fit in every preset, tone, background and
  size; a 47-letter subtitle hides at most 8 % of a phone's stage and the longest page 11 %; contrast at least 4.5 : 1
  over black and white, "Text only" letters against their outline at least 13 : 1) in `test/app/stage_dress_test.dart`,
  goldens over made-up scenes in `test/features/themes/screens/settings_theater_golden_test.dart`.
- **The part.** The captions are the part `captions` below `stage` since 2026-12-31 ([Structure (level 2)](#structure-level-2)):
  the rules, the overlay, the facts' type and the dress port. `CaptionStage` stays in `stage`, because it reads the
  figures; it hands the overlay plain values.

`StageSettingsScreen` ("Stage" in the settings hub, behind the parent gate, in the parents' area's look: `PaperScreen`
in `ParentAreaScope`) shows six cue tiles, two caption tiles, the caption fonts ("As the look" and each of the
dress's fonts, each tile written in its font), the three caption backgrounds and the two weather looks tiles (the
look's `DrawnTile`s, saved at once) and `StagePreview` inside the family's own look (`PresetLookScope`), a
small 16:9 `TheaterGame` with two placeholder figures that take turns speaking a localized line every 2.5 s with the
chosen styles (no voice); a change applies at once (`TheaterGame.cueStyle` is settable). Phone portrait: one column;
wider: tiles and preview side by side. Because the preview animates continuously, tests of the settings never
`pumpAndSettle` while it runs (widget tests pass `livePreview: false`).

```mermaid
flowchart LR
  start["_StartScreen (lib/app)"] -->|"Navigator.push"| screen["TheaterScreen"]
  demo["sampleShow + DemoImages (lib/app/demo)"] --> start
  screen --> box["16:9 stage box + letterbox"]
  box --> game["TheaterGame implements StagePort"]
  box --> captions["caption overlay"]
  screen --> runner["TimelineRunner"]
  runner --> game
  runner --> voice["VoiceSource (StageSound; app: audio's deviceVoiceProvider)"]
  game --> figures["FigureComponent + placeholder"]
```

## Scenes
The world's layers, back to front: the scenery (one `BackdropComponent` per stage-sized view; several while a pan
or a travel moves them), the stage effects behind the figures, the roles, the stage effects in front, the narrator's
vignette, and the cover of the opening, a scene change and the closing (`SceneChange`). The behaviour follows
the script part's documentation of `Backdrop`, `SceneTransition` and `Travel` (plan
[player-scenery](../plans/m1-script-player-4-player-scenery.md)):
- **Backdrops.** A `ScreenBackdrop` that reaches the theater unresolved plays paper (`stories` resolves screens
  first). `ImageBackdrop`: the drawing scaled to fit inside the stage (contain), centered on paper color; a
  missing or undecodable drawing shows plain paper.
- **The stage opening** (plan [lights-quick-wins](../plans/m5-single-lights-quick-wins.md), 2026-12-26). In a scene
  whose backdrop is a picture, the picture's rectangle is the stage opening: `StageOpeningMask`
  (`effects/presentation/stage_opening_mask.dart`, priority 200 over the whole world) paints black outside the
  mounted views' pictures every frame (moved with a pan or a travel; two openings mid-scroll), so the grade, the
  lights, the weather, the shadows, a scene change and the figures end at the picture's edge, the same black as the
  letterbox. A canvas backdrop, paper or a picture that fills the stage paints nothing. **In stage-set screens**
  (plan [lighting-part](../plans/m5-lights-stage-1-lighting-part.md), P1 to P4) the picture is the screen's plate,
  not the whole 16:9 flat image: `TheaterImages.picture(drawing)` tells where it lies (fractions of the image;
  `performance`'s `StageTheaterImages` asks `StageSetCatalog.flatPicture` for a stored flat image and takes
  `StageSetShowImages.pictures` for a play-through's previews; null for a whole drawing, a paper screen or an
  unusable box: the whole image). `StageOpenings` (`stage/presentation/stage_openings.dart`) reads every scene
  drawing's picture once before the show, beside the light sources, and holds the opening's rules the game asks for
  (the opening of a backdrop, the mounted views' openings for the mask, the backdrop on screen, the rest point, the
  hiding point beside the opening). `BackdropComponent` keeps `drawingRect` where the whole image is drawn (the frame
  of plate lights' boxes and light layers' places, which are fractions of the whole flat) and adds `pictureRect`, the
  opening: `drawingRect` narrowed to the picture. A role told to rest beside the picture (a placement, an entrance's
  or a move's target, a pan's carried or arriving role, a travel's travellers and arrivals, the scene start view's
  drag) stands inside it with its whole size: at least half its width (or 4 % of the picture's width, whichever is
  more) from a side edge the picture ends at, its whole height below a top edge the picture ends at, the middle or
  the bottom of an opening smaller than the figure (`restInOpening(…, halfWidth:, height:)` in
  `effects/domain/stage_opening.dart`, the insets only on a side where the picture ends inside the stage; a figure
  made by the step is placed first and rested then); points off the stage (entrances from and exits to a side) and
  scenes without a picture are unchanged. Entrances, peeks and exits start or end just beyond the opening's edge, hidden behind the black
  frame (past the stage's edge when the whole stage is open), so a figure comes into sight at once and a peek is seen. `CanvasBackdrop`: the fill (solid, or a vertical gradient top →
  bottom) plus its items as static figures (placeholder if the sprite is missing) on their foot point, `scale` × the
  base height, turned to their `facing` by the display rule (a sprite drawn from above rotates about its centre, which
  stays above the foot point), painted in list order back to front. Items never animate.
- **Opening view.** A scene opens on its travel's tile if it has a travel, else on its backdrop.
- **Cut:** the new view and the `onStage` roles appear at once.
- **Change (format v5; plan [script-format-v5](../plans/m4-lighting-looks-3-script-format-v5.md), Decision 7):**
  `SceneChange` (`stage/presentation/scene_change.dart`) wraps the lighting spike's `StageTransition`
  (`shaders/stage_transition.frag`; an even alpha fade where shader filters are missing or the shader hasn't loaded) and
  runs it on the stage clock (`StageTween`, so `activity` is `change` and the probe's `transitionCovered` its cover). A
  change covers the stage in its colour in d/2 (eased), switches the scene behind the cover and uncovers in d/2; a
  paper dissolve, an iris (from its point) and a paper wipe (its way) shape the cover; a cross-fade switches at once
  and fades a picture of the old scene out over the new one. The colours: black, warm paper, or the night colour of
  the scene's drawing (its night palette's first colour, darkened). The pace gives d (0.6, 1.1 or 1.8 s). Under
  reduced motion every change is a plain fade at the quick pace.
- **Opening and closing:** a show's stage loads covered in its opening's colour; the opening uncovers it over the first
  scene; the closing covers it and stays covered until a replay opens it again. A preview stage (`StagePreview`,
  `SceneStartView`) loads uncovered.
- **Pan (toward s, d):** the old view slides out opposite s while the new view slides in from s (left, right, up or
  down: along x or y), both over d (ease in-out). Roles on stage at the end of the old scene that are also in the new
  `onStage` stay visible and glide from their old screen position to their new placement (facing switched at the start
  by the display rule, size factor gliding to the new placement's scale, a kept pose back to rest; a role played by
  another figure in the new scene glides across as that figure); other
  old roles leave with the old view, other new roles arrive with the new view.
- **Travel (screens n, toward s, d):** `scroll` moves a strip of n tile repeats followed by the scene's backdrop at
  constant speed (along x or y), so the travellers appear to move toward s (the scenery moves the other way), and
  stops with the backdrop exactly in view. The travellers stay at their places and walk in place; the scene's other
  placements arrive with the backdrop; the runner plays the `during` steps meanwhile.
  Only the strip views in sight plus the next one are built and mounted; a view that has scrolled out is unmounted.
- Every Future completes when its visual ends, on the game clock (`StageTween`). `activity`, `activityProgress` and
  `sceneIndex` tell tests where the stage is; `pauseWhen` freezes the engine at a moment for screenshots. A pause can
  come between two frames (the timeline begins a scene or a travel from its own await), where what a frame updates
  (`openingMask`'s openings, views added or removed) still shows the frame before: a test steps the paused engine one
  frame of no time (`stepEngine(stepTime: 0)`) before it reads them (fix flaky-device-tests). Tests outside
  the module reach them only through `TheaterProbe`; Flame unit tests in `test/features/theater/` use the game directly.

```mermaid
stateDiagram-v2
  [*] --> Transition: beginScene(i, scene)
  state Transition {
    [*] --> Cut
    [*] --> Change: cover d/2, switch, uncover d/2 (cross-fade: switch, old picture fades)
    [*] --> Pan: views slide over d, shared roles glide
  }
  Transition --> Travel: scene.travel != null, view shows tile
  Transition --> Timeline: no travel, view shows backdrop
  Travel --> Timeline: scroll ends on backdrop, during steps ended
  Timeline --> [*]: next beginScene or end
```

## Image lifecycle
Family drawings are up to 2048 px each, so the stage doesn't hold every drawing of a show (plan
[theater-hardening](../plans/m2-capture-extract-3-theater-hardening.md)):
- **Role sprites** (the cast figures, the placements' own figures and the transformations' figures) are decoded in
  `onLoad` and kept until the stage is removed; so are the scene drawings' palettes.
- **Scenery images** of a scene are the drawing of an image backdrop and the sprites of canvas items whose figure is not
  a cast figure, for the backdrop and the travel tile. `SceneDrawings` holds them for the current scene and the next
  (after the last scene the next is the first, so a replay starts prefetched). `onLoad` decodes scene 1 and then starts
  scene 2.
- `beginScene(i)` plays at once when scene i's images are ready; otherwise it waits at most 1.5 s of game time and then
  plays with paper (or a placeholder) for what is still missing, so the show never stalls; such a scene stays on paper
  even if the image arrives later (its views are built when the scene starts). After the transition, every
  image outside scenes i and i + 1 is released and scene i + 1 is requested.
- A released image is disposed on the next frame, after the removed views have left the Flame tree, so no view draws a
  disposed image; a decode that ends after its image was released is disposed at once. Removing the stage disposes all.
- **Shadow silhouettes** (plan [shadows](../plans/m4-single-shadows.md)): each casting figure's silhouette is baked once
  into a small image (`ShadowSilhouette`, `effects/presentation/shadow_silhouette.dart`: at most 256 px on the longer
  side, black, blurred, through `toImageSync`) and drawn per frame with one matrix and an alpha; a new one when the
  figure's art changes (a transformation) or the shadow turns hard. `StageShadows` releases a figure's silhouette when
  it leaves, a looming or passing shadow its own on removal, and all at the scene's end and the stage's removal;
  `dispose` is safe twice. At `lean` they bake at 128 px; a change of the bake size releases them (they bake again at
  the next frame); the ovals share one 64 px silhouette, released with the others.
- **Light maps** (plan [lit-figures-and-shadows](../plans/m5-lights-stage-3-lit-figures-and-shadows.md)): a lit
  figure's `SpriteLightMap` is baked at its first lit draw (half the sprite's resolution, a quarter at `lean`, at most
  512 px; through `toImageSync`), kept by the figure's `SpriteLight`, released when its detail level changes and when the figure
  leaves the stage; none at `minimal`.

```mermaid
sequenceDiagram
  participant R as TimelineRunner
  participant G as TheaterGame
  participant C as SceneDrawings
  G->>C: onLoad: decode scene 1, prefetch scene 2
  R->>G: beginScene(1)
  G->>C: wait for scene 1 (≤ 1.5 s)
  G->>C: prefetch scene 2, release unused
  R->>G: beginScene(2)
  G->>C: wait for scene 2, prefetch scene 3, release scene 1 drawings
```

The start screen's sample show (`lib/app/demo/`) is a hand-written three-scene story in German and English that uses
every step kind and every kind of scenery; it is content of the composition root, not of the theater. Its figures and
the meadow are crayon-style drawings painted in code (`demo_art.dart` with the `Crayon` toolkit from `lib/core/crayon.dart`, which the focus pointer's arrow uses too), which `DemoImages` renders to
PNG once per ref.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
