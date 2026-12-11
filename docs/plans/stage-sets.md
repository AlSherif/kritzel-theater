---
type: Plan
title: "Stage sets in stories: model, editor with roles, live layers, and the move of saved backdrops"
description: Implements ADR-0015's ownership move - stories gets its first drift database (stories.sqlite v1) with stage sets (title, setting, screens with a paper or plate base and placed figures carrying a role fixed/movable/actor, speaks or makes sounds, name, description and tags), a flat image per screen rendered by drawings' FlatImages and stored by stories, fixed figures that make sounds kept as live layers, the stage set editor and Stage sets tab in stories, try on stage with a stage set, and an idempotent import of the M2.5 saved backdrops through drawings' BackdropHandover with the suggested roles as starting roles; drawings loses saved backdrops and the composer.
tags: [plan, stories, drawings, stage-sets, drift, migration, adr, live-layers, m2.6]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T23:00:00Z }
contract_version: 3
plan_id: stage-sets
revision: 1
mode: detailed
baseline: 303046d
---
# Stage sets in stories

Ticket: none. TASKS.md, M2.6: "Stage sets". Owner decisions 2026-12-10 (FIRST_DRAFT.md, "Library and stage sets",
items 3, 6). Architecture: ADR-0015 (`docs/architecture/adr/0015-role-free-figures-and-stage-sets.md`) (written by
[background-plates](background-plates.md)). Batch plan 3 of 6, after [library-tabs](library-tabs.md) (the shell's
Stage sets tab gets its content here). Mode **detailed**: moved data ownership across two databases, a new drift
database with a versioned JSON column, a new port surface between `stories` and `drawings`.

## Outcome and scope
- **Outcome:** the family composes **stage sets** (UI "Kulisse" / "Stage set"): a title, a setting description and
  one screen with a base (a paper fill or a background plate) and placed figures. Each placed figure gets a role
  (**fixed**, **movable**, **actor**), a switch **"speaks / makes sounds"**, and its own name, description and tags.
  The Stage sets tab lists them (All / By drawing / By tag), with try on stage, edit, duplicate and edit, rename, tags
  and delete behind the parent gate. On stage, fixed silent figures are part of the flat image; actors, movable figures
  and fixed figures that make sounds are live (a fixed one never moves but gets the speaker cue). Every M2.5 saved
  backdrop reappears as a stage set with the same id, title, tags and look, its figures carrying their former
  suggested role as starting role.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of the editor and of a stage set on stage
  with a speaking fixed figure highlighted.
- **Non-goals:** several screens and tiles ([wide-stage-sets](wide-stage-sets.md); the format already holds them),
  stage set from an image ([stage-set-from-image](stage-set-from-image.md)), dropping roles from figures
  ([role-free-figures](role-free-figures.md); figures keep `suggested_role` until then and nothing here reads it except
  the handover), no story store (M4), no AI (M3/M4), no script format change.

## Repository and architecture
- `drawings` today (after plans 1–2): `SavedBackdrop`, `BackdropBase` (`PaperBase`, `DrawingBase` with
  `BaseFigureChoice` and the role-based `defaultChoice`), `LayoutItem`/`LayoutFill`/`LayoutLimits`
  (`scenery_layout.dart`), `BackdropFlats` + `BackdropRenderer` (`OpenCvBackdropRenderer`), `ActorRemover`,
  `StageBackdrop` (`DrawingStageBackdrop`, `SavedStageBackdrop`, `OriginalSetupBackdrop`), `originalSetup`,
  `BackdropComposerScreen` (`LayoutStage`, `FillPreset`), `BackdropsTab`, `TryOnStage`, tables `backdrops` and
  `backdrop_tags`, drawings origins `backdrop_image` and `without_actors`, `BackgroundPlates` (plan 1).
- `stories` today: no database; `domain/stage_preview.dart` (`buildPreviewScript`, `ShowFigure`),
  `presentation/{try_on_stage_screen.dart, preview_backdrops.dart, library_theater_images.dart, stories_tab.dart}`.
- `story_script`: `ImageBackdrop(DrawingRef)`, `Placement(role, at, facing)` (no scale), `ScaleStep` (0.5–2.0,
  duration > 0), `ScriptLimits.maxScenes = 3`, `maxCharacters = 4` (Q8). The theater plays a `DrawingRef` through
  `TheaterImages.drawing`.
- `build.yaml` registers only the `drawings` database; `drift_schemas/drawings/`.

### Model (binding, `lib/features/stories/domain/stage_set.dart`)
Pure Dart; uses `story_script` types only (`FigureRef`, `Facing`, `Fill`/`SolidFill`/`GradientFill`), never the
`drawings` barrel. Ids are extension types `StageSetId`, `ScreenId`, `PlacedFigureId` (random, like drawings'
`newRandomId`, own helper).
```dart
enum StageRole { fixed, movable, actor }
final class StageSet { StageSetId id; String? title; String? setting; List<StageScreen> screens;
  List<String> tags; DateTime createdAt, updatedAt; }
final class StageScreen { ScreenId id; ScreenBase base; List<PlacedFigure> figures; ScreenWay? way; }
sealed class ScreenBase {}            // PaperScreenBase(Fill fill) | PlateScreenBase(FigureRef plate)
enum ScreenDirection { left, right, up, down }
final class ScreenWay { ScreenDirection toward; List<ScreenBase> loop; int loopScreens; }
                                      // from the 2nd screen on; used by wide-stage-sets
final class PlacedFigure { PlacedFigureId id; FigureRef figure; double x, y, scale; Facing facing;
  StageRole role; bool makesSounds; String? name; String? description; List<String> tags;
  bool get isLive => role != StageRole.fixed || makesSounds; }
```
- **Limits (`StageSetLimits`):** screens 1..6 (owner, 2026-12-10; the script's `maxScenes` becomes 6 in
  [wide-stage-sets](wide-stage-sets.md)); this plan's editor makes exactly one; figures per screen ≤ 24; scale 0.1..3.0 for flattened figures and
  `ScriptLimits.minScale..maxScale` (0.5..2.0) for live ones (the editor clamps when a figure becomes live: a live
  figure reaches its size by a scale step, `Placement` has no scale); title and figure name ≤ 40 code points; setting
  ≤ 500; figure description ≤ 200; tags as drawings' rule (`TagLimits`: 30 chars, 20 per item) re-implemented in
  `stories/domain` with a test that it matches `normalizeTags`; x, y in 0..1. `way` is null on the first screen and
  set on every later one; its `loop` holds tile bases and `loopScreens` is 0 without a loop, else 1..8 (the
  screens scrolled, the tiles repeating in order; `ScreenDirection` is the stage set's own enum, mapped to the script
  at show time). The model and format hold the general shape (directions up and down, loops of up to three tiles),
  but until the M4 script format change the limits allow only `left` and `right` and at most **one** loop tile
  (`StageSetLimits.wayDirections`, `maxLoopTiles = 1`; trimmed batch, owner 2026-12-10: the script has no vertical
  `Pan`/`Travel` and one `Travel.tile`), so M4 widens two constants and needs no stage-set format bump. Violations
  throw `ArgumentError` (a stored `up` or a second tile reads as an error until then).
- **Defaults:** a newly placed figure is an **actor** with `makesSounds = true`, except a background plate placed as
  a figure (fixed, silent); turning a figure into an actor switches `makesSounds` on, turning it into fixed or movable
  switches it off (the family may switch it back). Name starts as the library figure's name, description and tags
  empty.

### Storage (binding)
- **`stories.sqlite` (drift, schema v1, `lib/features/stories/data/stories_database.dart`)**, registered in
  `build.yaml` (`stories:`), dumps in `drift_schemas/stories/`, helpers in `test/features/stories/generated/`:
  `stage_sets(id PK, title NULL, setting NULL, screens_json, screens_version INT, created_at, updated_at)`;
  `stage_set_tags(stage_set_id → stage_sets ON DELETE CASCADE, tag, PK(stage_set_id, tag))`;
  `stage_set_flats(id PK, stage_set_id → stage_sets ON DELETE CASCADE, screen_id, slot ('screen' or 'tile-0' … 'tile-2'),
  recipe_json, UNIQUE(stage_set_id, screen_id, slot))`. Files: `<documents>/stories/flats/<flatId>.jpg`. Foreign keys on, as in
  `drawings`.
- **`screens_json` version 1** (codec `data/stage_set_codec.dart`, like ADR-0006/0014: every key written, unknown
  or missing keys rejected, enums as fixed strings through one mapping, a newer version reads as an error): a list of
  `{"id", "base", "figures", "way"}`; base `{"type":"paper","fill":{…}}` or `{"type":"plate","figure":"<id>"}`;
  fill `{"type":"solid","argb":n}` or `{"type":"gradient","topArgb":n,"bottomArgb":n}`; figure `{"id", "figure",
  "x", "y", "scale", "facing":"left|right", "role":"fixed|movable|actor", "makesSounds", "name", "description",
  "tags"}`; `way` null or `{"toward":"left|right|up|down", "loop":[<base>…], "loopScreens": n}`.
- **Port `StageSetLibrary`** (`domain/stage_set_library.dart`, drift implementation in `data/`): `changes`;
  `stageSets()` newest first; `stageSet(id)`; `save(StageSet)` (create or replace; keeps `createdAt`, sets
  `updatedAt`); `setTags(id, tags)`; `delete(id)` (with flats and files); `allTags()`; flat storage
  `flatId(id, screenId, slot, recipeJson)` (null unless a flat for exactly this recipe exists), `storeFlat(id,
  screenId, slot, recipeJson, jpeg)` (replaces the previous flat of that slot), `flatBytes(flatId)`; `deleteAll()`.
  A flat survives edits that don't change its recipe (names, roles of live figures, tags, setting).

### Rendering and playing (binding)
- **`drawings` exports `FlatImages`** (replaces `BackdropFlats`; no storage): `render({LayoutFill? fill, FigureId?
  plate, required List<FlatImageItem> items})` → 2048 × 1152 JPEG; the plate (or the fill, or paper when the plate is
  gone) contained and centred on paper, then the items' sprites at their foot points with ADR-0012's display rule;
  items whose figure or sprite is gone are skipped.
- **`stories/domain/stage_set_flats.dart` (`StageSetFlats`)**: the flat of a screen = base + its fixed silent figures
  in list order; recipe JSON canonical (sorted keys); renders through the port `FlatPainter` (domain) implemented by
  `data/library_flat_painter.dart` on `FlatImages`; concurrent requests per slot share one run.
  `previewFlat(screen, alsoFlatten)` renders without storing (for cast overflow, below).
- **`stories/domain/stage_set_show.dart`**: `buildStageSetShow(set, flats, extras, texts)` → `StoryScript`: one scene
  per screen (this plan: one), `ImageBackdrop(DrawingRef(flatId))`; live figures become cast members in this order:
  actors, fixed that make sounds, movable, each in screen order, at most `ScriptLimits.maxCharacters` including
  extra figures; the rest are *overflow* and are painted into a preview flat. Live figures start placed
  (`Placement` with their facing; size by a start `ScaleStep`, `previewScaleDuration`); those that make sounds say
  hello with their stage set name, silent actors and movable figures wiggle; actors and movable bounce and exit at the
  end; fixed ones never move. Extra library figures enter as today.
- **`TheaterImages`:** `LibraryTheaterImages` becomes `StageTheaterImages`: a `DrawingRef` is first looked up as a
  stories flat (or an in-memory preview flat), then as a drawings drawing.
- **Try on stage:** `TryOnStageScreen({ShowChoice? choice})` with stories' own sealed `ShowChoice`: `PaperShow`,
  `ImageShow(drawingId)`, `OriginalSetupShow(drawingId)` (kept until role-free-figures removes it), `StageSetShow(id)`.
  The drawings `StageBackdrop` types go; `TryOnStage` becomes `void Function(BuildContext, DrawingId drawing, {bool
  originalSetup})`, wired in `lib/app`.

### Handover of saved backdrops (binding)
- **`drawings` exports `BackdropHandover`** (implemented in `data/` on the kept `backdrops`, `backdrop_tags` tables):
  `pending()` → `List<LegacyBackdrop>` (id, name, tags, createdAt, updatedAt, base, items), base `LegacyPaper(fill)`
  or `LegacyDrawing(drawingId, kept)`, where `kept` are the base drawing's figures whose choice is `keep` (explicit or
  by the old role default), each at its original place (the geometry of `originalSetup` applied to every figure, scale
  clamped to `LayoutLimits`); every kept figure and item carries its `StartingRole` (`actor`, `prop`, `scenery`) and
  `speaks` (read from the figure today; [role-free-figures](role-free-figures.md) switches the source to a snapshot);
  `finish(id)` deletes the row, its tags and its flat drawing (`backdrop_image`).
- **`stories/data/backdrop_import.dart` (`BackdropImport.run()`):** started when the stage set library is first used
  (like `MetadataBackfill`), one backdrop at a time: if a stage set with that id exists, only `finish`; otherwise build
  a one-screen stage set with the same id, title = name, tags, times: paper → `PaperScreenBase(fill)`; drawing →
  `PlateScreenBase` of `BackgroundPlates.refresh(drawing)` (paper if it returns null), kept figures first (behind),
  then the items with their ids; role actor → actor, prop → movable, scenery → fixed; `makesSounds` = actor and
  `speaks`; name = the figure's name; save, then `finish`. Idempotent and safe to stop between any two steps.
- **`drawings` loses:** `SavedBackdrop` and its port methods (`saveBackdrop`, `renameBackdrop`, `backdrops`,
  `backdrop`, `storeFlatImage`, `deleteBackdrop`, `setBackdropTags`), `BackdropBase`/`DrawingBase`/`PaperBase`
  exports, `BackdropFlats`, `StageBackdrop` and subclasses, `BackdropComposerScreen`, `BackdropsTab`; `allTags()`
  counts figure tags only; deleting a figure no longer edits backdrop items (stage sets tolerate missing figures).
  `backdrops` and `backdrop_tags` stay declared (empty after the import) until before the beta (TASKS.md follow-up).
  No `drawings` schema change.
- **Missing references:** a placed figure whose library figure is gone is skipped when rendering and playing and
  dropped when the editor saves (a note tells how many); a missing plate base renders as paper and the editor says so.

### Editor and tab (binding, `stories/presentation/`)
- **`StageSetEditorScreen`** (ported from the composer; the composer file is deleted): canvas 16:9 with the base and
  figures (drag, pinch, flip, front/back, remove; live figures marked with a small badge); "Base": paper presets or a
  background plate (plates first, then other figures); "Add figures": any figure (`figures(withPlates: true)`), by
  drawing or tag; for the selected figure: three big role tiles (Fixed / Movable / Actor, de "Fest" / "Beweglich" /
  "Spielt mit"), the switch "Speaks / makes sounds" (de "Spricht / macht Geräusche"), name, description, tags
  (drawings' exported `TagEditor`); stage set title and setting description. A hint when more than four figures are
  live ("A show casts four; the others stand still"). Save validates the limits. Phone portrait: panel below the
  canvas; tablet or landscape: side by side.
- **`StageSetsTab`** replaces drawings' `BackdropsTab` in `LibraryHomeScreen`: "New stage set", tiles with the first
  screen's flat image (or a live preview before it exists), views All / By drawing (the drawing of the first
  screen's plate; "Paper" otherwise) / By tag (drawings exports its `LibraryView`, view chooser and grouping helpers
  for reuse), actions as in the outcome.

### Diagram
```mermaid
flowchart LR
  tab["StageSetsTab (new)"] --> editor["StageSetEditorScreen (new, from composer)"]
  editor --> lib[("stories.sqlite v1 (new): stage_sets, tags, flats")]
  flats["StageSetFlats (new)"] -- "FlatPainter port" --> fi["drawings: FlatImages (changed from BackdropFlats)"]
  flats --> lib
  import["BackdropImport (new)"] -- "pending / finish" --> handover["drawings: BackdropHandover (new)"]
  import -- "refresh plate" --> plates["drawings: BackgroundPlates"]
  import --> lib
  try["TryOnStageScreen (changed)"] -- "buildStageSetShow (new)" --> theater["theater: TheaterScreen"]
```
Level-1 diagram: blocks and arrows unchanged; the `stories → drawings` arrow label becomes "figures, sprites,
plates, flat images, backdrop handover".

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Owner of stage sets and flats | `stories` (own drift DB and folder) | ADR-0015; flats stored by `drawings` would keep story data there | owner item 6 |
| Domain types | `story_script` types, own ids | keeps `stories/domain` free of the `drawings` barrel (Flutter widgets) | planner |
| Live layers | live figures are cast members placed by `onStage`; fixed ones get no motion | speaker cues need a cast member; no script change | owner item 3, repo |
| Live figure size | clamp to 0.5–2.0, start scale step | `Placement` has no scale; `Placement.scale` comes with the M4 script format change | owner 2026-12-10 (planner's recommendation) |
| Cast overflow (> 4 live) | no limit in the editor, a hint above four; the show casts the first four by role order, the rest painted still into a preview flat | Q8 caps the cast at four until M4 raises `maxCharacters` with its script format change | owner 2026-12-10 |
| Screens limit | 6, arranged as a path; the format holds ways left, right, up or down and loops of up to three tiles, the limits allow left/right and one tile until M4 | the owner wants about six screens and upward movement; a path covers rows and columns with one rule; vertical ways and multi-tile loops wait for the M4 script format change (trimmed batch), and a general format v1 spares a stage-set format bump then | owner 2026-12-10; path and general format: planner |
| Default role | actor + makes sounds; plates fixed | kids place figures to play with them; M3's AI suggests roles later | planner |
| Migration path | import through an exported handover, same ids, legacy tables kept empty | two databases can't migrate in one drift step; idempotent, crash-safe | planner |
| Drawing bases | automatic plate + kept figures at their original places | same look, and kept figures get roles | owner item 6, planner |
| Flat cache key | canonical recipe JSON per slot | edits of names, roles of live figures or tags keep the flat | planner |
| Original setup | kept as a stories `ShowChoice` until role-free-figures | it is role-based and replaced by stage-set-from-image | planner |

## Tasks
### T1 — stories database, model, codec, library
- Paths: `lib/features/stories/domain/{stage_set.dart, stage_set_library.dart}` (new), `data/{stories_database.dart,
  stories_database.g.dart, stories_database.steps.dart (if generated), stage_set_codec.dart, drift_stage_set_library.dart}`
  (new), `build.yaml`, `drift_schemas/stories/drift_schema_v1.json`, `test/features/stories/generated/`,
  `presentation/stories_providers.dart` (new: `stageSetLibraryProvider` on `stories.sqlite` and
  `<documents>/stories/`).
- Tests: model limits and defaults; codec round trip, rejects unknown/missing keys, unknown enums, `way` on the
  first screen or missing on a later one, a newer version; library rules (save keeps `createdAt`, delete removes flats and files, flat slot
  replace, recipe match, tags).
- Stop if: drift can't host a second database in this layout (report; don't merge the databases).

### T2 — Rendering port, show, theater images
- Paths: `drawings/domain/saved_backdrop.dart` → `flat_images.dart` (`FlatImages`, `FlatImageItem`; `BackdropRenderer`
  stays), `drawings.dart`; `stories/domain/{stage_set_flats.dart, stage_set_show.dart}` (new), `stage_preview.dart`
  (shared pieces), `stories/data/library_flat_painter.dart` (new), `stories/presentation/{library_theater_images.dart →
  stage_theater_images.dart, preview_backdrops.dart}`.
- Tests: flat recipe contains only fixed silent figures; recipe key stable; show casts by role order, caps at four,
  overflow flattened, fixed figure gets only a line, script validates (`validateScript`); `StageTheaterImages`
  resolves flats first; `FlatImages` on synthetic figures (plate contained on paper, missing plate → paper).

### T3 — Handover and import
- Paths: `drawings/domain/backdrop_handover.dart` (new: `BackdropHandover`, `LegacyBackdrop`, `StartingRole`),
  `drawings/data/drift_drawing_library.dart` (handover implementation; backdrop API removed), `row_codec.dart`,
  `drawing_library.dart`, `stage_layout.dart`, `drawings.dart`; `stories/data/backdrop_import.dart` (new),
  `stories_providers.dart` (start the import).
- Tests: drawings: `pending()` on a v7 database with a paper and a drawing backdrop (kept figures by explicit choice
  and by role default, original places, starting roles, tags), `finish` deletes row, tags and flat drawing; stories:
  import with a fake handover and fake plates (mapping, same ids, run twice, stop between save and finish, missing
  plate → paper).

### T4 — Editor, tab, try on stage, removal from drawings
- Paths: `stories/presentation/{stage_set_editor_screen.dart, stage_sets_tab.dart, stage_set_canvas.dart}` (new),
  `try_on_stage_screen.dart`, `stories.dart`; `lib/app/{library_home_screen.dart, app.dart}`;
  `drawings/presentation/{backdrop_composer_screen.dart, backdrops_tab.dart}` (deleted), `images_tab.dart`,
  `library_widgets.dart`, `tag_editor.dart` (exported), `drawings.dart`; `lib/core/l10n/app_{en,de}.arb`
  (stage set strings; backdrop strings removed).
- Tests (phone and tablet, portrait and landscape): editor (place, roles and defaults, makes-sounds switch, name,
  description, tags, title, setting, clamp on going live, hint above four live figures, save, missing figure note),
  tab (views, duplicate and edit, rename, tags, delete behind the gate), try on stage with a stage set. Remove or
  rewrite `test/features/drawings/saved_backdrop_test.dart` and the backdrop parts of drawings tests.
- Integration: rewrite `integration_test/stage_preview_test.dart` for stage sets (plate base from a scanned drawing,
  three figures as actor, movable and fixed-with-sounds, title and setting, save, duplicate and add a figure, try on
  stage, the fixed figure's line is spoken and it does not move: `TheaterProbe`); screenshots
  `stage-set-editor-<locale>`, `stage-set-stage-<locale>`.

### T5 — Docs
- `docs/architecture/architecture.md` §5 (arrow label, table rows: drawings owns figures and plates; stories owns
  stage sets, `stories.sqlite`; interfaces), §8 (database migrations: two databases; handover), §11 (stories busiest:
  stage sets as a possible seam), §12 (Stage set, Screen, Placed figure, Stage role, Live layer; Saved backdrop and
  Backdrop updated); `docs/modules/stories.md` (stage sets section, data model, invariants), `docs/modules/drawings.md`
  (backdrops section replaced by handover and `FlatImages`); `docs/log.md`; `TASKS.md` (tick; add "drop the legacy
  tables `backdrops`, `backdrop_tags` before the beta" under M5). `document-with-okf` impact check.

### T6 — Delivery
Branch `feat/stage-sets`. CLAUDE.md batch pipeline; close-out onto `feat/role-free-figures`.

## Verification
- Local gates from CLAUDE.md "Build & test" (both databases' generated code current; migration helpers for
  `stories` v1 and `drawings` unchanged), `python3 scripts/check_boundaries.py` (no new dependency; diagram labels
  only).
- CI: `checks`; `platform` Android phone + tablet; iOS nightly (pending in the PR).
- Manual (owner, pending): the owner's M2.5 saved backdrops on his iPhone appear as stage sets with the same look
  after updating; a speaking castle (fixed, makes sounds) glows while it talks.

## Authority
Edits to the paths in T1–T5, adjacent tests, generated files and l10n; the checks above. Agreed extensions: as in
[background-plates](background-plates.md), for branch `feat/stage-sets`. No dependency changes (drift is already a
dependency), no force push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; submitted for the owner's approval with the M2.6 batch.
