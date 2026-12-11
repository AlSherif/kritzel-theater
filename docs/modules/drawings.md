---
type: Module
title: drawings
description: Turns a photo of a drawing into named, cut-out figures and keeps them as the family's figure library.
tags: [module, core, extraction]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T18:00:00Z }
---

# drawings
**Responsibility:** Turns a photo of a drawing into named, cut-out figures and keeps them as the family's figure library.
**Owns data:** `drawings.sqlite` (drift, schema v7: drawings, figures with suggested role, name, speaks, orientation (view and heading), box and plate recipe (background plates, ADR-0015), saved backdrops, the family's tags on figures and backdrops, metadata of figures and drawings) and `<app documents>/drawings/` (cropped drawings, thumbnails, sprite PNGs, masks, background plate JPEGs) ([ADR-0004](../architecture/adr/0004-data-ownership.md)).
**Public interface:** `lib/features/drawings/drawings.dart`: the `DrawingLibrary` port (drawings, figures, saved backdrops and their flat images, tags (`setFigureTags`, `setBackdropTags`, `allTags` with `TagCount`, `TagLimits`), bytes, deletes, a `changes` stream) reached through `drawingLibraryProvider` (Riverpod); the domain types `Drawing` (`DrawingOrigin`: `Scanned`, `WithoutActors`, `BackdropImage`), `Figure`, `FigureDraft`, `SuggestedRole` (actor, prop, scenery; with `normalizeSpeaks`), `FigureOrientation` (`FigureView` side/top/front/none plus a heading in degrees, [ADR-0012](../architecture/adr/0012-figure-orientation.md)), `StageFacing` (the look wanted on stage) with the display rule `displayPose` (`DisplayPose`), `PixelBox`, `SavedBackdrop` (`BackdropBase`: `PaperBase`, `DrawingBase` with `BaseFigureChoice`), `LayoutItem`, `LayoutFill`; the ids `DrawingId`, `FigureId`, `BackdropId`, `BackdropItemId` (`stories` maps them to `DrawingRef`/`FigureRef` with the same string, as `drawings` must not import `story_script`); the scan flow: `ScanScreen`; the library's tab bodies `FiguresTab`, `ImagesTab` and `BackdropsTab` (hosted by the app shell's `LibraryHomeScreen`, which passes a `TryOnStage` callback so a tab can open a show in `stories` without depending on it), the ports `PhotoSource`/`PickedPhoto` and `PaperScanner` with `photoSourceProvider` and `paperScannerProvider` (tests override them), `PaperCorners`, `PaperPoint`, `PaperDetection`; segmentation: the `Segmenter` port with `segmenterProvider`, `Candidate`, `Mask` and `maxCandidates`; backdrops: `ActorFreeBackdrops` (`actorFreeBackdropsProvider`), `BackdropFlats` (`backdropFlatsProvider`, [ADR-0013](../architecture/adr/0013-saved-backdrops.md)), `StageBackdrop` (`DrawingStageBackdrop`, `SavedStageBackdrop`, `OriginalSetupBackdrop`), `originalSetup` with `SetupFigure`, `autoArrange`, `StageFrame`; widgets `FigureSprite` and `DrawingThumbnail` for other modules' screens. The figure review (`FigureReviewScreen`) and the backdrop editor are internal: the scan summary and the library open them. The `.story` figure import comes with M5.
**Depends on:** `ai_access` (naming figures, through its own `FigureNamer` port); device camera and photo picker (`image_picker`); OpenCV (`opencv_dart`, built from source, [ADR-0008](../architecture/adr/0008-opencv-from-source.md)).
**Invariants:** masks always come from on-device CV, never from the LLM; only the cropped paper area is sent for naming, never the raw photo (Q7); the uncropped photo is never stored: it is read once and its temporary file deleted when its crop step ends; the family can edit every name and suggested role; a scanned drawing is never overwritten, and each figure keeps its box in the drawing's pixels plus its mask, so the original setup can always be rebuilt; the suggested role and `speaks` are suggestions that never limit where a figure is used: the story's script decides who acts, and saved backdrops take any figure ([ADR-0011](../architecture/adr/0011-figures-with-suggested-roles.md)); only a suggested actor speaks; a saved backdrop's flat image is a snapshot of its recipe, and the stage plays only that image ([ADR-0013](../architecture/adr/0013-saved-backdrops.md)).
**Internal layout:** `domain/` ids, `Drawing`, `Figure` with the name and speaks rules, `LayoutItem`/`LayoutFill` with their limits (`scenery_layout.dart`), `SavedBackdrop`, `BackdropBase`, the `BackdropRenderer` port and `BackdropFlats` (`saved_backdrop.dart`), the `DrawingLibrary` port, `PaperCorners` (ordering, convexity, inset fallback, quarter turns, straightened size) the scan ports in `scan_ports.dart`, `Mask` and `Candidate` (`mask.dart`), the `Segmenter` port, the review's mask rules (`mask_ops.dart`), pre-sort, `ReviewSession` with undo/redo (`review.dart`), the `FigureCutter` port (`review_ports.dart`), the `ActorRemover` port and `ActorFreeBackdrops` (`actor_free.dart`), `PlateRecipe`, `BackgroundPlates` and `platesFirst` (`background_plates.dart`), the tag rules and the library views' grouping (`tags.dart`: `normalizeTags`, `countTags`, `groupByTag`, `groupByDrawing`), `FigureOrientation`, `StageFacing` and the display rule (`figure_orientation.dart`), auto-arrange, original setup and `StageBackdrop` (`stage_layout.dart`) (later: port `FigureNamer`); `data/` `DrawingsDatabase` (drift tables and migrations, generated `drawings_database.g.dart` and `drawings_database.steps.dart`, committed), `DrawingFiles`, `inspectDrawing` (size and thumbnail with the engine's codecs), `row_codec.dart` (rows ↔ domain, backdrop base and item JSON), `DriftDrawingLibrary`, `PickerPhotoSource` (`image_picker`), `OpenCvPaper` (paper finding and straightening in `Isolate.run`), `OpenCvSegmenter` and `spriteFor` (segmentation and sprites in `Isolate.run`), `OpenCvFigureCutter` (working image, GrabCut, sprites and mask PNGs for the review, in `Isolate.run`), `OpenCvActorRemover` (hole filling: Telea, the exemplar fill of `exemplar_fill.dart` and the fade of `pale_fill.dart`, in `Isolate.run`), `PlateBackfill`, `MetadataBackfill`, `OpenCvBackdropRenderer` (flat images, in `Isolate.run`) (later: AI namer on top of `ai_access`); `presentation/` the providers (also `figureCutterProvider`, `actorRemoverProvider`, `backdropRendererProvider`), `ScanScreen`, `CornerEditor`, the library tab bodies `FiguresTab`, `ImagesTab`, `BackdropsTab` and their shared pieces `library_widgets.dart` (`LibraryLoader`, `LibraryView` with the per-tab view providers, view chooser, section helpers, `TryOnStage`), `FigureSheet`, `TagEditor`, `BackdropComposerScreen` (the backdrop editor) with `LayoutStage`, `DrawingThumbnail`, `FigureSprite`, the review: `FigureReviewScreen`, `ReviewController`, `ReviewCanvas`, `RolesPanel` (with `OrientationChoice`), `RoleTiles` and `ChoiceTile` (`role_tiles.dart`, with the role icons and labels), `ReviewFigureThumb` (`figure_thumb.dart`).

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).

## The library
`DrawingLibrary` keeps any number of drawings, the figures cut out of them and saved backdrops, and survives app
restarts. Every cut-out is a figure ([ADR-0011](../architecture/adr/0011-figures-with-suggested-roles.md)): its
`SuggestedRole` (actor, prop, background element) and `speaks` are what the family (later the AI scan) marks it as,
input for pre-sorting, pre-selection, the default actor-free backdrop and the AI, never a limit on where it is used;
the story's script alone decides who acts. Rules (domain): a figure name is trimmed, empty becomes null, and it is cut
to 40 code points; only a suggested actor speaks, a new actor speaks unless told otherwise, and suggesting a figure as
a prop or background element clears the flag (suggesting one as an actor lets it speak again, like a new one); a saved backdrop has at most 24 items, each with a stable id, x
(centre) and y (foot line) in 0..1 and a scale of 0.1–3.0, the conventions of `story_script`'s `BackdropItem`; ids are
128-bit random hex strings from `Random.secure()`.

### Background plates (ADR-0015)
A *background plate* is a figure showing its whole drawing with figures painted out and the holes filled from their
surroundings ([ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md)). `Figure.plate` is a
`PlateRecipe`: `AllCutOutsRemoved` (the drawing's *automatic* plate, exactly one per scanned drawing, re-rendered under
the same id whenever the drawing's cut-outs are saved, deleted only with its drawing: `deleteFigure` throws) or
`ChosenRemoved(ids)` (made on request, a snapshot, deletable). A plate's box is the whole drawing, its sprite an opaque
JPEG (`sprites/<id>.jpg`, q92, no mask: `maskBytes` is null), its view `none`; until plan default-roles it is
stored with the role `scenery` and `speaks = false` (then default role `fixed`, silent). `figures()` lists plates only with `withPlates: true`, so the
review, actor-free backdrops, the composer, the original setup and try on stage keep seeing cut-outs only;
`saveFigures` replaces cut-outs and keeps plates. `storePlate(drawing, jpeg, recipe, replace:)` stores a plate (an
upsert: a replaced plate keeps its id, name, tags and description; an `AllCutOutsRemoved` plate without `replace`
replaces the drawing's automatic one, so there is never a second) and measures it like a figure whose pixels are all
opaque. `BackgroundPlates` (domain service) paints them with the `ActorRemover`: `refresh(drawing)` (the automatic
plate; a drawing without cut-outs gets its image), `preview(drawing, removed)` (JPEG bytes, nothing stored) and
`makePlate(drawing, removed)` (a `ChosenRemoved` plate, or the automatic one if every cut-out is removed; null and
nothing stored if none of `removed` would be painted out); concurrent calls for the same drawing and figures share one
run; figures that change while painting are read again, and a run checks them once more *after* storing and paints and
stores again if they changed (at most 3 attempts), so the plate stored last always matches the cut-outs, also when the
backfill's instance stored an older one meanwhile. The review calls `refresh` after every save that changed something,
and the library after deleting a cut-out, both without waiting (a failure is left to the backfill). A plate keeps its
role, `speaks` and view: `updateFigure` changes only its name;
`PlateBackfill` (started by `drawingLibraryProvider`, before the metadata backfill) makes the automatic plate of every
scanned drawing that has none, one at a time, idempotent and stoppable.

**Hole filling** (`OpenCvActorRemover`; `ActorRemover` contract: filled from the surrounding pixels, no colour
assumed): the union of the figures' masks is dilated by 4 px; each connected hole whose distance-transform maximum is
at most 6 px (a stroke, a narrow figure) is inpainted by Telea (radius 5); a larger hole gets a patch-based exemplar
fill (`exemplar_fill.dart`, after Criminisi): on a working copy of a window about three times the hole's box (long side
at most 768 px, hole at most 6000 px) it is filled from the rim inward with 9 × 9 patches in the order confidence ×
strength of the edges running into the hole, each copied from the best-matching known patch in the window (masked
`cv.matchTemplate`, `TM_SQDIFF`; never from a hole; first in scan order on ties); the source offsets are applied at
full resolution; then the thin holes and any leftover pixels are inpainted by Telea, and last the rim is smoothed by a
2 px Telea pass (so it reads no actor pixels). A hole that would exceed `exemplarWorkBudget` (compared
candidate positions, deterministic, set from the host measurements) falls back to Telea. Last, every hole (thin ones
too) is faded (`pale_fill.dart`, owner 2026-12-11): deep inside, a pixel is the smooth colour of the surroundings (the
holes inpainted by Telea on a copy with a long side of 256 px, blurred and scaled back) plus `keptFillTexture` (35 %)
of the fill's detail (the fill minus its Gaussian blur, sigma 0.4 % of the long side); toward the rim it ramps back
to the plain fill over 1.2 % of the long side (at least 6 px), so copied line snippets fade into a soft background
without a seam. Pixels outside the dilated mask stay; the output is deterministic. Every Mat is disposed in a `finally` once its pixels are copied into Dart
memory. Results and known failures: [background fill](../evaluations/background-fill.md).

**Tags** are the family's own words for organising figures and saved backdrops ("knights", "Oma's visit"), kept
apart from descriptive metadata (M3) and never sent anywhere. Rules (domain, `tags.dart`): a tag is trimmed, inner
whitespace collapsed to one space, cut to 30 code points, an empty one dropped; an item's tags are unique
case-insensitively (the first spelling wins), at most 20 (the first ones), and read back sorted alphabetically
(case-insensitive, a letter with a diacritic next to its base letter: Äpfel before Oma).
Across items, tags that differ only by case count as one (`allTags`, the view by tag), named by the spelling that sorts
first. `setFigureTags` / `setBackdropTags` replace an item's tags (an unknown id throws); a backdrop's tags are not
part of its recipe (`updatedAt` and the flat image stay), an edit keeps them and a copy starts without. Deleting an item
deletes its tags. Drawings have no tags.

**Metadata** ([ADR-0014](../architecture/adr/0014-figure-and-drawing-metadata.md)) describes a figure or drawing; no app
rule acts on it, and it is kept apart from the fields (name, suggested role, `speaks`, orientation, box) and from the
tags. `figureMetadata(id)` / `drawingMetadata(id)` return a `FigureMetadata` / `DrawingMetadata` (null until something is
stored) with two sections: `measured`, measured on the device and recomputable, and `description` (`FigureDescription`:
what, category, attributes, colour words; `DrawingDescription`: title, themes, style, mood; each with `source` ai or
family and `editedByFamily`), declared for the M3 AI scan and written by nothing yet (no setter before M3).
- **Measured look** (`MeasuredLook`): up to three main colours (`ColourShare`: ARGB, share 0..1, `ColourWord`), the
  brightness (mean CIE L*, 0..100) and the size (`areaShare`: opaque area / drawing area; `heightShare`: box height /
  drawing height). A drawing's `MeasuredDrawing` has the colours of its ink, the brightness of the whole sheet, the
  paper colour (`paperArgb`) and `inkShare`.
- **Rules** (`domain/colours.dart`, `data/opencv_metadata.dart`): a figure's colours come from its sprite's opaque
  pixels (alpha ≥ 128) except those within CIE76 12 of the paper colour; the paper colour is the median of each channel
  over the pixels outside the segmenter's ink map, on a copy of the drawing with a long side of 1024 px; a drawing's
  colours come from its ink pixels. Colours are a deterministic k-means in Lab (k = 3, seeded with the fullest 12-unit
  Lab cells at least 20 apart, fewer for fewer distinct colours, at most 12 rounds) on at most 40 000 sampled pixels;
  a cluster below 8 % is dropped, the rest sorted by share, each shown as its mean sRGB. A colour word is the word of
  the nearest of a few reference shades per word in Lab (eleven words: red, orange, yellow, green, blue, purple, pink,
  brown, black, grey, white), localized only for display. Metadata holds no image data.
- **When:** in the cutter's isolate run when figures are saved (`FigureCut.look` → `FigureDraft.measured`), when a
  drawing is added (`DriftDrawingLibrary.onDevice` passes the OpenCV measurer; a failed measurement stores nothing),
  and by `MetadataBackfill`, which `drawingLibraryProvider` starts when the library is first used: per drawing (oldest
  first, never a flat image) it measures the drawing and those of its figures (from their stored sprites) without a
  measurement of the current rules (`measuredVersion`) in one background isolate run, stores each drawing's results on
  their own and only where still missing and only for a figure whose box and sprite are still the measured cut's (so a
  newer save or re-cut is never overwritten), skips a drawing that fails (tried again at the next start) and stops
  between drawings when the library closes. Raising `measuredVersion` re-measures everything.
- **Kept across saves:** `saveFigures` re-inserts the kept figures' descriptions (its delete takes them along by
  cascade) and writes each draft's measurement; a draft without one is measured by the backfill at the next start.
- **Shown:** the figure sheet shows up to three swatches with their colour words.

`saveFigures(drawing, drafts)` replaces that drawing's figures in draft order; a draft with an id keeps that figure
(and its creation time), the others are deleted with their files; `deleteFigure(id)` deletes one. Deleting a figure
removes it from every saved backdrop's items (the flat image stays: a snapshot); changing a figure's suggested role never touches backdrops. Saving a drawing's figures,
deleting one of its actors or changing whether a figure is an actor (`SuggestedRole.isActor`: actor or prop) deletes the drawing's actor-free versions (see Backdrops). Deleting a drawing deletes its figures and every `WithoutActors` drawing derived from it (with
their figures), and the saved backdrops based on it with their flat images. `deleteAll()` empties the database and the folder. Every write emits on `changes`. Invalid input (an
unknown id, a box outside its drawing, a backdrop item of an unknown figure, a drawing base that is not a scanned drawing, bytes that are not a readable JPEG) throws an `ArgumentError`.

### Data model
```mermaid
erDiagram
  DRAWINGS ||--o{ FIGURES : "cut out of"
  DRAWINGS ||--o| DRAWINGS : "WithoutActors source"
  BACKDROPS }o--o{ FIGURES : "items (JSON) refer to"
  FIGURES ||--o{ FIGURE_TAGS : "tagged"
  BACKDROPS ||--o{ BACKDROP_TAGS : "tagged"
  FIGURES ||--o| FIGURE_METADATA : "described by"
  DRAWINGS ||--o| DRAWING_METADATA : "described by"
  DRAWINGS |o--o{ BACKDROPS : "drawing base (source_drawing_id)"
  BACKDROPS |o--o| DRAWINGS : "flat image (flat_drawing_id)"
  DRAWINGS {
    string id PK
    int width_px
    int height_px
    string origin
    string source_id
    datetime created_at
  }
  FIGURES {
    string id PK
    string drawing_id FK
    string suggested_role
    string name
    bool speaks
    string view
    int heading_deg
    int box_x
    int box_y
    int box_w
    int box_h
    datetime created_at
  }
  BACKDROPS {
    string id PK
    string name
    string base_json
    string items_json
    string flat_drawing_id FK
    string source_drawing_id FK
    datetime created_at
    datetime updated_at
  }
  FIGURE_TAGS {
    string figure_id PK
    string tag PK
  }
  BACKDROP_TAGS {
    string backdrop_id PK
    string tag PK
  }
  FIGURE_METADATA {
    string figure_id PK
    string measured_json
    int measured_version
    string description_json
    string description_source
    datetime updated_at
  }
  DRAWING_METADATA {
    string drawing_id PK
    string measured_json
    int measured_version
    string description_json
    string description_source
    datetime updated_at
  }
```
`figures.drawing_id`, `drawings.source_id`, `backdrops.source_drawing_id`, `figure_tags.figure_id`, `backdrop_tags.backdrop_id`, `figure_metadata.figure_id` and `drawing_metadata.drawing_id` cascade on delete (so `saveFigures`, which deletes and re-inserts a drawing's figures, writes the kept figures' tags and descriptions again, and a backdrop's recipe is saved with an upsert, not a replace), `backdrops.flat_drawing_id` is set null (foreign keys are switched on when the database
opens). Stored strings are fixed names, not Dart identifiers: origin `scanned`/`without_actors`/`backdrop_image`, suggested role
`actor`/`prop`/`scenery` (through one mapping in `row_codec.dart`, so a value can be added), view `side`/`top`/`front`/`none` with `heading_deg` (side 0 or 180, top 0..359, else null; one mapping, a combination the model doesn't allow reads as side/0), a backdrop's base JSON (`paper` with its fill, or `drawing` with `choices` `keep`/`remove` per figure id; an unknown choice is rejected, not read as a default), an item's `id` and `facing` `left`/`right` (the look wanted on stage); times are ISO-8601 text in UTC. Figures list in save order,
drawings and backdrops newest first.

Files under `<app documents>/drawings/`: `drawings/<id>.jpg` (the cropped, straightened drawing, JPEG q90, long side ≤ 2048 px),
`thumbs/<id>.png` (long side 512 px, PNG because `dart:ui` has no JPEG encoder), `sprites/<id>.png` (RGBA, box size)
and `masks/<id>.png` (8-bit alpha, box size). Files are written to a unique temporary name and renamed: a new
drawing's files before its row is written, a figure save's sprites and masks only after its rows are committed (a
failed save changes no file), and files are deleted after their row is gone; so a crash leaves at most an unreferenced
or stale file, never a half one, and a row whose file is missing reads as null bytes (placeholder), never as an error. The database is opened lazily by drift's
`NativeDatabase` in a background isolate, with `PRAGMA temp_store = MEMORY` (the system temp folder may be out of reach
in the app sandbox). The generated code is regenerated with `dart run build_runner build` and CI fails when it is
stale.

**Migrations.** A schema change raises `schemaVersion` and adds a step to the `stepByStep` migration in
`drawings_database.dart` (foreign keys are off during the upgrade, on again in `beforeOpen`), then
`dart run drift_dev make-migrations` (configured in `build.yaml`) dumps the new schema to
`drift_schemas/drawings/drift_schema_v<n>.json` and regenerates `drawings_database.steps.dart` and the test helpers in
`test/features/drawings/generated/`. `test/features/drawings/migration_test.dart` validates every upgrade against the
dumps and checks the data of each step. v1 → v2 (ADR-0011): the `figures` table is rebuilt; `kind` becomes
`suggested_role` (`character` → `actor`) and `can_speak` becomes `speaks`; rows and their save order are kept. v2 → v3
(ADR-0012): the `figures` table is rebuilt; `facing` becomes `view` + `heading_deg` (`right` → side/0, `left` →
side/180); layout items keep their `facing`. v3 → v4 (ADR-0013): every `scenery_layouts` row becomes a `backdrops` row
with a paper base (its fill), the same id, name, items (each given a new item id) and creation time, no flat image yet
(rendered on first use); the old table is dropped. v4 → v5: the empty tables `figure_tags` and `backdrop_tags` are
created. v5 → v6 (ADR-0014): the empty tables `figure_metadata` and `drawing_metadata` are created; the backfill fills
them. v6 → v7 (ADR-0015): `figures` gets `plate` (null for a cut-out, `all` or `chosen`; one mapping in
`row_codec.dart`, unknown text rejected) and `plate_removed_json` (the removed figure ids of a `chosen` plate); existing
rows are cut-outs; the plate backfill makes the automatic plates. Metadata sections are versioned JSON read by `metadata_codec.dart` (every key written, unknown or missing keys
rejected; `measured` by `measured_version`, `description` by its `version` key); a section it can't read (newer) reads
as absent and is not overwritten.

## Scanning drawings
The start screen and the library's Images tab open `ScanScreen`: "Take a photo" (system camera) or "Choose photos" (system photo picker, up to 10
at once, no full photo-library access because no metadata is requested). Each photo gets its own crop step: OpenCV
looks for the sheet, the family drags the four corners (56 dp handles, a magnifier above the finger, a shake when a
move would make the quadrilateral non-convex), can reset them, turn the drawing a quarter (the arrow on the top side
moves one side clockwise) or skip the photo, and saves. The session ends with the drawings saved in it ("Scan more" or
"Done"). Each saved drawing is a `Drawing` with origin `Scanned`; the library's Images tab shows them newest first.

```mermaid
sequenceDiagram
  actor Family
  participant Scan as ScanScreen
  participant Src as PhotoSource
  participant CV as OpenCvPaper
  participant Lib as DrawingLibrary
  Family->>Scan: camera / gallery
  Scan->>Src: takePhoto() / pickPhotos()
  Src-->>Scan: photo bytes (temp file)
  Scan->>CV: findPaper(photo)
  CV-->>Scan: corners
  Family->>Scan: drag corners, rotate, next
  Scan->>CV: straighten(photo, corners)
  CV-->>Scan: cropped JPEG
  Scan->>Lib: addDrawing(jpeg)
  Scan->>Src: delete temp file
```

**Paper finding** (`findPaper`, data, in a background isolate): the photo is decoded upright (EXIF orientation applied),
reduced to a long side of 1000 px and turned into "paperness" (HSV value minus saturation: white paper high, wood and
dark tables low). Candidates come from Canny edges and from two Otsu thresholds (strokes vs. paper, then paper vs. a
light table) with the strokes closed away; each contour's convex hull is simplified to four corners. The largest
convex quadrilateral that covers 20–95 % of the photo and whose inner edge band is clearly more paper-like than the
band outside it wins. Without one, a sheet that fills the frame except for thin table strips is trimmed: per side, the
depth of the run of coloured pixels (blurred HSV saturation > 40: wood is coloured, shaded paper stays grey) from each
border pixel inward, at most 12 % of the long side; a side where at least 40 % of the border starts such a run gets a
line fitted through those depths (a slanted strip or a wedge), the other sides a 1 % inset, and the corners lie where
the lines meet (`found`). Otherwise the whole photo with a 3 % inset is used (sheets that fill the frame). The corners are
ordered top left, top right, bottom right, bottom left (domain rule). The editor shows a 1600 px preview made from the
same decoded pixels, so corners and preview always agree.

**Straightening** (`straighten`): a perspective warp to a rectangle whose width follows the longer of the top and
bottom sides and whose height the longer of the left and right sides, capped at a long side of 2048 px; turning
changes only the corner order. The lighting is flattened by dividing every channel by the sheet's paper colour
(on a small copy: a local maximum over a third of the sheet, which removes strokes and even large painted areas, then
a strong blur, scaled back up), so the paper becomes near-white and shadows fade while paint keeps its colour. The result is encoded as JPEG q90, which drops all metadata (EXIF, location), and stored with `addDrawing`.

**Privacy:** nothing leaves the device; the uncropped photo is only held in memory during its crop step and the
picker's temporary file is deleted when the step ends (saved, skipped, unreadable or the screen closed); no image is
logged. iOS asks for the camera and the photo library with localized purpose strings (`InfoPlist.strings`, de and en);
Android uses the system photo picker and the camera intent.

## Finding figures (segmentation)
`Segmenter.segment(drawingJpeg)` returns the figure candidates of a saved drawing, largest first, at most 24; an empty
sheet gives none. A `Candidate` is a `PixelBox` in the drawing's pixels, a `Mask` of the box's size (pure Dart, 0/255
per pixel, with area, bounds, union, crop and scale; the review's mask tools build on it) and `fromSplit` when it came
from splitting touching figures (the review points these out). `spriteFor(drawing, candidate)` cuts the RGBA sprite
PNG (alpha = mask) the same way for found and edited masks. `OpenCvSegmenter` runs on the device in a background
isolate; masks never come from an LLM.

```mermaid
flowchart LR
  J[cropped drawing JPEG] --> I[ink map: adaptive threshold + saturation]
  I --> C[close gaps] --> F[fill holes: silhouettes]
  F --> K[components: drop specks, merge small, drop border junk]
  K --> S{touching? distance transform peaks + solidity}
  S -- one peak --> O[candidates]
  S -- two or more --> W[watershed split] --> O
  O --> P[sprites + masks]
```

**Pipeline** (data, at a long side of at most 1024 px; masks are scaled back up and their boxes fitted):
1. *Ink map:* darker than the neighbourhood (adaptive mean threshold, block 1/30 of the long side, offset 12), or
   coloured (HSV saturation ≥ 55, so paint without an outline counts), or clearly darker than the paper (90 grey levels
   below its 90th-percentile brightness); specks below 0.02 % of the area removed.
2. *Bridge gaps:* morphological close with an ellipse of 0.8 % of the long side.
3. *Silhouettes:* every hole is filled, so an outlined figure with an unpainted inside becomes solid, except a hole
   around an island of at least 1 % of the area (an enclosure or a frame drawn around other figures stays a ring).
4. *Components:* those below 0.2 % of the area are dropped; one below 1 % joins the larger component it is nearest to
   within 2 % of the long side (detached eyes, whiskers); a component touching three or more image borders (within the
   closing's radius, which erodes along the border) is dropped as paper or table remains only if it is edge-shaped: at
   least 60 % of it lies in the 5 % band along the borders, or it fills less than 15 % of its box. A large figure
   filling the page is kept.
5. *Split touching figures:* a component less solid than 0.9 (area / convex hull) with two or more distance-transform
   peaks (above 0.45 × its largest distance, at least 0.15 × its box diagonal apart) is split by a watershed seeded at
   the peaks. Its relief is the blurred outline map (grey below 0.35 × the paper's brightness; weight 0.8) plus the
   inverted distance (0.2), so each figure floods up to its own outline (`data/outline_relief.dart`, shared with the
   review's seed taps). The silhouette then falls into regions bounded
   by outlines, and each region without a peak joins the peak it is bound to most strongly (cheapest path through
   neighbouring regions, cost 1000 / shared outline pixels): a hedgehog's belly stays with its spiky back even where it
   touches the owl beside it. A region holding several peaks (a pencil outline with gaps) keeps the watershed's
   assignment. Parts below 10 % of the component (or 1 % of the area) join the neighbour they share most boundary with;
   neighbouring parts that are both painted (mean Lab chroma ≥ 10) in nearly the same colour (Lab distance < 20) are
   one figure (a fox's head and body). With two or more parts left, they are candidates with `fromSplit`.
6. *Output:* sorted by mask area, capped at 24.

**Quality bar** (plan [figure-segmentation](../plans/m2-capture-extract-6-figure-segmentation.md)), checked on the host against a synthetic
set with exact masks (`test/fixtures/drawings/`): separate figures are each found with IoU ≥ 0.85 and none is
missing; touching pairs are split in two with IoU ≥ 0.7 in at least 80 % of cases; noisy sheets give the right count
±1. At the time of writing: separate 0.97–0.99, touching 20 of 20 (IoU mostly ≥ 0.9), noisy counts exact. The six
real photos (`test/fixtures/drawings/real/`, ground truth in `expected.json`, plan
[segmentation-refinement](../plans/m2.5-figure-model-library-3-segmentation-refinement.md)) are measured: paper corners within 3 % of the photo's
long side (full-frame sheets 4 % with the inset), *ideal* (a candidate with box IoU ≥ 0.7 holding no other actor's
seed) reported per photo, *acceptable* (after seed taps, a part with box IoU ≥ 0.6 holding only its own seed) asserted
for every actor except the known gaps listed with their numbers in the photos' README, measured with one tap per actor
(A) and with an extra tap on each background element merged with an actor (B). At the time of writing: ideal 1/18,
acceptable A 5/18, B 6/18. Colour and
stroke-width cues were measured and left out (they raised no count).
**Time bound:** a 2048 px drawing should segment in under 3 s on the CI simulators and emulators; the integration
test fails above 10 s and reports the measured time.

## Reviewing figures
After a scan session, "Find figures" on the summary opens the review of the session's drawings, one after another
("Next" saves and goes on, the last "Save" closes it); in the library, a drawing's "Edit cut-outs" opens its review. A drawing with saved
figures loads them for editing (masks from their PNGs) instead of segmenting again; "find figures again" in the menu
replaces them with fresh candidates (one undo step); a fresh figure that overlaps one already there by half or more
(IoU) keeps its library id and role. A saved figure whose mask file is missing is rebuilt from its sprite's alpha; if
neither can be read, the drawing doesn't open (rather than dropping that figure on save) and offers "Try again" and
"Skip" (on to the next drawing). Leaving with unsaved changes (back, system back) asks "Save", "Discard" or "Cancel";
the session is clean when its history step is the one loaded or last saved, so undoing back to it counts as no change.
Every successful save re-renders the drawing's automatic background plate in the background.

**"Cut more from this image"** (`FigureReviewScreen(drawings: [d], mode: ReviewMode.more)`, from the drawing's action
sheet above "Edit cut-outs"): the drawing's saved cut-outs are shown as dimmed, numbered references outside the
session (never saved, deleted or changed); the session starts with fresh candidates minus those whose mask overlaps a
saved figure with IoU ≥ 0.8 (`withoutExisting`); every tool works as in "Edit cut-outs", plus **"Copy in"**, which
turns a tapped reference into a new figure with the same mask, name and role (not linked to it), so it can be merged
with other parts into a combined figure. The title says "Cut more" and the save button "Add figures"; save calls
`addFigures` with the session's figures (none: nothing is saved), which appends them and leaves the existing figures,
their tags, metadata and the backdrops untouched (the drawing's actor-free version is deleted, as on every save).
Plan [background-plates](../plans/m2.6-library-stage-sets-1-background-plates.md).
Plans [figure-review](../plans/m2-capture-extract-7-figure-review.md), [review-removed-parts](../plans/m2.5-figure-model-library-2-review-removed-parts.md).

```mermaid
stateDiagram-v2
  [*] --> Loading: open drawing
  Loading --> Editing: segment (new) or load saved figures
  state Editing {
    [*] --> Select
    Select --> Merge
    Select --> CutLine
    Select --> Brush
    Select --> Lasso
    Select --> Refine: GrabCut
    Merge --> Select
    CutLine --> Select
    Brush --> Select
    Lasso --> Select
    Refine --> Select
  }
  Editing --> Roles: tap figure info
  Roles --> Editing
  Editing --> Saving: save
  Saving --> [*]: next drawing or library
```

**Canvas:** the drawing with each figure's outline in its own colour (a ten-colour kid-friendly palette), selected
figures filled half-transparent, a scissors badge on figures from an automatic split ("check the cut" in the hint line
while one is selected). Zoom to 8× and pan with two fingers (`InteractiveViewer`); every tool works in image
coordinates, so zooming gives detail. Masks are edited over the whole drawing at a working size (long side ≤ 1024 px)
and scaled up to the drawing's pixels on save.

**Tools** (one active at a time; big icon buttons with labels, a vertical rail in landscape, a scrolling row in
portrait): *Select* (tap to select or deselect, several at once; a tap on paper clears), *Merge* (two or more selected →
one figure; the largest keeps its role and library id), *Cut* (a line across a figure: the line widened by 2 px to each
side is removed, the rest falls into connected parts, the removed pixels go back to the part they touch, parts under
1 % of the figure merge back; it acts on the selected figure or else on the one the line covers most, and a line that
divides nothing changes nothing and says so), *Paint* / *Erase* (brush in three sizes, 6, 14 or 28 screen points, so
finer when zoomed; erasing a figure away removes it), *Lasso +* / *Lasso −* (a closed freehand area added to or taken
from the selected figure; what *Erase* or *Lasso −* takes away is not thrown away: each 8-connected part of the removed
pixels with at least 0.2 % of the image (`minKeptPartShare`, the segmenter's speck limit) becomes a new pre-sorted
figure in the same undo step, the edited figure stays selected and the hint line says how many parts were kept;
smaller parts are dropped, and erasing a figure away entirely keeps nothing), *Tap figures* (one tap per figure puts a
numbered dot, a tap on a dot removes it; a dot within a finger's reach of a figure counts for it, and for the figure a
tap there would select; "Separate" splits every figure holding dots with `FigureCutter.separate`: a marker watershed
restricted to the figure's mask, markers a small disc per dot (0.6 % of the long side, each keeping its own pixel) plus
the outside, relief the segmenter's outline relief, outline pixels and watershed lines going to the nearest part's
inside, so every pixel ends in exactly one part. A dot alone in its figure separates the tapped part from the rest:
the rest is seeded automatically with the pixels far from the dot along the relief (geodesic cost one per step plus up
to 48 for crossing an outline, split at 1.5 × its Otsu level). The parts replace the figure like a cut, the largest
keeping role and library id, in one undo step, selected; dots on paper change nothing and the hint says so. The hint
asks to tap each figure that is stuck to something and once on the scribble it is stuck to), *New figure* (a lasso area becomes a new figure), *Refine edge* (GrabCut on the selected
figure: eroded mask = sure foreground, outside the dilated mask = sure background, the band of 1 % of the long side
between = probable; 3 iterations, on the mask's box plus a margin, off the UI isolate; then paper-coloured pixels (Lab
distance < 20 to the sure background's median) outside the sure foreground are peeled from the result's edge as far as
they connect through paper, and specks below 0.5 % are dropped, because GrabCut keeps a paper margin around figures
with paper-light parts), *Remove* (only from the review;
the library changes on save), *Undo* / *Redo* (every change, 50 steps; a run of typing in a name is one step; the
selection is not part of the history).

**Roles.** The suggested role is the main input for the AI (ADR-0011), so the selected figure's three role tiles
(actor, prop, background element) under "What is it in a story?" are always in view without opening anything: in the
side panel in landscape and on tablets, as a row of three big tiles above the tools on phones in portrait, each with
the hint "Stories may still use it differently". The panel (a bottom sheet from "Role" on phones in portrait) adds "can speak"
for actors, an optional name (40 characters, normalized on save) and **"How is it drawn?"**: four big view tiles
(from the side, from above, from the front, no direction; [ADR-0012](../architecture/adr/0012-figure-orientation.md));
a side view shows the left/right toggle, a view from above eight arrow buttons (45° steps) around the figure's
thumbnail; switching to a side view keeps the nearer look, to a view from above the current heading; new figures are
side/right. Panel and row are inert while the
review is busy. While some figure's role is still only guessed, "Save"/"Next" first opens **"Check the roles"**: every
figure of the drawing as a thumbnail with its three tiles, guessed ones marked; a tap changes a role, "All fine" saves,
"Cancel" keeps editing; it is skipped when every role was chosen, and the leave dialog's "Save" shows it too. On
narrow screens its tiles sit under the thumbnail. **Offline
pre-sort**, marked "guessed" until the family chooses: taller than 60 % of the drawing, wider than
70 %, or touching the bottom edge and at least a third as wide (ground) → background element; smaller than 2 % of the
area → prop; else actor (can speak). AI suggestions replace it in M3.

**Save** cuts every figure out at the drawing's size in one background isolate (`FigureCutter.cutOut`: box, RGBA sprite,
8-bit mask PNG) and replaces the drawing's figures through `DrawingLibrary.saveFigures`; figures loaded from the
library keep their ids, removed ones are deleted. No image is logged. The working mask is scaled up with linear
interpolation, smoothed with a Gaussian of σ = 0.7 working pixels and thresholded at 128 (`smoothMaskToDrawing`), so
edges don't step by the scale; parts narrower than 3 working pixels (pen arms, loose pixels), which the smoothing would
wipe out, are added back at nearest-neighbour scale. The stored mask is binary and its box stays tight; the sprite's
alpha is opaque inside the mask and outside it the mask blurred with σ = 0.7 px (a 1–2 px soft edge), and reading a
sprite back as a mask thresholds it at 128. Back is held while the review is busy (saving, refining, finding figures).

## Backdrops and the library tabs
The library is a screen of the app shell (`LibraryHomeScreen` in `lib/app`, "Library" on the start screen) with the
tabs Stories, Figures, Stage sets, Images and Sounds; this module provides three of the tab bodies (widgets without a
Scaffold, each loading its own data through `LibraryLoader` and loading again on every `DrawingLibrary.changes`, kept
alive while off screen so switching tabs keeps the scroll position, a failed reload keeping what was shown; shared
pieces in `presentation/library_widgets.dart`):
**`ImagesTab`** (a big "Scan a drawing" tile that opens `ScanScreen`, then the scanned drawings; a tap offers "Cut more
from this image", "Edit cut-outs", "Backdrop without actors", "Try on stage", "Open as scene" and "Delete drawing"),
**`FiguresTab`** (every figure with its role icon and its name; a drawing's background plates come first within its
figures, with a "Background" badge, and the automatic plate has no delete; a tap opens its sheet: sprite, role icon,
name field, tags) and **`BackdropsTab`**, shown as the Stage sets tab until plan
[stage-sets](../plans/m2.6-library-stage-sets-3-stage-sets.md) replaces it ("New backdrop", the saved backdrops with
their flat images, then each scanned drawing as a whole; a saved backdrop's action sheet starts with its tags).
`ImagesTab` and `BackdropsTab` take an optional `TryOnStage` callback (wired by the shell to the stories module's
try-on-stage screen). The Figures and Backdrops (Stage sets) tabs have a segmented control "All | By
drawing | By tag" (`LibraryView`, kept per tab while the app runs): *by drawing* is one section per scanned drawing
(thumbnail and date), newest first, sections without items left out; in the Backdrops tab a drawing's section holds
its whole-drawing tile and the backdrops based on it, and paper backdrops follow under "Empty paper". *By tag* is one
section per tag (alphabetical, case-insensitive), an item under every tag it has, "No tag" last; the Backdrops tab
lists only saved backdrops there (whole drawings carry no tags). Sections are headed grids (two columns on a phone in
portrait, more by width). The tag editor (`TagEditor`) shows the tags as big chips with ✕, an "Add tag" field and the
library's tags as suggestion chips (most used first, filtered by what is typed); every change is written at once
(only the newest write's result is shown; a failed write shows the stored tags again), and a tag typed but not added
is kept when the sheet closes, like a typed name.
Editing names and tags needs no parent gate (organising). A view by story comes with the M4 story store. Deleting a drawing, a figure or a backdrop is behind the
parent gate (`confirmByParent` in `lib/core`: hold a button for 2 s). Plans
[backdrops-and-preview](../plans/m2-capture-extract-8-backdrops-and-preview.md), [saved-backdrops](../plans/m2.5-figure-model-library-6-saved-backdrops.md), [tags-and-library-views](../plans/m2.5-figure-model-library-7-tags-and-library-views.md), [library-tabs](../plans/m2.6-library-stage-sets-2-library-tabs.md).

- **Whole drawing:** any scanned drawing is a backdrop as it is.
- **Saved backdrops** ([ADR-0013](../architecture/adr/0013-saved-backdrops.md)): a `SavedBackdrop` is a recipe (a
  `PaperBase` with a fill, or a `DrawingBase`: a scanned drawing with a keep/remove choice per figure, default: suggested
  actors and props removed, scenery kept; plus up to 24 placed items, each with a stable `BackdropItemId`) and a flat
  image: a 2048 × 1152 JPEG (q90) drawing with origin `BackdropImage`, painted by `OpenCvBackdropRenderer` (the base:
  the fill, or the drawing with its removed figures painted out by the `ActorRemover`, contained and centred on the
  paper colour; then the items back to front at their foot points with their scale × 35 % of the height, mirrored and
  turned by `displayPose`, alpha-blended). `BackdropFlats.flatImage` renders a missing one (concurrent requests share
  one run; a recipe that changed meanwhile is rendered again) and `storeFlatImage` links it only if the recipe is
  still the one it was rendered from. Saving an edited recipe deletes the flat image; a rename keeps it. A copy ("Duplicate
  and edit") is a new backdrop with new item ids, no link to its source. Deleting the base drawing deletes the
  backdrops on it. Live layers for movable parts are a hook only (ADR-0013): items keep their ids, the choice is text,
  the renderer takes the list of what to flatten.
- **Editor** (`BackdropComposerScreen`): "New backdrop" offers *Empty paper* or *From a drawing* (pick the drawing);
  "Backdrop without actors" on a drawing opens it with that drawing's default removal. On a drawing base each figure
  of the drawing is outlined (larger ones below smaller ones): a tap toggles keep ↔ remove (removed ones hatched in
  red); the preview paints the removed figures out 500 ms after the last change, with a spinner. Figures from any
  drawing are added as items: filter chips by suggested role (background elements, on by default; things; actors)
  only narrow the picker, placed items stay; "Arrange" (`autoArrange`) sorts them by their height share of their
  sheet, tallest at the back, spreads them along a ground line at y = 0.8 and scales them as tall on the stage as on
  their sheet, all shrunk together if the tallest would exceed 80 % of the stage (at most 24 items, scales 0.1–3.0);
  each item starts with its figure's drawn look. Then drag to move, pinch to scale, tap to flip (the wanted look on
  stage; the preview turns the sprite by `displayPose`, as the theater and the flat image do), "To front"/"To
  back"/"Remove"; fill presets (paper bases only) paper, sky, night, meadow, sand; an optional name; preview in a 16:9
  frame with the theater's base figure height (35 %, ADR-0007). "Save" stores the recipe and renders the flat image.
  Saved backdrops are tried on stage, edited, duplicated and edited, renamed and deleted from the Backdrops tab.
- **Actors removed (internal):** `ActorFreeBackdrops.forDrawing(source)` paints the drawing's suggested actors and
  props out (`OpenCvActorRemover`, holes filled from their surroundings, see "Background plates") and stores the result as a `WithoutActors(source)` drawing, used by the original setup and no
  longer listed. It is made on first request and reused; the library deletes it whenever the source's actors may have
  changed (every `saveFigures`, deleting an actor, an actor/non-actor role change). It goes with its source.
- **Original setup:** `originalSetup(drawing, figures)` maps a drawing's suggested actors and props to the stage: the drawing
  is fitted like an image backdrop (contain, centred); a figure stands at the centre-bottom of its box through that fit,
  its scale is its box height there relative to the base figure height, clamped to 0.1–3.0; background elements stay in the
  backdrop and figures without a sprite file are skipped. Nothing new is stored: the setup is rebuilt each time.

```mermaid
flowchart LR
  lib["BackdropsTab / ImagesTab (hosted by lib/app: LibraryHomeScreen)"] --> editor["BackdropComposerScreen (editor)"] --> saved[("SavedBackdrop: recipe")]
  editor --> flats["BackdropFlats"] --> renderer["OpenCvBackdropRenderer"]
  flats --> remover["OpenCvActorRemover (fill from the surroundings)"]
  flats --> flat[("Drawing, BackdropImage")]
  lib -- "TryOnStage(StageBackdrop), wired in lib/app" --> stories["stories: TryOnStageScreen"]
  stories -. "original setup" .-> free["ActorFreeBackdrops"] --> wa[("Drawing, WithoutActors")]
  lib --> gate["lib/core: parent gate"]
```

