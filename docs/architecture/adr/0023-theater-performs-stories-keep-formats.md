---
type: Decision
title: "ADR-0023: Module structure: the theater performs, stories keep the formats, an editor composes"
description: Accepted - seven top-level modules; story_script becomes the part stories/script; the theater has the parts stage, effects and performance, depends on stories, drawings and audio and owns the Play, Try on stage and Play through screens, which stories reaches through the StoryStage port wired in lib/app; stories exposes a narrow StageSetCatalog and the playable story; a new editor module (created by plan record-in-place) composes one story editor and owns no stories; interfaces stay with their owners; domain purity is checked over the import closure. Amended 2026-12-26 with a part lighting between looks and stage, behind the ports LitSprite and LitBackdrop, 2026-12-29 with a part weather and 2026-12-31 with the parts scene_look and captions and 2027-01-02 with the part particles.
tags: [adr, structure, modules, theater, stories, editor, boundaries, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:30:00Z }
---

# ADR-0023: Module structure: the theater performs, stories keep the formats, an editor composes
Status: **accepted**: agreed by the owner on 2026-12-19 (FIRST_DRAFT.md, "Review of \"Story foundations\", the module
structure and speech recognition": "if theater is the player then it should know the audio, the drawings and the story
and then play everything"; "\"Play\", \"Try on stage\", \"Play through\" are all obviously theater to me"; "stage sets
and scripts belong to stories"; "yes, editor module as described"), planned in the batch "Story writing" (approved
2026-12-19) and built by plan [theater-performance](../../plans/m4-story-writing-2-theater-performance.md) (the
`editor` folder comes with plan [record-in-place](../../plans/m4-story-writing-8-record-in-place.md)). Amends
[ADR-0003](0003-story-model-first.md) and [ADR-0018](0018-parts-of-stories.md); notes on
[ADR-0002](0002-module-layout.md), [ADR-0021](0021-spoken-lines-clips-voice-packs.md) and
[ADR-0022](0022-story-script-format-v2.md). Replaces review C2 of the
[architecture review of "Story foundations"](../../evaluations/architecture-review-story-foundations.md) and settles C7.

## Context
Until this decision the script model was a module of its own (`story_script`) only to break a cycle: `stories` played
stories in the `theater`, and the `theater` needed the script. The `theater` had grown into one block of stage,
effects and (until [ADR-0019](0019-sounds-and-voices-live-in-audio.md)) voices without inner boundaries, while the
screens that start a show (Try on stage, a stage set's Play through, playing a stored story) lived in `stories`. The
owner sees the theater as the place where everything comes together (the script, the stage set, the figures and
pictures, the voices) and `stories` as the owner of the formats and the stored stories. The batch "Story writing" adds
a writer, a review that plays a draft, and a story editor that edits lines and records them.

## Decision
- **Seven top-level modules** and their arrows (the app shell uses all; no cycles):
  `ai_access: []`, `resources: []`, `audio: [resources]`, `drawings: [ai_access, resources]`,
  `stories: [drawings, audio, ai_access, resources]`, `theater: [stories, drawings, audio, resources]`,
  `editor: [theater, stories, drawings, audio, resources]`. `story_script` is gone.
- **`stories/script`:** the script model, its validation and limits (and later the basic edit operations every editor
  uses) are the bottom part `script` of `stories` (domain only). Its entry `script/script.dart` is used by the other
  parts; `stories.dart` re-exports it whole, so other modules reach the script through the module's one public entry.
  Part map: `script: []`, `stage_sets: [script]`, `library: [script, stage_sets]`, `writing` and `sharing`:
  `[script, library, stage_sets]`.
- **`theater` performs,** in three enforced parts: `effects` (the bottom: the pure looks, palettes, lifetimes and
  particle caps in `domain/`, the Flame effect components and the stage geometry in `presentation/`), `stage` (the
  runner and its ports `StagePort`, `TheaterImages`, `TheaterClips`, the sprite turn, the stage style and role voices,
  the stage preferences and settings, the Flame game and its components, the captions, `TheaterScreen`) and
  `performance` (the screens Play, Try on stage and Play through and the adapters that feed the stage from `stories`,
  `drawings` and `audio`; the pure show builders `buildPreviewScript` and `buildStageSetShow`).
  `performance → stage, effects`, `stage → effects`. The theater still plays only a `ValidScript`.
- **`stories` keeps formats and stories,** and reaches the theater only through a port the app shell wires: the
  `stage_sets` part declares `ShowStage` (`playStageSet`, `tryOnStage`) with `showStageProvider`, the `library` part
  `StoryStage implements ShowStage` (`playStory`) with `storyStageProvider`; both default to `UnwiredStoryStage`, which
  throws `StateError('StoryStage not wired')`. `storyStageOverrides(StoryStage)` wires both to one instance; the
  theater implements it (`TheaterStoryStage`) and `lib/app/stage_wiring.dart` (`stageOverrides()`) applies it in
  `lib/main.dart`, as `usageOverrides()` does for "where is this used" ([ADR-0020](0020-resources-share-a-vocabulary.md)).
  The port uses only `stories` and script types. The library's tab callbacks (`TryStageSet`, the images' Try on stage)
  stay with the shell.
- **What the theater reads from `stories`** is narrow, like `FigureCatalog` of `drawings`
  ([ADR-0018](0018-parts-of-stories.md)): the read port `StageSetCatalog` (`stageSetCatalogProvider`: the stage sets,
  a stage set by id, a stored flat image's bytes, the images of a play-through) and the playable story
  (`playableStoriesProvider`: `PlayableStories.byId` / `of` give a `PlayableStory` with the story, its play-time script
  with the screens resolved, the flat images' palettes and the voice language). Screen resolution stays in `stories`
  ([ADR-0022](0022-story-script-format-v2.md)); the stage set rules the editor uses (`stageSetCasting`, `ShowFigure`)
  stay with the stage sets.
- **`editor`, a top-level module** (created by plan record-in-place): one story editor, composed of the theater's
  stage, the editing parts of `drawings` and the recorder of `audio`. It owns no stories: it loads and saves through
  `stories`, and every rule of a valid story and the basic edit operations are pure functions in `stories/script`; the
  editor holds only the session (selection, undo and redo, view). No editor registry or plug-ins until a second editor
  exists; contributed editors would be modules in this repository under the CLA, never downloaded code. The stage set
  editor stays in `stories/stage_sets`.
- **Interfaces stay with their owners** (`FigureCatalog` in `drawings`, the story library and `StageSetCatalog` in
  `stories`, voices and recordings in `audio`); `resources` stays a vocabulary (shared terms and the ports where a call
  must go upward), never a common-interfaces module. No data changes owner.
- **Domain purity covers the import closure** (review C7): `scripts/check_boundaries.py` follows each `domain/` file's
  imports through the project's files and reports any reach of a `domainForbidden` library. The chain follows `show`
  lists, so a domain file may name pure types of a barrel that also exports widgets (one public entry per module, see
  below); a part whose entry exports widgets gets a pure model entry `<part>/<part>_model.dart` for other parts'
  domain code (so far `drawings/library/library_model.dart`; `stories`' domain names what it takes from `stage_sets`).
  `TagSet` and `TagCategory` (identical for drawing and stage set descriptions) moved into `resources`.
  *Superseded by [ADR-0041](0041-three-kinds-of-module-entry.md) (2026-12-30): domain purity is the compile closure
  (every import and export, whatever `show` names); domain code reaches another part or module through a model entry.*

## Alternatives
- *Keep `story_script` a module:* it existed only to break the cycle the new direction removes; two owners of the
  formats. Rejected by the owner.
- *Constructor callbacks instead of a port:* Play through sits two screens deep (tab, editor) and the review of plan 7
  is a third caller; a callback would be threaded through every screen in between. Rejected for the provider override.
- *One `StoryStage` port in `stage_sets`:* `playStory` needs `StoryId`, which belongs to `library`, above
  `stage_sets`. Split into `ShowStage` (stage sets) and `StoryStage` (library), one instance wired to both.
- *A second, pure public entry per module for domain code (e.g. `stories_model.dart`):* would keep the full compile
  closure of domain code pure (and let it run under plain `dart test`), but breaks "one public entry per module" (the
  rejected second entry of the script). The checker follows `show` lists instead; revisit if domain code must run
  under plain `dart test`. *Taken up for `stories` and `audio` by [ADR-0040](0040-the-stage-is-wired-through-ports.md)
  (2026-12-30): the web compile of the stage was the trigger; for every module by
  [ADR-0041](0041-three-kinds-of-module-entry.md) (2026-12-30), with purity on the compile closure.*
- *An editor registry now:* no second editor exists. Rejected until one does.

## Consequences
- Level 1: `story_script` disappears; `theater → stories`, `theater → drawings` replace `stories → theater`; `editor`
  is drawn dashed until plan 8 creates it.
- The theater's public entry grows by the performance (`TryOnStageScreen`, `ShowChoice`, `TheaterStoryStage`); the
  shell opens Try on stage from the theater.
- Tests that play from a `stories` screen apply the wiring (`stageOverrides()` or `storyStageOverrides(…)`), as tests
  that need "where is this used" apply `usageOverrides()`.
- A `domain/` file that imports another module's barrel names what it uses (`show`); the checker tells which chain
  reaches Flutter otherwise.

## Amendment: the editor built (2026-12-20, plan [record-in-place](../../plans/m4-story-writing-8-record-in-place.md))
- **`editor`** (`lib/features/editor/`, layers `domain/` and `presentation/`, no `data/`) is drawn solid on level 1:
  `editor → stories` (load, save, the script's pure edit operations, play from a scene through `StoryStage`) and
  `editor → audio` (the record sheet, the recordings' tidier). The allowed dependencies stay
  `editor: [theater, stories, drawings, audio, resources]`; `theater` and `drawings` come with plan 9's stage editing.
- **Entry:** `stories`' screens (the Stories tab's card, the review) open it through the `StoryEditing` port in
  `stories/library` (`storyEditingProvider`, `storyEditingOverrides`), wired by the shell in
  `lib/app/editor_wiring.dart` to the editor's `EditorStoryEditing`, like `StoryStage`.
- **Edits are pure:** `stories/script/domain/script_edits.dart` (`LinePath(scene id, step index path, travel)`,
  `setLineText`, `attachRecording`, `removeRecording`, `scriptFromScene`), each returning `Edited(script)` or
  `EditRefused(reason)`; an edit that brings in a blocking issue the script didn't have is refused. The editor's
  `EditorSession` holds only the session: the script now, undo and redo (50 steps), unsaved changes, the scene shown
  and the recordings made.


## Note: the stage view as the editor's composition point (2026-12-20, plan [manual-adjustment](../../plans/m4-story-writing-9-manual-adjustment.md))
- The editor is composed of the theater's stage: `theater` exports `SceneStartView` (part `stage`; a `TheaterGame`
  showing a scene's start as the show's first frame after a cut, with tap, drag and pinch callbacks) and
  `theaterImagesProvider` (the library's images); the view never edits a script. `editor → theater` and
  `editor → drawings` (the figure chooser `DrawingFigureChooser`) are drawn solid on level 1; no new allowed
  dependency.
- The rules stay in `stories/script`: `moveStart`, `scaleStart`, `swapRoleFigure`, `swapSceneFigure`, `swapBackdrop`
  return `Edited` or `EditRefused` like the line edits, so a second editor can't break a story. The background chooser
  (`showScreenChooser`) is `stories`', which owns the stage sets and their screen references.

## Note: no-op edits are `Unchanged` (2026-12-21, plan [versions-and-translation](../../plans/m4-one-tap-story-5-versions-and-translation.md))
- `EditResult` has a third case, `Unchanged(script)`: every edit operation in `stories/script` returns it when its
  result equals its input (the same place, size, figure, screen or fill, the same text or clip); refusals come first.
  `StagePoint`, `Placement`, every `Backdrop` and `Fill` and `BackdropItem` have value equality (unknown fields
  included), so the rule "is this a change?" lives with the contract, not in an editor (review D5). The editor applies
  results only: no undo step and nothing unsaved on `Unchanged`.
- `withTexts` (the translation's way back into a script) follows the same rule.

## Amendment: the part `lighting` (2026-12-26, plan [lighting-part](../../plans/m5-lights-stage-1-lighting-part.md))
- **Why:** the stage passed its revisit mark (9,634 lines; review "Easy AI access & content safety" G2). The owner
  chose a part for the lights (2026-12-26, "alright as recommended") over a part for the stage's screens or a new mark.
- **The part:** `theater` has five enforced parts: `effects`; `looks → effects`; `lighting → effects, looks`;
  `stage → lighting, effects, looks`; `performance → stage, lighting, effects, looks` (`parts.theater`). `lighting`
  holds `StageLighting`, `StageLights`, `LightingSteps` (with the lighting enums' twins), `StageShadows`,
  `SceneLookLayer` and `FigureLightGlow` in `presentation/`, and the light source values (`StageLightSource`,
  `PlateLight`, `LayerLight`, `LightWords`) in `domain/` with the model entry `lighting_model.dart`.
- **Ports, not components:** the part never imports `stage`. It reads a figure through `LitSprite` and the picture
  through `LitBackdrop` (`presentation/`, they name Flame types), which `FigureComponent` and `BackdropComponent`
  implement with the members they already had (one adapter getter, `view`); it reads a drawing's light sources
  through `StageLightReader`, which `TheaterImages` implements; the speaker's light takes the lights' `ShadeCue`, the
  game mapping its `SpeakerCueStyle` (`SpeakerCueStyle.shadeCue`).
  *Note (2026-12-30, plan [figure-light-owned-by-lighting](../../plans/m6-single-figure-light-owned-by-lighting.md),
  review "Lights & stage" H5):* `LitSprite` is read-only since that plan: 11 members, the geometry, one art reference
  (`SpriteArt`) and the hook `light`. A figure's light (the key's light map, the glow behind the art, the contour
  glow, the night lift and a sky body's fade) is `lighting`'s object, `SpriteLight`: the figure builds it from its art
  and mounts its two layers in its turn layer; only `lighting` writes it (guard
  `test/architecture/sprite_light_writes_test.dart`). No new part, arrow or contract.
- **Unchanged outside:** `theater.dart`, `stage.dart` and `TheaterImages` export the same names (`theater_images.dart`
  re-exports the light source values and `effects`' `SpriteBox` and `SpriteView`, which moved to
  `effects/domain/sprite_geometry.dart`; `StageTween` moved to `effects/presentation/`). No behaviour changed.

## Amendment: the part `weather` (2026-12-29, review "Lights & stage" H3)
- **Why:** `effects` had grown to 12,345 lines (43 % of `theater`) and its entries to 181 and 108 names; the owner set
  its mark at about 13,000 lines with the part `weather` as the named cut, before plan B "Effect pieces and props"
  adds renderers (2026-12-28).
- **The part:** `theater` has six enforced parts: `effects`; `weather → effects`; `looks → effects`;
  `lighting → effects, looks, weather`; `stage → lighting, effects, looks, weather`;
  `performance → stage, lighting, effects, looks` (`parts.theater`). `weather` holds the weather renderers and their
  recipes (`weather_recipes.dart`, `bolt.dart`, `light_bow.dart`, `scene_weather.dart` in `domain/`; `WeatherAtlas`,
  `LitParticles`, `LightBow`, `ThunderFlash` and `GoldenShimmer` in `presentation/`) and, since they play the weather,
  `StageEffects` and the toolkit's custom particles (`variant_recipes.dart`). `effects` keeps the light model, the
  figure effects, the paper particles, the grade and the stage geometry; the rainbow's `BowLook` moved to its
  `effect_variants.dart`, beside the other variant looks, since `StageLook` and the part `looks` carry it.
- **Entries:** `effects.dart` and `effects_model.dart` show only what the other parts use, `weather.dart` too (guard
  `test/architecture/theater_entries_test.dart`); tests, tools and labs reach anything else through the parts' files.
  `theater.dart` and the other parts' entries are unchanged. No behaviour changed.

## Amendment: the part `scene_look` (2026-12-31, [review of the lighting code](../../evaluations/architecture-review-lighting-size.md) S1)
- **Why:** `lighting` passed its mark of 6,000 lines and held two subjects that only meet in the stage: the scene's
  look and the drawn lights, steps and shadows. The owner chose the cut over a higher mark (2026-12-31, "as
  recommended").
- **The part:** `theater` has seven enforced parts: `effects`; `weather → effects`; `looks → effects`;
  `scene_look → effects, looks, weather`; `lighting → scene_look, effects, looks, weather`;
  `stage → lighting, scene_look, effects, looks, weather`; `performance → stage, lighting, effects, looks`
  (`parts.theater`). `scene_look` holds `SceneLookLayer` (the rig's one writer, ADR-0036) and `DrawnClouds` in
  `presentation/` and the cloud values (`stage_cloud.dart`) in `domain/`, with the model entry
  `scene_look_model.dart`. `lighting` uses it only for the cloud values, through that entry.
- **Marks:** `scene_look` 2,000 lines, `lighting` stays at 6,000 (the owner's decision). `lighting`'s next named cut is
  the shadows.
- **Unchanged outside:** `theater.dart`, `theater_stage.dart` and `TheaterImages` export the same names; the stage entry
  (ADR-0040) now exports from six stage parts. A pure move: no behaviour changed.

## Amendment: the part `captions` (2026-12-31, the named cut of plan [design-settings-theater](../../plans/m5-themes-design-13-design-settings-theater.md))
- **Why:** `stage` had passed its mark of 9,000 lines (9,564 with the pause button). The captions are the subject in it
  that needs nothing of the game: they show a line by plain values. The owner approved the cut on 2026-12-31.
- **The part:** `theater` has eight enforced parts; new is `captions → effects`, and `stage` also uses `captions`
  (`parts.theater`). `captions` holds, in `domain/`, `Caption`, `CaptionStyle` and `CaptionBackground` (moved out of
  the files of `StagePort` and the stage's styles) and the caption rules, with the model entry `captions_model.dart`
  for `stage`'s `domain/` and `data/`; in `presentation/`, `CaptionOverlay`, `CaptionFacts` and the dress port
  `StageDress` ([ADR-0043](0043-the-stage-is-dressed-through-a-port.md)).
- **What stays in `stage`:** `CaptionStage`, which the cut had named too. It gathers the facts from the
  `FigureComponent`s, the speaker and the openings, so moving it would need a new port for a figure. `CaptionFacts`,
  the plain values it hands over, moved: `stage` fills them, `captions` reads them.
- **Marks:** `stage` keeps 9,000 and is at 8,327 lines; `captions` is at 1,286, with a mark of 2,000 (the owner's
  decision, 2027-01-01).
- **Unchanged outside:** `theater.dart` and `theater_stage.dart` export the same names; the stage entry (ADR-0040) now
  exports from seven stage parts. A pure move: no behaviour changed.

**Amendment (2026-12-31, plan [effect-looks](../../plans/m5-effect-pieces-props-1-effect-looks.md)):** `weather` holds
more than the weather: every renderer of light and lit pieces the stage's rig lights (lit paper, fire, dust, smoke,
sparks, trails, the magic stream). Its dependency stays `effects` only, and its mark is 7,000 lines (the owner's
decision, 2026-12-30). What a fire lights is `lighting`'s, which `stage` wires: `weather` only says where a fire is and
how strongly it burns (`FireGlow`).

## Amendment: the part `particles` (2027-01-02, plan effect-forms)
- **Why:** with every material in five forms, `weather` stood at 6,970 of its 7,000 lines; its named cut was the engine.
- **The part:** `theater` has nine enforced parts; new is `particles → effects`, and `weather`, `scene_look`, `lighting`
  and `stage` also use `particles` (`parts.theater`). It holds how a field is described (`LitRecipe`, `PaperRecipe`,
  `PuffLook`), the light its particles take (`ParticleLight`), and what moves and draws them (`LitParticles`, `LitPaper`,
  the interface `LitField`, `material_pieces.dart`, `WeatherAtlas`, `LitPaperAtlas`). It knows no weather, no material and
  no effect.
- **What stays in `weather`:** every recipe, the materials' table, the renderers with a shape of their own (fire, trail,
  bolt, rainbow, magic stream) and `StageEffects`. The rainbow's colour ramps, which the atlas kept, are `BowRamps`, held
  by `StageEffects` beside the atlas.
- **Entries:** `particles.dart` and the pure `particles_model.dart` show only what other parts use (guard
  `theater_entries_test.dart`).
- **Marks:** `weather` keeps 7,000 and is at 4,069 lines after the move; `particles` is at 2,956 without a mark (setting one
  is the owner's decision).
- **Unchanged outside:** `theater.dart` and `theater_stage.dart` export the same names; a pure move, no behaviour changed.
