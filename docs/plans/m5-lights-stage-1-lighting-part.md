---
type: Plan
title: "M5 · Lights & stage · 1/8 · The picture's opening in stage-set screens and the part lighting in theater"
description: "First plan of the batch. First (revision 2, the owner's option (a) of 2026-12-26): a stage set screen's flat image tells the theater where its plate lies (computed from the plate's size by drawings' one layout rule, never stored), so in stage-set stories the black frame, the rest rule and later the rig end at the plate, not at the 16:9 flat; a role rests inside by its size. Then: the stage's lights, light steps, shadows and scene look layer (about 2,960 lines) move from theater/stage into a new enforced part theater/lighting between looks and stage, behind two narrow ports (LitSprite, LitBackdrop) the stage's components implement; the light source values move with them; no behaviour change in the move. It answers finding G2 of the architecture review of 'Easy AI access & content safety' and is the owner's decision (alternatives: a part for the stage's screens, or a new size mark); the batch's rig plans then build in the new part."
tags: [plan, theater, lighting, stage, structure, parts, refactor, review, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-26T21:00:00Z }
contract_version: 3
plan_id: lighting-part
milestone: M5
batch: "Lights & stage"
revision: 2
approval: "approved by the owner 2026-12-26 with the batch ('alright as recommended'); revision 2 adds the owner's option (a) of 2026-12-26 ('yes')"
mode: detailed
baseline: fdb34199
---
# M5 · Lights & stage · 1/8 · The picture's opening in stage-set screens and the part lighting in theater

Ticket: none. `TASKS.md`, M5, batch "Lights & stage", line 1. Inputs:
- the architecture review of the batch "Easy AI access & content safety"
  (`docs/evaluations/architecture-review-easy-ai-access-content-safety.md`, PR #214), finding **G2**: `theater/stage`
  has 9,767 lines, past its mark of about 9,000 (architecture §11, review "Lighting & looks" F6); the candidate part
  `lighting` can't sit below `stage` as it is;
- `TASKS.md`, follow-up of plan shadows (T11): "decide the split";
- the batch: plans 2 to 4 rewrite exactly this code (the rig, the figures' light, the shadows, the sources);
- revision 2: the gap found by the single plan lights-quick-wins (PR #219, its `TASKS.md` lines "Stage set screens
  reach the theater as 16:9 flats" and "The rest rule … moves only the foot point") and the owner's choice of option
  (a), below.

## Revision 2 (owner, 2026-12-26)
The quick wins made the picture's rectangle the stage opening: black beside it (`StageOpeningMask`), roles resting in
it (`restInOpening`), entrances from its edge. Their executing session found that stage set screens reach the theater
as 16:9 flat images (`drawings` paints the plate contained and centred on paper, 2048 × 1152), so in every
stage-set story, the samples included, the theater sees a picture that fills the stage: the paper beside a tall plate
stays, nothing turns black, and the rest rule never applies. The options were (a) the resolved screen carries the
plate's rectangle to the theater, an interface across `stories` (stage_sets), `drawings` and `theater`; (b) paint
black into the flat images; (c) wait for the zoom.

The owner, asked "Should I add (a) to the start of 'Lights & stage'?", answered on 2026-12-26: **"yes"**.

Revision 2 adds tasks P1 to P5 at the start of this plan ("The picture's opening", Decisions 6 to 10). They run
first, in their own commits; the move of the lights (T1 to T4) follows unchanged. Placement (Decision 6): here,
not at the start of plan 2 and not as a new plan 1.

Mode **detailed**: a new enforced part and two ports inside a module; with revision 2 also additive interface members
across `drawings`, `stories` and `theater` and a visible change in every stage-set story (P1 to P5).

**Approval:** approved by the owner 2026-12-26 with the batch "Lights & stage" ("alright as recommended"), and with it the decision on review finding G2: option (a), the part `lighting` with the ports `LitSprite` and
`LitBackdrop` (Decision 1).

**When and where:** after the single plan lights-quick-wins (PR #219) and the single plan
review-fixes-easy-ai-access are merged; worktree `../kritzel-theater-next`, branch `feat/lighting-part` from
`origin/main`. The quick wins removed the time's cone, `CornerSky` and the hatch and added `StageOpeningMask`,
`restInOpening` (`effects/domain/stage_opening.dart`) and `TheaterGame._openingOf`, `_restAt`, `_openings`; P1 to P5
build on those names (read them on `main` first). Line counts below are from the baseline and will differ a little.

**This plan is an owner decision (G2).** It runs only with the owner's choice of option (a). See "Blocking
questions".

## Outcome and scope
- **Outcome, P1 to P5:** in a scene on a stage set screen (a story's resolved screen, a stage set's play-through or
  try-on-stage, the story editor's stage view) the stage opening is the plate's rectangle inside the flat image: black
  beside a tall plate, a role rests inside it, entrances and exits start and end at its edge, in a pan each view's
  plate and in a travel the tile's plate. A role rests inside by its size: half its width from a side edge the picture
  ends at, its whole height below a top edge the picture ends at. A whole drawing as backdrop and a paper screen work as
  today. Nothing stored changes.
- **Outcome, T1 to T4:** `theater` has five parts: `effects`; `looks → effects`; **`lighting → effects, looks`**;
  `stage → lighting, effects, looks`; `performance → stage, lighting, effects, looks`. The lights know the stage's
  components only through two ports. `stage` drops to about 6,800 lines, `lighting` starts at about 3,000.
- **Acceptance, P1 to P5:**
  - unit: `containedInFlat` gives the rectangle the OpenCV renderer paints (within one pixel of 2048 × 1152) for a
    tall, a square, a 16:9 and a very wide image; `FlatImages.plateArea` is null for a gone plate;
    `StageSetCatalog.flatPicture` gives the plate's rectangle for a screen's flat and for a tile's flat, null for a
    paper screen, a whole drawing and an unknown ref; `stageSetShowImages` fills `pictures` for stored and preview
    flats; `StageTheaterImages.picture` prefers its map, then the catalog, and gives null for a whole drawing; an
    unusable box (outside 0..1, no area) plays as the whole image; `LibraryLightLookup`'s plate lights are unchanged
    (its existing test passes unchanged);
  - widget, at phone and tablet sizes in portrait and landscape (`TheaterScreen` and `SceneStartView`): a scene on a
    flat whose picture is a tall plate paints black beside the plate (`openingMask.openings` = the plate's rectangle),
    a role placed beside it stands inside it with its whole width, a role dragged beside it in the editor's view
    rests inside it; a pan between two such screens unions both plates; a travel's travellers rest in the tile's
    plate; the same flat without a picture opens the whole stage;
  - integration (Android phone and tablet in CI; made-up drawings only): `shadows_test` (the sample kitchen's
    screen, a tall plate, played as a story) reports an opening narrower than the stage and every foot inside it;
    `wide_stage_sets_test` (screens on `boy-in-the-kitchen.jpg`'s tall plate, a pan and a plate tile, played
    through) reports each scene's opening as the plate's rectangle and the travellers' feet inside the tile's;
    `sample_stories_test`'s editor check reads an opening narrower than the stage for a sample scene on a tall plate;
  - `theater_game.dart` is not longer after P3 and P4 than before them (the opening's code moves out, Decision 10).
- **Acceptance, T1 to T4:**
  - `python3 scripts/check_boundaries.py` passes with `lighting` in `parts.theater` and the level-2 diagram; no file
    in `lighting/` imports from `stage/`;
  - every existing test passes with changed import paths only (no expectation changes against the P5 commit); a new unit test plays
    `StageLights` and `StageShadows` against fake `LitSprite`s without a `FigureComponent`;
  - the integration tests `shadows_test`, `effects_round_2_test`, `sample_stories_test` and `stage_preview_test`
    pass on Android phone and tablet in CI;
  - `wc -l` of `stage` and `lighting` is recorded in `docs/modules/theater.md` and architecture §11 with the new
    marks.
- **Non-goals:** no behaviour change in T1 to T4, no renamed public name of `theater.dart`, no new rule or renderer
  (plans 2 to 5), no move of the stage's screens. P1 to P5: no stage set, story or scan format change, no black frame
  in the stage set editor or on the story cards (`TASKS.md`, "The stage set editor and the story cards show the
  picture's black frame too", stays open; `StageSetFlats.pictureOf` makes it cheap later), no zoom for tall pictures.

## The picture's opening (P1 to P5)
**Where things are made today.** `drawings`' `FlatImages.render` (`rendering/domain/flat_images.dart`) paints a
screen's flat image: the plate's sprite contained and centred on paper in 2048 × 1152 (the stage's 16:9),
`OpenCvBackdropRenderer._paintContained` does the pixels; the plate's sprite has the size of the plate figure's
`box` (`Figure.box`: "its sprite and mask have this size"). `stories/stage_sets` asks for it through its port
`FlatPainter` (`LibraryFlatPainter`), stores it (`StageSetFlats.flatOf`, `tileFlatOf`; slot `screen` or `tile-0`)
and knows which screen a flat belongs to (`StageSetLibrary.flatOwner`). A story's `ScreenBackdrop` is resolved by
`stories/library`'s `resolveScreens` into `ImageBackdrop(flat)`; a stage set's play-through gets its flats from
`StageSetCatalog.showImages` (stored, or in-memory previews for a draft). The theater reads everything about an image
through its port `TheaterImages` (`stage/domain/theater_images.dart`; bytes, palette, light sources), implemented on
the library by `performance`'s `StageTheaterImages`, which already serves a flat's light sources by asking the
catalog (`flatLights`) and an in-memory map for previews. `BackdropComponent` draws the flat at `drawingRect` (the
whole stage); the quick wins' `TheaterGame._openingOf` and `_openings` take that rectangle as the opening.
`LibraryLightLookup.plateLights` already maps a plate's box into the screen with its own copy of the contain rule.

**The contract** (additive; old data and every image without one: the whole image).

```dart
// drawings: rendering/domain/flat_images.dart — the flat images' one layout rule.
typedef FlatArea = ({double left, double top, double right, double bottom}); // 0..1 of the flat image
/// Where an image of [widthPx] × [heightPx] lies when contained and centred in a flat image.
FlatArea containedInFlat(int widthPx, int heightPx);
final class FlatImages {
  /// Where the plate [plate] lies in a flat image painted on it; null if the plate figure is gone.
  Future<FlatArea?> plateArea(FigureId plate); // from Figure.box, no image decoded
}

// stories: stage_sets/domain/stage_set_flats.dart
typedef PictureArea = ({double left, double top, double right, double bottom}); // 0..1 of a flat image
abstract interface class FlatPainter {
  /// Where the picture lies in the flat image painted from [recipe]: its plate's rectangle; null for a paper
  /// base or a gone plate (the image is filled to its edges).
  Future<PictureArea?> pictureArea(FlatRecipe recipe);
}
final class StageSetFlats {
  Future<PictureArea?> pictureOf(StageScreen screen);     // screenRecipe's base
  Future<PictureArea?> tilePictureOf(StageScreen screen); // tileRecipe's base; null without a plate tile
}
// stories: stage_sets/domain/stage_set_catalog.dart
typedef StageSetShowImages = ({ /* as today */ ..., Map<DrawingRef, PictureArea> pictures });
abstract interface class StageSetCatalog {
  /// Where the picture lies in the stored flat image [drawing] names (its screen's or tile's plate);
  /// null when it names no stored flat image or the base is paper.
  Future<PictureArea?> flatPicture(DrawingRef drawing);
}

// theater: stage/domain/theater_images.dart
abstract interface class TheaterImages {
  /// Where the picture lies in [drawing], as fractions of its width and height (a stage set screen's flat image
  /// shows its plate there, on paper); null: the whole image.
  Future<SpriteBox?> picture(DrawingRef drawing);
}
```

**The stage.** A new component file `stage/presentation/stage_openings.dart` (`StageOpenings`) reads every scene
drawing's picture once before the show, alongside the light sources (scene backdrops and travel tiles; a failing read
gives null), and owns the opening's code that the quick wins put into the game: the opening of a backdrop (the
decoded sprite's `containRect`, narrowed to the picture), the openings of the mounted views for the mask, the
backdrop on screen, the rest point. `TheaterGame` keeps one field and thin calls (Decision 10). `BackdropComponent`
takes the picture and gets `pictureRect` (stage units: `drawingRect` narrowed to the picture; equal to `drawingRect`
without one; null without a drawing). **`drawingRect` keeps its meaning**: where the image is drawn, the frame of
plate lights' boxes and light layers' places, which are fractions of the whole flat (Decision 9). The mask, the rest
rule, `_offstage` and the scene start view's drag read the opening; nothing else changes.

```mermaid
flowchart LR
  subgraph drawingsMod["drawings"]
    fi["FlatImages (changed): containedInFlat, plateArea"]
  end
  subgraph storiesMod["stories / stage_sets"]
    lfp["LibraryFlatPainter (changed): pictureArea"] --> fi
    llu["LibraryLightLookup (changed): uses containedInFlat"] --> fi
    flats["StageSetFlats (changed): pictureOf, tilePictureOf"] --> lfp
    cat["StageSetCatalog (changed): flatPicture, showImages.pictures"] --> flats
  end
  subgraph theaterMod["theater"]
    sti["performance: StageTheaterImages (changed)"] -->|"flatPicture"| cat
    port["stage: TheaterImages.picture (new member)"]
    sti -.->|"implements"| port
    opn["stage: StageOpenings (new)"] -->|"picture per drawing"| port
    game["stage: TheaterGame (changed)"] -->|"opening, rest point"| opn
    game --> bc["stage: BackdropComponent (changed): pictureRect"]
  end
```

**Modules.** No new module dependency: `stories → drawings` and `theater → stories` exist; `stage_sets` reads
`drawings` only in `data/` (as today); `theater/stage` knows no stage sets, only its own port. No part edge changes
(`performance → stage` exists). Interface changes are additive members (`FlatImages`, `FlatPainter`,
`StageSetCatalog`, `TheaterImages`) and one record field (`StageSetShowImages.pictures`): no member is removed or
changes its meaning; every implementer is in this repository and is updated in the same change (lib:
`LibraryFlatPainter`, `LibraryStageSetCatalog`, `StageTheaterImages`, `lib/app/demo/demo_images.dart`, the settings'
`StagePreview` images; `tool/story_player/bundle.dart`, `lights_bench.dart`; the test fakes listed by
`grep -rln "implements \(TheaterImages\|StageSetCatalog\|FlatPainter\)" test integration_test`, about 20, each
`=> null` or the value the test needs). The owner's option (a) named this interface change; it is not a stop item.

**Persistence.** Nothing stored changes: no stage set format, story format, scan record, database column or flat
image. The picture is computed when a show starts, from data that exists (the plate figure's `box`) and the one
contain rule, so it follows a re-cut or refreshed plate (whose flat image is painted again by its changed stamp).

## Repository and architecture
What moves (baseline lines): `stage/presentation/stage_lights.dart` (1,081), `lighting_steps.dart` (568),
`scene_look_layer.dart` (544), `stage_shadows.dart` (459), `stage_lighting.dart` (164), `figure_light_glow.dart`
(143) → `lighting/presentation/`. Their tests move to `test/features/theater/lighting/`.

What they use from `stage` today, and where it goes:

| Used today | By | After |
| --- | --- | --- |
| `FigureComponent` (`stageBounds`, `currentWidth`, `currentHeight`, `artSize`, `lift`, `visibility`, `isMounted`, `absolutePosition`, `role`, `id`, `orientation`, `artComponent`, `lightGlow`) | lights, shadows, lighting | the port `LitSprite`, implemented by `FigureComponent` |
| `BackdropComponent` (`backdrop`, `items`, `lightItems`, `drawingRect`, `absolutePosition`, `isMounted`) | lights | the port `LitBackdrop`, implemented by `BackdropComponent` |
| `StageLightSource`, `PlateLight`, `LayerLight`, `LightWords` (`stage/domain/theater_images.dart`) | lights, lighting, `performance` | `lighting/domain/stage_light_source.dart`; `TheaterImages.lights` (stays in `stage`) imports them |
| `SpriteView`, `SpriteBox` (`theater_images.dart`) | shadows, `PlateLight` | `effects/domain/sprite_geometry.dart` (pure geometry; `stage` and `lighting` both read it) |
| `StageStyle`'s `EffectsLook`, `WeatherLooks` | lights, look layer | not imported: the stage passes the resolved `EffectStyle` and a `bool looksOn` |
| `script_twins.dart` | light steps | its light twins (`LightStrength`, `FocusHint`, the wash and particle mappings) move to `lighting/presentation/light_twins.dart`; the rest stays in `stage` |
| `stage_tween.dart` | look layer, `TheaterGame` | `effects/presentation/stage_tween.dart` |

```dart
// lighting/domain/lit_sprite.dart — what a light needs to know about something standing on the stage.
abstract interface class LitSprite {
  String get litId;                 // the role id or the layer's key
  bool get isLit;                   // mounted and shown
  ui.Rect get stageBounds;          // stage units, as drawn now
  double get lift;                  // above its foot line, stage units
  SpriteView get view;              // side, front, top (for its shadow)
  ui.Image? get pixels;             // the sprite as drawn (shadow bakes); null while loading
  set lightGlow(FigureGlow? glow);  // the glow hook
}
// lighting/domain/lit_backdrop.dart — the picture the stage stands on, for the lights.
abstract interface class LitBackdrop {
  Backdrop get backdrop;
  ui.Rect get drawingRect;          // where the picture lies on the stage
  Iterable<LitSprite> get lightLayers; // light figures played as layers over it
  bool get isLit;
}
```
The members listed are the ones used today; the executor may add one the code needs and removes none it does not
(the port stays the list of what a light reads). `ui.Image` in a `domain/` file is not pure Dart: the ports are
Flame-facing and live in `lighting/presentation/` if the boundary check objects; the light source values stay in
`lighting/domain/`.

`lighting/lighting.dart` (the part's entry, exports with `show`): `StageLighting`, `SceneLookLayer`, `StageShadows`,
`LightingSteps`, `LitSprite`, `LitBackdrop`, the light source values. `theater.dart` exports from the parts' files
directly, as today; its public names don't change.

```mermaid
flowchart LR
  performance["performance"] --> stage["stage (changed): components implement the ports"]
  performance --> lighting
  stage --> lighting["lighting (new): StageLighting, StageLights, LightingSteps, StageShadows, SceneLookLayer, LitSprite, LitBackdrop"]
  stage --> looks["looks"]
  stage --> effects["effects (changed): sprite geometry, stage tween"]
  lighting --> looks
  lighting --> effects
  looks --> effects
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. How `stage` is cut (G2) | **(a)** a part `lighting` with the ports | The lights are where `stage` grows (plans 2 to 5 here, plan B later); the port stops the lights from knowing the components' insides. (b) a part for the stage's screens (`theater_screen.dart`, `scene_start_view.dart`, `stage_preview.dart`, the two settings files, about 1,440 lines; size S, no port): the growth stays in `stage`, which passes the mark again in this batch. (c) a new mark of about 11,000 lines: no work, and plans 2 to 5 add to a part already past its mark | **decided by the owner 2026-12-26: (a)** ("alright as recommended"); the review and this plan recommended it |
| 2. Where the light source values live | `lighting/domain` | They describe lights; `TheaterImages` only delivers them. `performance` gains the edge to `lighting` (it builds them from the stage sets) | isaqb |
| 3. The look layer moves too | yes | It composes the scene's look into the grade and the lights; plan 2 turns it into the rig's one writer | review G2 names it as the wider cut |
| 4. Before the rig, not after | first plan of the batch | Plans 2 to 4 rewrite these files; moving them afterwards would move them twice in review. The review placed the split after "Themes & design"; the owner moved the lights batch before it | owner (lights first) |
| 5. New marks | `stage` revisited at about 9,000 again, `lighting` at about 6,000; `theater_game.dart` keeps its 1,250 rule | The rig and the weather add about 2,000 lines to `lighting` and `effects` in this batch | repo |
| 6. Where option (a) goes (revision 2) | **Tasks P1 to P5 at the start of this plan**, in their own commits before the move | The owner said "the start" of the batch. A new plan 1 would rename eight plans and rewrite about 70 plan numbers in the plans, ADR-0036, ADR-0037, `FIRST_DRAFT.md` (owner records) and `TASKS.md`, for a change of about 400 lines. The start of plan 2 needs the rectangle (its `uRect`, the edge glow, `sideFalloff`'s "0..1 of the picture") but is already the batch's largest plan (a shader, looks format v2, an ADR); three modules more would make its review harder. Here the move is reviewed as renames and P1 to P5 as their own commits; T1 to T4 keep "import changes only" against the P5 commit | owner 2026-12-26 ("yes"); this revision |
| 7. How the rectangle reaches the theater | Asked per image like its light sources: `TheaterImages.picture`, served by `StageTheaterImages` from the catalog (`flatPicture`) for stored flat images and from `StageSetShowImages.pictures` for previews | Covers every way a flat reaches the stage: a story's resolved screen, a stage set's play-through and try-on-stage, the story editor's view (which uses `theaterImagesProvider` without a resolved screen's extras). Rejected: a field on `ResolvedScreen` and `PlayableScript` beside `palettes` (only the story's play passes it; the editor and the play-through would miss it); a field on the script's `ImageBackdrop` (the story model is the central contract, ADR-0003; a play-time value there either needs a format change or is silently not written) | isaqb; repo |
| 8. Computed, not stored | From the plate figure's `box` and `drawings`' one contain rule (`containedInFlat`), at show start | Exact (the sprite has the box's size; the renderer's rounding is under a pixel) and always current; no format bump, schema, fixture or migration. Stored, it would go stale when a plate is refreshed | brief; repo (`Figure.box`) |
| 9. `drawingRect` and `pictureRect` | Two rectangles: `drawingRect` where the image is drawn (unchanged), `pictureRect` the opening | Plate lights' boxes and light layers' places are fractions of the whole flat (`PlateScreenLight`, `LayerLight`); narrowing `drawingRect` would move them | repo (`stage_lights.dart`, `BackdropComponent._layerItem`) |
| 10. The opening's code leaves the game; the rest rule takes the figure's size | `StageOpenings` holds the pictures and the opening's code; `restInOpening` gains the figure's half width and height (stage units, 0 = the foot point only, as today) | `theater_game.dart` is past its mark of about 1,250 after the quick wins (1,281 lines); a stage feature comes as its own component (architecture §11). Once stage-set openings are real, the foot-point rule leaves most of a figure behind the black beside a tall plate in most stories (`TASKS.md`, code review of lights-quick-wins: "with Lights & stage"); it belongs to the same change | architecture §11; repo |

## Tasks
### P1 — The flat images' layout rule in `drawings`
- `rendering/domain/flat_images.dart`: `FlatArea`, `containedInFlat`, `FlatImages.plateArea` (the plate figure's
  `box`; null when the figure is gone); `drawings.dart` exports them with `show`. The renderer's pixel code stays.
- `stories/stage_sets/data/library_light_lookup.dart` maps the plate's box through `containedInFlat` instead of its
  own copy of the rule (`screenAspect` goes); its results stay the same.
- Check: `flutter test test/features/drawings/rendering/flat_images_test.dart` (the cases of Acceptance; the
  renderer's painted edges of a tall plate against `containedInFlat`, within one pixel)
  `test/features/stories/stage_sets/library_light_lookup_test.dart` (unchanged).

### P2 — A flat image's picture in `stories/stage_sets`
- `FlatPainter.pictureArea` (and `LibraryFlatPainter` on `FlatImages.plateArea`), `PictureArea`,
  `StageSetFlats.pictureOf` and `tilePictureOf`, `StageSetCatalog.flatPicture` (by `flatOwner`: slot `screen` or a
  tile slot; else null), `stageSetShowImages` fills `pictures` for every flat and tile it returns with a plate base;
  `stage_sets.dart` and `stories.dart` export `PictureArea` with `show`. Test fakes of `FlatPainter` and
  `StageSetCatalog` get the member.
- Check: `flutter test test/features/stories/stage_sets test/features/stories/library test/features/stories/one_tap`.

### P3 — The theater reads it
- `TheaterImages.picture`; `StageTheaterImages(pictures: …)` (map, then a preview gives null, then
  `flatPicture`; the `PictureArea` as a `SpriteBox`; one that is not `usable` gives null); `openShow` and
  `playStageSet` pass `images.pictures`; `StageOpenings` (new file, see "The stage"), loaded with the light sources
  before the show; `BackdropComponent(picture:)` and `pictureRect`; `TheaterGame` and `SceneStartView` use the
  opening from `StageOpenings`. Every other `TheaterImages` implementer gets the member (`=> null`: the demo, the
  settings' preview, the story player's bundle and lights bench, the test fakes).
- Check: `flutter test test/features/theater` (new cases in `test/features/theater/effects/stage_opening_test.dart`,
  `test/features/theater/stage/theater_screen_test.dart`, `scene_start_view_test.dart` and
  `test/features/theater/performance/stage_theater_images_test.dart`, at the four sizes of Acceptance);
  `wc -l lib/features/theater/stage/presentation/theater_game.dart` not above its count before P3.
- Stop if: the boundary check reports a new module or part edge, or a flat's picture can't be derived from data that
  exists (e.g. a plate sprite whose size differs from its `box`): report, don't store a value.

### P4 — Resting by the figure's size
- `restInOpening(point, opening, {margin, halfWidth = 0, height = 0})`: a side the picture ends at keeps the foot
  at least `max(margin × width, halfWidth)` inside; a top the picture ends at keeps it at least `height` below; an
  opening narrower than the figure takes its middle (x) or its bottom (y). Off-stage points are kept, as today.
  `StageOpenings`' rest point passes the figure's current size where the figure exists (placing, a move, a carry in a
  pan, the editor's drag), and places first and rests then where it is created by the step.
- Check: `stage_opening_test.dart` (a wide figure beside a tall plate stands fully inside; a tall one under a
  letterboxed top; a figure wider than the opening stands in its middle; zero size = today's results).

### P5 — Integration tests, docs and the commit point
- `integration_test/shadows_test.dart` (the opening check expects the kitchen's plate, narrower than the stage),
  `wide_stage_sets_test.dart` (the openings of the play-through's scenes, the pan's two views, the travel's tile, the
  travellers' feet) and `sample_stories_test.dart` (the editor's opening narrower than the stage on a tall plate;
  move the orientation check's spots into the opening if they fall into the black). Made-up drawings only.
- Docs: [ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md) amendment "a flat image's picture"
  (the plate's rectangle, computed by `drawings`' contain rule, served to the theater, never stored);
  `docs/modules/drawings.md`, `stories.md` (stage_sets: `flatPicture`, `pictures`) and `theater.md` (the opening
  in stage-set screens, `StageOpenings`, `pictureRect` beside `drawingRect`, the rest rule by size);
  `docs/effects-catalog.md`'s stage opening row; `TASKS.md` (the two lines of the quick wins' gap and rest rule
  ticked with this plan); `docs/log.md`.
- Commit P1 to P5 before T1 (one commit per task is fine); the execution notes record the P5 commit as the base of
  T1 to T4's "import changes only".

### T1 — Values and helpers down
- `SpriteView` and `SpriteBox` to `effects/domain/sprite_geometry.dart`, `stage_tween.dart` to
  `effects/presentation/`; `effects.dart` and `effects_model.dart` export them; `theater.dart` keeps exporting the
  same names.
- Check: `flutter analyze`; `flutter test test/features/theater`.

### T2 — The part and its ports
- Create `lib/features/theater/lighting/` (`lighting.dart`, `domain/stage_light_source.dart`, the two ports);
  `architecture-rules.json` (`parts.theater`: `lighting: [effects, looks]`, `stage` and `performance` gain
  `lighting`); `FigureComponent implements LitSprite`, `BackdropComponent implements LitBackdrop` (members that
  exist keep their names where they match; adapters are getters, no new state).
- Check: boundary check (it fails until T3 moves the users; run it after T3).

### T3 — Move the six files
- Move them and their tests with `git mv`; replace component types by the ports; pass `EffectStyle` and `looksOn`
  instead of importing `stage_style.dart`; split `script_twins.dart` (the test `twin_enums_test.dart` covers both
  halves).
- New test `test/features/theater/lighting/lit_sprite_port_test.dart`: lights and shadows against fakes.
- Check: `flutter test`; `python3 scripts/check_boundaries.py`; `dart format`; `flutter analyze`.
- Stop if: a light needs more than three further members of a component (the port would mirror the component: report
  it, don't widen silently).

### T4 — Docs and delivery
- `docs/modules/theater.md` (level-2 diagram with `%% arch:level-2 theater`, the parts table, sizes and marks),
  architecture §5 (the `theater` row) and §11, `CLAUDE.md` (the parts line of `theater`),
  [ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md) amendment "the part `lighting`",
  the glossary if it names the files, `TASKS.md` (this line, the shadows follow-up T11 closed, G2), `docs/log.md`.
- Batch pipeline; next branch `feat/light-rig`.

## Verification
All gates of CLAUDE.md "Build & test". CI: Android phone and tablet integration tests (`shadows_test`,
`effects_round_2_test`, `sample_stories_test`, `stage_preview_test` light a stage; `wide_stage_sets_test` and the
three changed by P5 check the opening). No iOS run needed (Dart only). Deferred to the owner's device check (phone and
tablet, added to the batch's list in `TASKS.md`): a sample story on a tall plate (black beside it, figures fully
inside, entrances from its edge) and a wide stage set's pan and travel. T1 to T4 change nothing visible.

## Authority
Repository edits in `lib/features/theater/**`, `lib/features/drawings/rendering/**` and `lib/features/drawings/drawings.dart`
(P1), `lib/features/stories/stage_sets/**`, `lib/features/stories/stories.dart` (P2), `lib/app/demo/demo_images.dart`,
`tool/story_player/**`, `test/features/theater/**`, `test/features/drawings/rendering/**`, `test/features/stories/**`
(fakes and the new cases), `integration_test/**`, `architecture-rules.json`, `docs/**`, `TASKS.md`, `CLAUDE.md`. No
dependency, no format, no new module or part edge, no remote service. VCS writes as the batch pipeline describes.

**Blocking questions:** none. G2 is decided: option (a) (the owner, 2026-12-26; Decision 1). The flats gap is
decided: option (a) at the start of the batch (the owner, 2026-12-26: "yes"; Decision 6).

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25: the parts stay a chain
without a cycle; the light source values belong to `lighting`, the sprite geometry to the bottom part; the ports list
only what is read today). Submitted for the owner's approval with the batch.

Approved by the owner 2026-12-26 with the batch ("alright as recommended"): G2 is option (a), the part `lighting`
with the `LitSprite` port. Revision 1 stands; plan 4 (revision 3) adds one field to the port, `contourGlow`.

Revision 2 (2026-12-26, the owner's answer): the owner, asked "Should I add (a) to the start of 'Lights & stage'?"
(option (a): the resolved screen carries the plate's rectangle to the theater), answered **"yes"**. P1 to P5, the
section "The picture's opening" and Decisions 6 to 10 are added; T1 to T4 are unchanged. Self-review and an
`isaqb-software-architect` check in planning mode the same day: the contain rule's owner is `drawings` (it paints
the flat images; `LibraryLightLookup`'s copy goes), the flat-to-screen mapping is `stage_sets`' (`flatOwner`), the
theater asks its own port as it does for light sources; no module or part edge, nothing stored, additive interface
members with every implementer in the repository; `drawingRect` keeps its meaning for the plate lights. Plan 2
(revision 4) reads the opening for its picture rectangle.

## Execution notes (nonbinding)
- Start 2026-12-26 on `feat/lighting-part` from `origin/main` b03f45c2 (two local notes commits of the previous plan
  carried); working tree clean before the first edit. `stage` measured 9,605 lines at the start (the plan's 9,767 was
  the baseline's; the quick wins moved some out), `theater_game.dart` 1,280.
- P1 done: `FlatArea`, `containedInFlat` (the renderer's exact pixel rounding, so it matches the painted edges to the
  pixel), `FlatImages.plateArea`; `LibraryLightLookup` uses it (decision: integer rounding instead of the old
  continuous aspect, a difference under one pixel; its test passes unchanged). `flat_images_test` 20 passed.
- P2 done: `PictureArea`, `FlatPainter.pictureArea`, `StageSetFlats.pictureOf`/`tilePictureOf`,
  `StageSetCatalog.flatPicture` (slot `screen` → the screen's plate, slot `tile-0` → the way's first tile, the only
  one with a flat image; other slots null), `StageSetShowImages.pictures` for stored and preview flats and tiles;
  five `FlatPainter` fakes gained the member (no `StageSetCatalog` fake needed it: they use `noSuchMethod`). New
  `test/features/stories/stage_sets/flat_pictures_test.dart`; `test/features/stories/{stage_sets,library,one_tap}`
  pass.
- P3 and P4 done (one commit): `TheaterImages.picture`; `StageTheaterImages(pictures:)` (map, then a preview gives
  null, then `flatPicture`; an unusable box gives null); `openShow`/`playStageSet` pass `images.pictures`; new
  `stage/presentation/stage_openings.dart` (`StageOpenings`: the pictures read before the show beside the light
  sources, `openingOf`, `openings`, `shownBackdrop`, `restAt` by the figure's size, `offstage`, all moved out of the
  game); `BackdropComponent(picture:)`, `pictureRect`, `narrowed`; `restInOpening(halfWidth:, height:)`; the game
  places first and rests then (switch, arrivals, pan, entrance), a carried role rests by its target size; the scene
  start view's drag passes the figure. 14 `TheaterImages` implementers got `=> null`. `theater_game.dart` 1,280 →
  1,216 lines. The three quick-wins tests of the foot-point rule now expect the size rule (an intended change of
  P4, not of T1–T4). New cases in `stage_opening_test` (P4 rule, flat plate, pan, travel, unusable box),
  `theater_screen_test` and `scene_start_view_test` (four sizes each), `stage_theater_images_test`.
  `flutter test test/features/theater`: 686 passed; boundary check 0 violations.
- P5 done: `shadows_test` expects the kitchen's tall plate as the opening (narrower than the stage, the mask on, every
  foot inside); `wide_stage_sets_test` checks scene 1's opening against `containedInFlat` of the kitchen plate's box,
  both plates' sizes mid-pan, the tile's plate in the travel and every traveller's feet in it (reported in the
  summary); `sample_stories_test` reads the editor's opening narrower than the stage and checks the orientation
  rings (x 560 ± 83) lie inside it (they do: the kitchen plate spans about x 458 to 1141, so the spots stay). Docs:
  ADR-0015 amendment, `theater.md`, `stories.md`, `drawings.md`, `effects-catalog.md`, `TASKS.md` (the two lines
  ticked), `docs/log.md`; OKF validator conformant. The owner's device check for plan 1 was already on the batch's
  list. **P5 commit = the base of T1–T4's "import changes only": 1ee4840b.**
- T1 done: `SpriteView` and `SpriteBox` in `effects/domain/sprite_geometry.dart` (exported by `effects.dart` and
  `effects_model.dart`; `stage/domain/theater_images.dart` imports and re-exports them, so `stage.dart`,
  `theater.dart` and every importer keep their names unchanged); `stage_tween.dart` moved (`git mv`) to
  `effects/presentation/` and exported by `effects.dart`. Two now-unneeded imports dropped. Theater tests 686 passed.
- T2 and T3 done (one commit; the move doesn't compile between them): `lighting/` with `domain/stage_light_source.dart`
  (the light source values cut from `theater_images.dart`, which imports and re-exports them), `lighting_model.dart`,
  `lighting.dart`, the ports `presentation/lit_sprite.dart` and `lit_backdrop.dart`; the six files moved with
  `git mv`, their three tests to `test/features/theater/lighting/` (import changes only against 1ee4840b); new
  `lit_sprite_port_test.dart` (lights and shadows against fake `LitSprite`s). `parts.theater`: `lighting: [effects,
  looks]`, `stage` and `performance` gain it; no `lighting/` file imports `stage/`. Decisions: the ports keep the
  components' member names (the plan's "used today" table; its sketch names `litId`, `isLit`, `lightLayers` dropped:
  "members that exist keep their names"); one member past the table, `mirror` (a looming shadow follows the figure's
  flip), and one adapter getter, `view` (`orientation.view`), within the stop rule's three; `StageLighting.load` reads
  light sources through a one-method `StageLightReader` that `TheaterImages` implements (instead of the stage's port);
  the speaker's light takes `({RoleId? role, ShadeCue? cue})`, the game mapping its style with the new
  `SpeakerCueStyle.shadeCue` (the plan said "pass `EffectStyle` and `looksOn`", but the lights only used the cue
  style, so its mapping moved, same behaviour); `script_twins.dart` split: the lighting enums' twins to
  `lighting/presentation/light_twins.dart`, `twin_enums_test.dart` imports both. Analyze clean, boundary check 0
  violations, format clean.
- T4 docs done: `theater.md` (level-2 diagram, parts table, internal layout, Lights paths, sizes and new marks:
  `stage` 6,829, `lighting` 3,011, `effects` 8,222, `looks` 1,567, `performance` 1,344, `theater` 21,017,
  `theater_game.dart` 1,211; `stage` revisited at ~9,000 with its screens as the next candidate, `lighting` at
  ~6,000), architecture §5 and §11, ADR-0023 amendment "the part `lighting`", effects catalog and ADR-0030 paths,
  `CLAUDE.md` (the parts line), `TASKS.md` (the plan's line and the shadows follow-up ticked; the glossary names no
  moved file), `docs/log.md`. Gates: full `flutter test` 4,673 passed (29 skipped), analyze clean, format clean,
  boundary check 0 violations, SPDX 0 missing, licences, website and store texts clean, OKF validator conformant.
- `/code-review` at medium effort on the branch: 2 findings. (1) confirmed and fixed: `FlatImages.plateArea` gave the
  plate's rectangle when the plate figure exists but its image is gone, while `render` paints paper then (a black
  frame around paper); it now returns null by `render`'s rule, with a test. (2) not fixed: "`flatPicture` uses the
  screen's current base, not the stored flat's recipe": every way a flat id reaches the theater (`StageSetScreenResolver`
  for a story's `ScreenBackdrop`, `stageSetShowImages` for a play-through) calls `flatOf` first, which repaints the
  flat when its recipe changed (one flat per slot), and stories store screen refs, not flat ids; `flatLights` follows
  the same rule since lights-and-toolkit. Checks after the fix: drawings rendering and stage sets tests 272 passed,
  analyze and format clean.
- Push intent: push `feat/lighting-part` (first push, with the two notes commits from the previous plan) and open the PR.
- Pushed: head c510d6b1, PR https://github.com/AlSherif/kritzel-theater/pull/227; CI run 51902244423, Platform run 51902244416, CLA 51902244654 (completed). Waiting for CI (the orchestrator watches it).
- Coordinator: the first platform run failed once in `cut_out_model_test` on the Android phone (the cut assist's 30 s limit on a slow emulator, code this plan doesn't touch); rerun of the failed jobs green.
- Done: merged as PR #227 (fe180c59) on 2026-12-26; the owner's device check (a sample story on a tall plate, a wide stage set's pan and travel, phone and tablet) is on the batch's list in `TASKS.md`. Not to be resumed.
