---
type: Module
title: drawings
description: Turns a photo of a drawing into named, cut-out figures and keeps them as the family's figure library.
tags: [module, core, extraction]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T06:00:00Z }
---

# drawings
**Responsibility:** Turns a photo of a drawing into named, cut-out figures and keeps them as the family's figure library.
**Owns data:** `drawings.sqlite` (drift, schema v13: drawings, figures with default role, "makes sounds", name, orientation (view and heading), box and plate recipe (background plates, ADR-0015), the family's tags on figures, metadata of figures and drawings, the AI scan's records (`drawing_analyses`) the parts records (`figure_part_analyses`) and the assessment records (`figure_assessments`, schema 12, plan ask-the-ai-again); the legacy tables `backdrops` and `backdrop_tags` are only read by the handover to `stories` and dropped before the beta) and `<app documents>/drawings/` (cropped drawings, thumbnails, sprite PNGs, masks, background plate JPEGs) ([ADR-0004](../architecture/adr/0004-data-ownership.md)).
**Public interface:** `lib/features/drawings/drawings.dart`: the narrow read port `FigureCatalog` (`changes`, `drawings`, `drawing`, `drawingBytes`, `figures`, `figure`, `spriteBytes`, `hasMask`, `allTags`, `figureMetadata`, `drawingMetadata`, `figureEntries` (every cut-out with its and its drawing's metadata in one read, `FigureEntry`; for the story writer's library candidates, plan story-types-b-c), `progress` (what a picture already has, `PictureProgress`: whether the AI looked at it, its figures, its actors without parts; for the one-tap story's skip rule, plan one-tap-from-anywhere), `lights` (the light sources the AI scan found that a drawing's plate still shows, `DrawingLight`: box, its `light` (`resources`' `LightTags`: kind, glow words; review "Lighting & looks" F2), the finding; plan [glow-tags](../plans/m4-lighting-looks-2-glow-tags.md); with `plate:` those of that plate, as `clouds`, review "Lights & stage" H4), `clouds` (the drawn clouds the AI scan found that a plate still shows, `DrawingCloud`: box, the finding; with `plate:` those of that plate, whose recipe says which cut-outs it painted out; plan [drawn-clouds](../plans/m5-lights-stage-6-drawn-clouds.md)); ADR-0018, review A6 and B5) reached through `figureCatalogProvider` (Riverpod); the whole `DrawingLibrary` port (which implements it, with every write) and `drawingLibraryProvider` stay inside the module (tests reach them directly); the family's tag rules (`TagLimits`, `TagCount`, `normalizeTags`) come from `resources` ([ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md)); the domain types `Drawing` (`DrawingOrigin`: `Scanned`, `WithoutActors`, `BackdropImage` (legacy flat images)), `Figure`, `FigureDraft`, `DefaultRole` (fixed, movable, actor; with `defaultMakesSounds`), `PlateRecipe` (`AllCutOutsRemoved`, `ChosenRemoved`) and `BackgroundPlates` (`backgroundPlatesProvider`; `refresh`, `preview`, `makePlate` and `deletePlate` for a plate made on request), `FigureOrientation` (`FigureView` side/top/front/none plus a heading in degrees, [ADR-0012](../architecture/adr/0012-figure-orientation.md)), `StageFacing` (the look wanted on stage) with the display rule `displayPose` (`DisplayPose`), `PixelBox`, `LayoutFill` (`SolidLayoutFill`, `GradientLayoutFill`), `LayoutItem`, `LayoutLimits`; the ids `DrawingId`, `FigureId`, `BackdropId`, `BackdropItemId` (`stories` and the theater map them to `DrawingRef`/`FigureRef` with the same string, as `drawings` must not import `stories`); flat images: `FlatImages` with `FlatImageItem` (`flatImagesProvider`); the handover of saved backdrops: `BackdropHandover` with `LegacyBackdrop`, `LegacyBase` (`LegacyPaper`, `LegacyDrawing`), `LegacyFigure` (`backdropHandoverProvider`); the scan flow: `ScanScreen`; the library's tab bodies `FiguresTab` and `ImagesTab` (hosted by the app shell's `LibraryHomeScreen`, which passes `TryOnStage`, `MakeStageSet` (a list of drawings: one stage set, a scene each), `MakeStory` (pictures or figures for the stories module's "Make a story", plan prompt-screen; on the library's trip form, plan story-types-b-c, the Figures tab's pick bar says "Add to my story" with `addToStory`) callbacks so a tab can open a show or a stage set from an image without depending on `stories`), the things' pages and their doors (`PicturePage` with `PictureDoors` and `openPicture`, `ItemLinks` with `drawingsItemLinksProvider`, the door of "Story in one tap" `storyInOneTapProvider` (`StoryInOneTap`; plan one-tap-from-anywhere), the door of the row "Made together" on a picture's and a figure's page `drawingsMadeTogetherProvider` (an `OpenItem`; the page is `stories`', plan made-together) with the two openers that page's open steps use, `cutFiguresOf` (the figure review of a picture) and `findPartsOf` (its find-parts screen), and the rule `isPartsActor` (which figures count as actors for mouths and parts), `putFigureBack`, the "New" marks `NewMark`, `markOpened`, `newSinceProvider`; see "Item pages, doors and 'New' marks"), the `DrawingFigureChooser` (a drawing with numbered, tappable cut-out outlines and a marked set) and the shared library widgets other modules' tabs use (`showFiguresOf`, `libraryGridOf` (cards widen with the text size up to 1.75 ×, usability review U16), `librarySection`, `libraryDrawingHeader`, `libraryLabelHeader`, `libraryEmpty`, `libraryActionTile`, `scannedDrawings`, `askLibraryName`, `TagEditor`, `DrawingMat` (the neutral mat a drawing lies on); the find bar's adapter `LibraryFindBar` with `FindLabels`, `findProvider`, `figuresFindProvider`, `picturesFindProvider`, `nothingFoundOf`, `pickButton`, `askTagsToAdd`, and the fields `figureFields` with `FigureListing` and `FigureFind`, `pictureFields` with `PictureListing`); the ports `PhotoSource`/`PickedPhoto` and `PaperScanner` with `photoSourceProvider` and `paperScannerProvider` (tests override them), `PaperCorners`, `PaperPoint`, `PaperDetection`; segmentation: the `Segmenter` port with `segmenterProvider`, `Candidate`, `Mask` and `maxCandidates`; `originalPlaces` with `SetupFigure`, `originalPlace`, `StageFrame`; widgets `FigureSprite` and `DrawingThumbnail` for other modules' screens; the AI scan's `SizeClass` (its `TagCategory` and `TagSet` live in `resources` since ADR-0023), the chips `AiTagChips`, the fixed tag words' labels `fixedTagWordLabels` (the story writer's language bridge) and the callback `MakeStageSetDrafts` (stage set drafts from the AI's results); the contact sheet of a stage set's scenes for its analysis: the `ContactSheets` port (`contactSheetsProvider`; moved from `stories`, architecture review A4); `resourceUsageProvider` ("where is this used", `resources`' `ResourceUsage`; "no users" until the composition root wires in `stories`' answer, plan [story-store](../plans/m4-story-foundations-5-story-store.md)); `registerCutOutModelLicence` (the cut-out model's credits, licence and NOTICE on the licence page, called by `lib/main.dart`; plan cut-out-fix); the sample install's port (`SampleDrawings`, `sampleDrawingsProvider`; [Samples](#the-library)). The figure review (`FigureReviewScreen`) is internal: the scan summary and the library open it. `openFigure(context, FigureId)` opens the Figures tab's figure sheet (name, tags, role) from another module, the place where a figure's name a language check blocked is fixed (plan [language-check](../plans/m5-easy-ai-access-content-safety-3-language-check.md)). The `.story` figure import comes with M5.
**Depends on:** `resources` (the family's tag rules, the `ResourceUsage` port it asks before a delete), `ai_access` (the AI scan and the parts request through `AiGateway`, behind the `DrawingAnalyzer` port, [ADR-0017](../architecture/adr/0017-ai-scan.md)), `audio` (only `ScreenHint`: the spoken hints of the scan's steps, the review, the AI results and "Find parts"; plan [screen-hints](../plans/m4-one-tap-story-3-screen-hints.md), ADR-0002 amendment); device camera and photo picker (`image_picker`); OpenCV (`opencv_dart`, built from source, [ADR-0008](../architecture/adr/0008-opencv-from-source.md)).
**Invariants:** masks always come from on-device CV, never from the LLM; only the cropped paper area is sent for naming, never the raw photo (Q7); the uncropped photo is never stored: it is read once and its temporary file deleted when its crop step ends; the family can edit every name and default role; a scanned drawing is never overwritten, and each figure keeps its box in the drawing's pixels plus its mask, so its original place can always be rebuilt; the default role and "makes sounds" are only the starting values when a figure is placed in a stage set (copied once; the stage set's role is the only one a story uses) and never limit where a figure is used: the story's script decides who acts, and stage sets take any figure ([ADR-0011](../architecture/adr/0011-figures-with-suggested-roles.md), [ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md) as amended 2026-12-11); `drawings` keeps no stage sets: it paints flat images on request and stores none of them.
**Internal layout:** seven parts, each a folder `lib/features/drawings/<part>/` with `domain/`, `data/`, `presentation/` as it needs and an entry `<part>/<part>.dart` ([Structure (level 2)](#structure-level-2) has the files and the allowed dependencies).
- `library/`: `domain/` ids, `Drawing`, `Figure` with the name and "makes sounds" rules, `LayoutItem`/`LayoutFill` with their limits (`scenery_layout.dart`), the legacy `SavedBackdrop` model read by the handover (`saved_backdrop.dart`), `BackdropHandover` and its types (`backdrop_handover.dart`), the `DrawingLibrary` port and its read part `FigureCatalog` (`figure_catalog.dart`), the `ActorRemover` port (`actor_free.dart`), `PlateRecipe`, `BackgroundPlates` and `platesFirst` (`background_plates.dart`), what finding a figure reads (`figure_fields.dart`: `figureFields`, `FigureListing`; the tag rules and the query come from `resources`), `FigureOrientation`, `StageFacing` and the display rule (`figure_orientation.dart`), `originalPlaces` and `originalPlace` (`stage_layout.dart`), metadata and descriptions (`metadata.dart`, `colours.dart`), the description vocabulary (`description_vocabulary.dart`: `SizeClass`, `NormRect`, `NormPoint`; the tags by category, `TagCategory` and `TagSet`, come from `resources`), the scan's results as the library keeps them (`drawing_analysis.dart`: `DrawingAnalysis`, `FigureFinding`, `FigureParts`, `PartFinding`, `AnalysisLimits`), the plate's light sources (`drawing_lights.dart`: `DrawingLight` holding a `LightTags`, `plateLights` with `LightTags.fromWords`), the plate's drawn clouds (`drawing_clouds.dart`: `DrawingCloud`, `plateClouds` with `resources`' `SkyTags`), the plate rule both read (`plate_findings.dart`: `paintedOut`, the cut-outs a plate's recipe painted out, and `findingsOnPlate`, the findings it still shows; ADR-0015, review "Lights & stage" H4), the scan, parts and assessment records (`stored_analysis.dart`, with `latestApplied`), matching (`finding_match.dart`, also `findJoins` and `findMerges` for the cut assist) and whose value wins (`apply_rules.dart`: `applyFinding`, `applyAssessment`, `applyDrawingFindings`, `reopenDeletedFindings`, the family's description writes), `FigureDeleter` with the port `PlateRefreshMarks` (`figure_deleter.dart`); `data/` `DrawingsDatabase` (drift tables and migrations, generated `drawings_database.g.dart` and `drawings_database.steps.dart`, committed), the drift accessors over it (see "Data access"), `DrawingFiles`, `inspectDrawing` (size and thumbnail: decoded with the engine's codecs, encoded as JPEG by `imaging/opencv_thumbnail.dart` in `Isolate.run`), `row_codec.dart` (rows ↔ domain, reading the legacy backdrop base and item JSON), the codecs of metadata, the scan record, the parts record and the assessment record, `DriftDrawingLibrary` (also the `BackdropHandover`), `FilePlateRefreshMarks` (`plate_refresh_file.dart`), `PlateBackfill`, `MetadataBackfill`, `ThumbnailBackfill`; `data/imaging/` `OpenCvActorRemover` (hole filling: Telea, the exemplar fill of `exemplar_fill.dart` and the fade of `pale_fill.dart`, in `Isolate.run`), the measuring of `opencv_metadata.dart`, the ink map (`ink_map.dart`), the watershed relief of `outline_relief.dart` and `opencv_memory.dart` (see "OpenCV memory"), shared with the other parts' adapters through `library_data.dart`; `presentation/` `drawingLibraryProvider`, `figureCatalogProvider`, `backgroundPlatesProvider`, `actorRemoverProvider`, `backdropHandoverProvider`, `plateRefreshMarksProvider`, `figureDeleterProvider` (`library_providers.dart`), the shared library pieces `library_widgets.dart` (`LibraryLoader`, section helpers, `TryOnStage`, `MakeStageSet`, `askLibraryName`), the find bar's adapter `library_find.dart` (`findProvider`, `LibraryFindBar`, `FindLabels`, `nothingFoundOf`, `pickButton`, `askTagsToAdd`), `TagEditor`, `DrawingThumbnail`, `FigureSprite`, `DefaultRoleTiles` and `ChoiceTile` (`role_tiles.dart`, with the role icons and labels), `OrientationChoice`.
- `rendering/`: `domain/` `FlatBase`, the `BackdropRenderer` port, `FlatImages` and the flat images' one layout rule `containedInFlat` (`flat_images.dart`; plan [lighting-part](../plans/m5-lights-stage-1-lighting-part.md), P1: where an image lies contained and centred in the 2048 × 1152 flat, with the renderer's pixel rounding; `FlatImages.plateArea(plate)` gives a plate's rectangle from its figure's `box`, no image read; `stories`' `LibraryLightLookup` maps plate lights with it), the `ContactSheets` port with `ContactSheetLimits` (`contact_sheets.dart`); `data/imaging/` `OpenCvBackdropRenderer` (flat images) and `OpenCvContactSheets` (a stage set's scenes on one sheet), both in `Isolate.run`; `presentation/` `backdropRendererProvider`, `flatImagesProvider`, `contactSheetsProvider`.
- `ai_scan/`: `domain/` the `DrawingAnalyzer` port with `AnalysisInput`, `PartsInput`, `AnalysisCost`, `FigureInput`, `AnalysisFailure`, `canFindParts` and `canAssessFigure` (`drawing_analyzer.dart`), the use case `AnalyzeDrawing` (`analyze_drawing_use_case.dart`: the AI scan of one drawing, `Analysed` or `AnalyzeFailed`; ADR-0017, amendment "the scan's steps are use cases"), the use case `FindParts` (`find_parts_use_case.dart`: the parts and mouth of a figure or of a drawing's actors, plan mouths), the use case `ReassessFigure` (`reassess_figure_use_case.dart`: asking the AI again for one figure, plan ask-the-ai-again); `data/ai/` the AI scan on `ai_access`'s gateway: `scan_request.dart`, `parts_request.dart`, `drawing_parts_request.dart` and `figure_assessment_request.dart` (instructions and schemas; the assessment's parser too), `scan_response.dart`, `parts_response.dart`, `drawing_parts_response.dart` and `answer_reading.dart` (the parsers that keep everything), `OpenRouterDrawingAnalyzer` (with the image preparation of `data/imaging/opencv_ai_image.dart`); `presentation/` `drawingAnalyzerProvider`, `analyzeDrawingProvider`, `findPartsProvider`, `AiScanRun` (calls `AnalyzeDrawing` per picture), `ai_scan_widgets.dart` (progress, failures, `checkAiResults`, `aiFoundToCut`), `AiResultsPager` (with `ScanUnknownsNote`: what the AI said that the app doesn't use yet, from `domain/scan_unknowns.dart`), the shared `FigureFields` and `DrawingFields`, `ai_labels.dart`, `FigurePartsRun`, the parts widgets and overlay, `FigureAssessmentRun` and `askAgainWithAi` (`figure_assessment_widgets.dart`).
- `review/`: `domain/` `Mask` and `Candidate` (`mask.dart`), the `Segmenter` port, the review's mask rules (`mask_ops.dart`), pre-sort, `ReviewSession` with undo/redo and `draftOf` (`review.dart`), the `FigureCutter` and `FigureModel` ports (`review_ports.dart`, with `noFigureModel`), the cut assist (`cut_assist.dart`: `assistCut`, `CutAssistRules`, `grownBox`; `cut_repair.dart`: `arbitrateFindings`, `withLeftovers`, `boxesArbitrate`), the use case `FigureProposals` with `ReviewMode` (`figure_proposals_use_case.dart`: the drawing prepared, its saved figures, fresh proposals with the cut assist, cancellable, and their save); `data/imaging/` `OpenCvSegmenter` and `spriteFor` (segmentation and sprites in `Isolate.run`), `OpenCvFigureCutter` (working image, GrabCut, the cut assist's `cutInBox`, `growWithInk`, `trimToInk` and `fillHoles`, sprites and mask PNGs, in `Isolate.run`); `data/model/` `EfficientSamFigureModel` (the cut-out model on `flutter_onnxruntime`) and `BundledCutOutModel` (its pinned files and licence); `presentation/` `segmenterProvider`, `figureCutterProvider`, `figureModelProvider`, `figureProposalsProvider`, `registerCutOutModelLicence` (`cut_out_model_licence.dart`), `FigureReviewScreen`, `ReviewController` (the editing session, tools and notes; calls `FigureProposals`), `ReviewCanvas`, `FigurePanel` (name and orientation), `ReviewFigureThumb` (`figure_thumb.dart`), `DrawingFigureChooser` with `MaskShape` (`mask_shape.dart`, shared with the review canvas).
- `scanning/`: `domain/` `PaperCorners` (ordering, convexity, inset fallback, quarter turns, straightened size) the scan ports (`scan_ports.dart`) and the use cases `StraightenPhoto` (`straighten_photo_use_case.dart`: a photo's paper found, straightened and stored) and the chain `FindFigures`/`FindFiguresChain` (`find_figures_use_case.dart`: straighten, the AI scan with an optional hint, the cut and the save as one run with progress, then with the AI the actors' parts and mouths (`FindingParts`, `PartsFound`; plan mouths), exported from `drawings.dart`; plan one-tap-story); `data/` `PickerPhotoSource` (`image_picker`), `FindFiguresPreferences` (the switch "With the AI"), `data/imaging/` `OpenCvPaper` (paper finding and straightening in `Isolate.run`); `presentation/` `photoSourceProvider`, `paperScannerProvider`, `straightenPhotoProvider`, `findFiguresProvider`, `ScanScreen` with its `ScanSession` controller (`scan_session.dart`: the queue, back and skip; calls `StraightenPhoto`), the crop step's `CropStepLayout` and `askPaperCorners` (`paper_crop_screen.dart`, exported for the one-tap story), `FindFiguresStep` (`find_figures_step.dart`: the scan's one "Find figures"), `CornerEditor`.
- `library_tabs/`: `presentation/` the tab bodies `FiguresTab` and `ImagesTab`, `FigureSheet` (on `FigureFields`), `FindPartsScreen`, and the image menu's AI flow (`analyze_drawing.dart`: `analyzeDrawingWithAi`, `cutAiFound`).
- `image_check/` (plan [image-check](../plans/m5-single-image-check.md), [ADR-0042](../architecture/adr/0042-pictures-are-checked-on-the-device-before-sharing.md)): `domain/` `PictureToCheck`, `PictureFinding`, the ports `PictureChecker` and `PictureScorer`, `ImageCheckRules` (flagged at 0.8 for every audience), `ScoreChecker` and `noPictureChecker` (`picture_check.dart`), the use case `CheckPictures` with `PictureCheckOutcome` (`PicturesClear`, `PicturesFlagged`, `PicturesNotChecked`) and `CheckPicturesCancelled` (`check_pictures_use_case.dart`), the one rule `decideShare` with `ShareWay` and `ShareDecision` (`share_decision.dart`: an export warns, an upload blocks, unchecked pictures let an export go on with a note and block an upload); `data/` `BundledImageCheckModel` (the pinned pack `marqo-nsfw-384`, 11 MB at half precision, and its licence entry, on `PinnedPack`; the part's only file that writes, and only the model), `OnnxPictureScorer` (Marqo nsfw-image-detection-384 on `flutter_onnxruntime`, a session per check, `nsfwScore`), `data/imaging/opencv_check_input.dart` (the model's input, the spike's steps); `presentation/` `pictureCheckersProvider`, `checkPicturesProvider` (`image_check_providers.dart`), `registerImageCheckModelLicence`, the flow `sharePicturesAfterCheck` with `ShareAfterCheck` and `ShareCheckResult` and its widgets (`share_pictures_flow.dart`: the wait, the warning for a child, the parent gate, the grown-ups' page). Only the export and the upload use it, never a scan or an AI send; its result is never stored, logged or sent (`test/architecture/image_check_guard_test.dart`). It catches photographed or drawn explicit nudity and misses graphic violence and a child's crude drawing of a naked figure; the model's training data is proprietary (ADR-0042).

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).

## Structure (level 2)
Refines the `drawings` block of the level-1 view ([architecture §5](../architecture/architecture.md#5-building-block-view)).
`drawings` is one module with one database (`drawings.sqlite`, owned by `library`) and one public entry
(`drawings.dart`), split into seven **parts** (plan [drawings-inner-parts](../plans/m4-story-spike-1-drawings-inner-parts.md),
2026-12-17). Each part is a folder `lib/features/drawings/<part>/` with its own `domain/` (pure), `data/` (private to the
part) and `presentation/` as it needs, and an entry `<part>/<part>.dart` (exports with `show`, never `data/`) that the
other parts use. `library` also has a data entry, `library/library_data.dart`: the OpenCV helpers the other parts'
adapters share (`opencv_memory`, `outline_relief`, the ink map, the measured look); only `data/` files may import it.
It also has a model entry, `library/library_model.dart`: the same domain exports as `library.dart` without its
widgets and providers, for the other parts' `domain/` files, whose whole compile closure stays free of Flutter,
plugins and other `presentation/` and `data/` files, whatever `show` names
([ADR-0041](../architecture/adr/0041-three-kinds-of-module-entry.md)).
`drawings.dart` exports from the parts' files directly. Parts without a user (`library_tabs`: only `drawings.dart`
uses it) get an entry when another part needs them; `rendering` has only a model entry (below).

**Model entry** (plan [module-model-entries](../plans/m5-single-module-model-entries.md), the kind of
[ADR-0040](../architecture/adr/0040-the-stage-is-wired-through-ports.md)): `lib/features/drawings/drawings_model.dart`,
for other modules' `domain/` files (the stage sets and the one-tap story of `stories`): the drawing and figure model
(`Drawing`, `Scanned`, `DrawingId`, `Figure`, `FigureId`, `DefaultRole`, `FigureCatalog`, `PictureProgress`,
`isPartsActor`, `StageFacing`, `BackgroundPlates`, `ChosenRemoved`, `StageFrame`, `SetupFigure`, `originalPlaces`;
through `library/library_model.dart`), the flat image rule `containedInFlat` (through `rendering/rendering_model.dart`)
and the use case that finds a picture's figures, `FindFigures` with `FindFiguresRun` and its results (through
`scanning/scanning_model.dart`). Pure by its compile closure (53 files), checked by `scripts/check_boundaries.py`
(`moduleModelEntry`); `drawings.dart` keeps every name it exports.

`python3 scripts/check_boundaries.py` enforces the parts (config `parts.drawings` in `architecture-rules.json`): a part
imports another only through its entry and only along the arrows below, no cycles, no file outside a part; it also
compares this diagram with the code. OpenCV code sits in each part's `data/imaging/`, behind the domain ports, and runs
in `Isolate.run`.

```mermaid
%% arch:level-2 drawings
flowchart LR
  subgraph drawings_["drawings (level-1 block; public entry drawings.dart)"]
    library_tabs["library_tabs<br/>ImagesTab, FiguresTab, FigureSheet<br/>analyze_drawing (the image menu's AI flow), FindPartsScreen"]
    scanning["scanning<br/>StraightenPhoto (use case)<br/>ScanScreen, ScanSession, CornerEditor<br/>PhotoSource: picker_photo_source<br/>PaperScanner: imaging/opencv_paper"]
    review["review<br/>FigureProposals (use case)<br/>Segmenter: imaging/opencv_segmenter<br/>FigureReviewScreen, ReviewController, review.dart, mask_ops, cut_assist, cut_repair<br/>FigureCutter: imaging/opencv_figure_cutter; FigureModel: model/efficient_sam_figure_model; DrawingFigureChooser"]
    ai_scan["ai_scan (ADR-0017)<br/>AnalyzeDrawing, FindParts, ReassessFigure (use cases)<br/>DrawingAnalyzer: ai/openrouter_drawing_analyzer, ai/scan_*, ai/parts_*, ai/drawing_parts_*, ai/figure_assessment_request, answer_reading<br/>imaging/opencv_ai_image<br/>AiScanRun, ai_scan_widgets, AiResultsPager, FigureFields, FigurePartsRun, FigureAssessmentRun"]
    image_check["image_check<br/>CheckPictures (use case), decideShare, ScoreChecker<br/>PictureScorer: onnx_picture_scorer, imaging/opencv_check_input<br/>sharePicturesAfterCheck (warning, grown-ups' page)"]
    rendering["rendering<br/>FlatImages, BackdropRenderer: imaging/opencv_backdrop_renderer<br/>ContactSheets: imaging/opencv_contact_sheet"]
    library["library<br/>DrawingLibrary: drift_drawing_library, drawings_database, codecs<br/>figure, drawing, tags, metadata, vocabulary, scan, parts and assessment records, apply rules<br/>BackgroundPlates, ActorRemover: imaging/opencv_actor_remover, exemplar_fill, pale_fill<br/>BackdropHandover, backfills, OpenCV helpers (library_data.dart)<br/>DrawingThumbnail, FigureSprite, library_widgets, OrientationChoice"]
  end
  library_tabs -- "scan new drawings" --> scanning
  library_tabs -- "edit and cut more" --> review
  library_tabs -- "analyse, check, parts" --> ai_scan
  library_tabs -- "list, sheet, delete" --> library
  scanning -- "open the review" --> review
  scanning -- "analyse at the end" --> ai_scan
  scanning -- "store the straightened drawing" --> library
  review -- "check the AI's results after the review" --> ai_scan
  review -- "findings, save figures, refresh the plate" --> library
  ai_scan -- "store the record, apply" --> library
  rendering -- "figures, sprites, plates" --> library
  image_check -- "OpenCV helpers" --> library
  ai_scan -- "scan, parts" --> ai_access[["ai_access"]]
  stories[["stories"]] -- "through drawings.dart (FigureCatalog, plates, flat images)" --> drawings_
```

| Part (folder) | Main files (in the part's folder) | Does | Uses |
| --- | --- | --- | --- |
| `library` | `domain/drawing_library.dart`, `figure_catalog.dart`, `drawing.dart`, `figure.dart`, `ids.dart`, `figure_fields.dart`, `metadata.dart`, `colours.dart`, `figure_orientation.dart`, `description_vocabulary.dart`, `drawing_analysis.dart` (the scan's results and limits), `stored_analysis.dart`, `finding_match.dart`, `apply_rules.dart`, `background_plates.dart`, `actor_free.dart`, `backdrop_handover.dart`, `saved_backdrop.dart`, `scenery_layout.dart`, `stage_layout.dart`, `figure_deleter.dart`; `data/drift_drawing_library.dart`, `library_access.dart`, `metadata_access.dart`, `scan_record_access.dart`, `parts_record_access.dart`, `figure_assessment_access.dart`, `backdrop_handover_access.dart`, `plate_refresh_file.dart`, `drawings_database.dart`, `drawing_files.dart`, `drawing_images.dart`, `row_codec.dart`, `metadata_codec.dart`, `analysis_codec.dart`, `parts_record_codec.dart`, `figure_assessment_codec.dart`, `metadata_backfill.dart`, `plate_backfill.dart`, `thumbnail_backfill.dart`, `data/imaging/opencv_memory.dart`, `outline_relief.dart`, `ink_map.dart`, `opencv_metadata.dart`, `opencv_thumbnail.dart`, `opencv_actor_remover.dart`, `exemplar_fill.dart`, `pale_fill.dart`; `presentation/library_providers.dart`, `library_widgets.dart`, `drawing_thumbnail.dart`, `figure_sprite.dart`, `role_tiles.dart`, `tag_editor.dart`, `orientation_choice.dart` | the store and its one database, the shared types, tags, measured metadata, the scan and parts records with the rules whose value wins, background plates, the legacy backdrop handover (until the M5 drop), the small widgets every part shows ("The library", "Background plates") | — |
| `rendering` | `domain/flat_images.dart`, `contact_sheets.dart`; `data/imaging/opencv_backdrop_renderer.dart`, `opencv_contact_sheet.dart`; `presentation/rendering_providers.dart` | flat images and the contact sheet for the stage sets of `stories` ("Library tabs, flat images and the handover") | `library` |
| `ai_scan` | `domain/drawing_analyzer.dart`, `analyze_drawing_use_case.dart`, `find_parts_use_case.dart`, `reassess_figure_use_case.dart`; `data/ai/openrouter_drawing_analyzer.dart`, `scan_request.dart`, `scan_response.dart`, `parts_request.dart`, `parts_response.dart`, `drawing_parts_request.dart`, `drawing_parts_response.dart`, `figure_assessment_request.dart`, `answer_reading.dart`, `data/imaging/opencv_ai_image.dart`; `presentation/ai_scan_providers.dart`, `ai_scan_run.dart`, `ai_scan_widgets.dart`, `ai_results_pager.dart`, `figure_fields.dart`, `drawing_fields.dart`, `ai_labels.dart`, `figure_parts_run.dart`, `figure_parts_widgets.dart`, `parts_overlay.dart`, `figure_assessment_run.dart`, `figure_assessment_widgets.dart` | one request per drawing, the parts with the mouth per figure (on the family's request) or per drawing (the one-tap chain), asking again for one figure, the runs, checking the results ("The AI scan", "Finding parts", "Asking the AI again") | `library`, `ai_access` |
| `review` | `domain/segmenter.dart`, `mask.dart`, `mask_ops.dart`, `review.dart`, `review_ports.dart`, `cut_assist.dart`, `cut_repair.dart`; `data/imaging/opencv_segmenter.dart`, `opencv_figure_cutter.dart`; `data/model/efficient_sam_figure_model.dart`, `bundled_cut_out_model.dart`; `presentation/review_providers.dart`, `cut_out_model_licence.dart`, `review_controller.dart`, `review_screen.dart`, `review_canvas.dart`, `figure_panel.dart`, `figure_thumb.dart`, `mask_shape.dart`, `drawing_figure_chooser.dart` | candidates, the review's edits, the cut assist, cut-outs ("Finding figures", "Reviewing figures") | `library`, `ai_scan` |
| `scanning` | `domain/paper_corners.dart`, `scan_ports.dart`; `data/picker_photo_source.dart`, `data/imaging/opencv_paper.dart`; `presentation/scanning_providers.dart`, `scan_screen.dart`, `scan_session.dart`, `corner_editor.dart` | photo in, paper found and straightened, drawing stored ("Scanning drawings") | `library`, `ai_scan`, `review` |
| `library_tabs` | `presentation/images_tab.dart`, `figures_tab.dart`, `figure_sheet.dart`, `find_parts_screen.dart`, `analyze_drawing.dart` | the Images and Figures tabs, the figure sheet and the flows the image menu starts ("Library tabs, flat images and the handover") | `library`, `ai_scan`, `review`, `scanning` |
| `image_check` | `domain/picture_check.dart`, `check_pictures_use_case.dart`, `share_decision.dart`; `data/bundled_image_check_model.dart`, `onnx_picture_scorer.dart`, `data/imaging/opencv_check_input.dart`; `presentation/image_check_providers.dart`, `image_check_model_licence.dart`, `share_pictures_flow.dart` | checks the pictures a family is about to export or upload on the device, the one rule of what a flag does, the warning and the grown-ups' page (plan image-check, ADR-0042) | `library` |

Why this cut (plan drawings-inner-parts, 2026-12-17): `library` is at the bottom, so every part may use its shared
types and widgets and it uses none. Background plates live there because the library keeps them up to date (its
provider runs their backfill at start, the review refreshes them after a save). The scan's results and records are the
library's (the store applies them in its own transaction); `ai_scan` keeps the request side (review finding A1). The
tabs are a part of their own on top, because they start every flow (scan, review, AI, parts). A real split of a part
into a module can follow along these seams; `ai_scan` is the first candidate.

### OpenCV memory
A Mat's pixels live in native memory that the Mat's finalizer frees once the Mat is unreachable, at any allocation;
`Mat.data` is a view of that memory with no reference back to the Mat. A copy taken from the view of a temporary
(`Uint8List.fromList(cv.max(a, b).data)`) could therefore read freed memory: wrong bytes (the flaky "mask bytes differ")
or a SIGSEGV in a busy worker isolate (plan [native-crash](../plans/m3-stable-base-ai-access-2-native-crash.md)). The
rule in every part's `data/imaging/`: every Mat and OpenCV vector a function creates is tracked by a `MatScope` (or `withMats`) and
freed in a `finally`, newest first; a returned Mat belongs to the caller; every pixel read or write goes through
`library/data/imaging/opencv_memory.dart` (`bytesOf`, `int32sOf`, `floatsOf` copy and keep the Mat reachable until the copy is done;
`matFromBytes`, `matFromInt32s` create a Mat from Dart bytes). `test/architecture/opencv_memory_guard_test.dart` fails
when `.data` or `.dataPtr` appears in another file of a `data/` folder that imports OpenCV, and when a file outside
`drawings`' `data/` folders imports OpenCV ([ADR-0008](../architecture/adr/0008-opencv-from-source.md));
`test/features/drawings/opencv_memory_stress_test.dart` runs scan, review and cut-out paths under allocation pressure
and in four parallel isolates and expects byte-identical results.

## The library
`DrawingLibrary` keeps any number of drawings and the figures cut out of them (with their background plates), and
survives app restarts. Every cut-out is a figure ([ADR-0011](../architecture/adr/0011-figures-with-suggested-roles.md)): its
`DefaultRole` (fixed, movable, actor; the stage set editor's words) and `makesSounds` are what it starts with when it
is placed in a stage set (copied once; [ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md) as
amended 2026-12-11, plan [default-roles](../plans/m2.6-library-stage-sets-4-default-roles.md)). The scan's offline
pre-sort sets them, the AI scan may set them where the family hasn't (see "The AI scan"), the family changes them in the figure sheet; they are never a limit on where a
figure is used, and the story's script alone decides who acts. Rules (domain): a figure name is trimmed, empty becomes
null, and it is cut only beyond 1,000 code points (`FigureLimits.maxNameLength`, room for any name the AI writes; the
family types at most 40, `maxTypedNameLength`); "makes sounds" defaults to the role (`defaultMakesSounds`: on for an actor, off
for fixed and movable), any role may make sounds or not, and changing the default role without an explicit choice
sets it to the new role's default (as in the stage set editor); ids are 128-bit random hex strings from
`Random.secure()`. Stage sets, which place figures on screens, belong to `stories`
([ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md)).

**Samples** (plan [sample-stories](../plans/m4-story-writing-11-sample-stories.md)): the `SampleDrawings` port (part
`library`; `PackSampleDrawings` over `DriftDrawingLibrary.installSample`, codec `sample_drawing_codec.dart`, format 2
since plan [sample-pack-artefacts](../plans/m5-single-sample-pack-artefacts.md))
installs the sample pack's drawings for the shell's sample install. A `SampleDrawing` is what a scan, the review and
the one-tap chain would have stored, under fixed ids: the drawing JPEG with its measured look, its AI scan record
(applied as the review applies it), its cut-outs as the review's drafts (with their cuts' measured looks) and the
finding each shows (matched with `applyTo`, so the AI's names and roles show where the family changed nothing), each
actor's parts answer (stored and applied with the parts record's rule, as `applyParts`: the parts and the mouth the
stage moves) and its plates with their measured looks (one that paints out every cut-out is the automatic plate,
which the pack brings for every drawing; it is painted at once only if a pack brings none). So the first start
paints and measures nothing; a measured look of other rules is left for the background measuring. Files: `<id>.json`
(a measured look as `{version, look}`, a parts answer as `{analysedAt, result}` in the stored forms), `<id>.jpg`,
`<figure>.png`, `<figure>.mask.png`, `<plate>.jpg`. One transaction per drawing, the files staged first; a drawing
whose id is there counts as installed and is never replaced. Sample drawings carry no `ResourceOrigin` yet (drawings get theirs with
their import); they are known by their `sample-…` ids.

### Background plates (ADR-0015)
A *background plate* is a figure showing its whole drawing with figures painted out and the holes filled from their
surroundings ([ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md)). `Figure.plate` is a
`PlateRecipe`: `AllCutOutsRemoved` (the drawing's *automatic* plate, exactly one per scanned drawing, re-rendered under
the same id whenever the drawing's cut-outs are saved, deleted only with its drawing: `deleteFigure` throws) or
`ChosenRemoved(ids)` (made on request, a snapshot, deletable). A plate's box is the whole drawing, its sprite an opaque
JPEG (`sprites/<id>.jpg`, q92, no mask: `maskBytes` is null), its view `none`, its default role `fixed` and
silent. `figures()` lists plates only with `withPlates: true`, so the review and try on stage keep seeing cut-outs only
(the stage set editor asks for plates as bases);
`saveFigures` replaces cut-outs and keeps plates. `storePlate(drawing, jpeg, recipe, replace:)` stores a plate (an
upsert: a replaced plate keeps its id, name, tags and description; an `AllCutOutsRemoved` plate without `replace`
replaces the drawing's automatic one, so there is never a second) and measures it like a figure whose pixels are all
opaque. `BackgroundPlates` (domain service) paints them with the `ActorRemover`: `refresh(drawing)` (the automatic
plate; a drawing without cut-outs gets its image), `preview(drawing, removed)` (JPEG bytes, nothing stored) and
`makePlate(drawing, removed)` (a `ChosenRemoved` plate, or the automatic one if every cut-out is removed; null and
nothing stored if none of `removed` would be painted out); concurrent calls for the same drawing and figures share one
run; figures that change while painting are read again, and a run checks them once more *after* storing and paints and
stores again if they changed (at most 3 attempts), so the plate stored last always matches the cut-outs, also when the
backfill's instance stored an older one meanwhile. A call that joins a run is covered by a check made after it (a run
checks once more when a call came during its check), and a call after a run's last check starts a new run (code
review of plan library-polish). The review calls `refresh` after every save that changed something,
without waiting (a failure is left to the backfill). Deleting a cut-out (`FigureDeleter`, `library/domain`, architecture
review B9) first marks its drawing in `PlateRefreshMarks` (`FilePlateRefreshMarks`: `plates_to_repaint.txt` in the
library's folder, one drawing id per line; no schema change), deletes, then calls `refresh` without waiting and clears
the mark after the last refresh it runs for that drawing; a refresh that failed marks it again, and one that didn't
finish (the app ended) leaves the mark, so the backfill paints that plate again at the next start. The mark is a help,
never a condition: a delete goes on when it can't be written, a damaged marks file gives the ids it can, and the
backfill makes the missing plates when the marks can't be read. A plate keeps its
default role, "makes sounds" and view: `updateFigure` changes only its name;
`PlateBackfill` (started by `drawingLibraryProvider` after the actor-free cleanup and before the metadata backfill) makes the automatic plate of every
scanned drawing that has none and paints again every marked drawing's plate (clearing the mark, and the marks of
deleted drawings), one at a time, idempotent and stoppable.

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

**Tags** are the family's own words for organising figures ("knights", "Oma's visit"), kept
apart from descriptive metadata (M3) and never sent anywhere. Rules (`resources`, ADR-0020): a tag is trimmed, inner
whitespace collapsed to one space, cut to 30 code points, an empty one dropped; an item's tags are unique
case-insensitively (the first spelling wins), at most 20 (the first ones), and read back sorted alphabetically
(case-insensitive, a letter with a diacritic next to its base letter: Äpfel before Oma).
Across items, tags that differ only by case count as one (`allTags`, the view by tag), named by the spelling that sorts
first. `setFigureTags` replaces a figure's tags (an unknown id throws). Deleting a figure deletes its tags. Drawings
have no tags; stage sets have their own tags in `stories` under the same rules (one implementation in `resources`).

**Metadata** ([ADR-0014](../architecture/adr/0014-figure-and-drawing-metadata.md)) describes a figure or drawing; no app
rule acts on it, and it is kept apart from the fields (name, default role, "makes sounds", orientation, box) and from the
tags. `figureMetadata(id)` / `drawingMetadata(id)` return a `FigureMetadata` / `DrawingMetadata` (null until something is
stored) with two sections: `measured`, measured on the device and recomputable, and `description` (format 2, plan
[ai-scan](../plans/m3-ai-scan-3-ai-scan.md): `FigureDescription`: what, summary, size class, tags by category
(`TagSet` from `resources`, English ids and words, ADR-0017), colours, parts; `DrawingDescription`: title, summary, tags, stage set
title, setting; each with `source` ai or family and the fields the family edited, `editedByFamily`), written by the AI
scan (`applyAnalysis`, only the fields the family didn't edit) and by `setFigureDescription` / `setDrawingDescription`
(the family's by default). Format 1 is migrated when read.
- **Measured look** (`MeasuredLook`): up to three main colours (`ColourShare`: ARGB, share 0..1, `ColourWord`), the
  brightness (mean CIE L*, 0..100) and the size (`areaShare`: opaque area / drawing area; `heightShare`: box height /
  drawing height). A drawing's `MeasuredDrawing` has the colours of its ink, the brightness of the whole sheet, the
  paper colour (`paperArgb`) and `inkShare`.
- **Rules** (`library/domain/colours.dart`, `library/data/imaging/opencv_metadata.dart`): a figure's colours come from its sprite's opaque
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
- **Kept across saves:** `saveFigures` updates a kept figure's row in place, so its description stays (schema 13, plan
  [review-fixes-one-tap-story](../plans/m4-single-review-fixes-one-tap-story.md)), and writes each draft's measurement;
  a draft without one is measured by the backfill at the next start.
- **Shown:** the figure sheet shows up to three swatches with their colour words.

`saveFigures(drawing, drafts)` replaces that drawing's figures in draft order; a draft with an id keeps that figure
(and its creation time), the others are deleted with their files; `deleteFigure(id)` deletes one. A stage set that
places a deleted figure shows it as missing (`stories`). `addDrawing` rejects `WithoutActors` and `BackdropImage`
origins: the M2.5 actor-free drawings are no longer made, and `DriftDrawingLibrary.removeActorFreeDrawings()` deletes the
remaining ones with their files when `drawingLibraryProvider` is first used (idempotent; plan default-roles). Deleting a
drawing deletes its figures and every `WithoutActors` drawing derived from it (with their figures), and the legacy saved
backdrops based on it. `deleteAll()` empties the database and the folder. Every write emits on `changes`. Invalid input (an
unknown id, a box outside its drawing, bytes that are not a readable JPEG) throws an `ArgumentError`.

**Plates follow a figure that is gone** ([ADR-0034](../architecture/adr/0034-a-figure-put-back-plates-follow.md),
plan [item-pages-and-links](../plans/m5-themes-design-7-item-pages-and-links.md)). A plate made on request is a
snapshot in every other respect, but it never keeps a figure painted out that no longer exists:
`BackgroundPlates.forgetGone(drawing)` paints again, in place and under the same id, every `ChosenRemoved` plate of
the drawing whose recipe names a figure that is no longer one of its cut-outs; the recipe loses the gone figures
(none left: the plate shows the whole drawing). Runs for one drawing go one after another, each reading the figures
anew. `FigureDeleter` calls it after the automatic plate's refresh, under the same mark (`PlateRefreshMarks`), so a
failed or unfinished repaint is redone by `PlateBackfill` at the next start; the figure review's save calls it too,
for a cut-out removed there, without a mark: the backfill also repaints every drawing that has a plate naming a
figure that is gone (`BackgroundPlates.namesGone`), marked or not. A stage set made from the picture shows the figure in its background again without any
change in `stories`: a flat image's stamp hashes the plate's picture. No schema change: `storePlate(…, replace: id)`
replaces picture and recipe.

### Data access (architecture review A11)
`DriftDrawingLibrary` keeps the ports (`DrawingLibrary`, `FigureCatalog`, `BackdropHandover`), the files, the
transactions and the change stream, and runs no query itself: one drift accessor (`DatabaseAccessor`) per concern over
the one `drawings.sqlite` does, all in `library/data` (the scan and parts records' types and the port that serves them
are `library`'s, and `library` uses no other part): `LibraryAccess` (drawings, figures, figure tags; the save, add and
plate row rules), `MetadataAccess` (figure and drawing metadata, the description rules, the background measuring's
reads and writes), `ScanRecordAccess` (the AI scan record and the rules that apply it), `PartsRecordAccess` (the parts
record), `FigureAssessmentAccess` (the assessment record and its apply) and `BackdropHandoverAccess` (the legacy backdrops and their tags). An accessor opens no transaction; it uses
another's tables only through that accessor. `test/architecture/drawings_tables_test.dart` checks that each table
belongs to one accessor and is queried nowhere else in `drawings`, and that raw SQL stays in the migrations.

### Data model
```mermaid
erDiagram
  DRAWINGS ||--o{ FIGURES : "cut out of"
  DRAWINGS ||--o| DRAWINGS : "WithoutActors source"
  BACKDROPS }o--o{ FIGURES : "items (JSON) refer to"
  FIGURES ||--o{ FIGURE_TAGS : "tagged"
  BACKDROPS ||--o{ BACKDROP_TAGS : "tagged"
  FIGURES ||--o| FIGURE_METADATA : "described by"
  FIGURES ||--o| FIGURE_ASSESSMENTS : "assessed again (latest)"
  DRAWINGS ||--o| DRAWING_ANALYSES : "analysed (latest scan)"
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
    string default_role
    string name
    bool makes_sounds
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
  FIGURE_ASSESSMENTS {
    string figure_id PK
    datetime assessed_at
    string model
    int format_version
    string language
    string result_json
    string applied_json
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
  DRAWING_ANALYSES {
    string drawing_id PK
    datetime analysed_at
    string model
    int format_version
    string language
    string result_json
    string applied_json
  }
```
`figures.drawing_id`, `drawings.source_id`, `backdrops.source_drawing_id`, `figure_tags.figure_id`, `backdrop_tags.backdrop_id`, `figure_metadata.figure_id`, `drawing_metadata.drawing_id`, `drawing_analyses.drawing_id`, `figure_part_analyses.figure_id` and `figure_assessments.figure_id` cascade on delete. A review save (`saveFigures`) updates a kept figure's row in place, inserts the new ones and deletes only the removed ones, so the cascade reaches only removed figures and every row linked to a kept one stays, whatever a newer version linked to it too (schema 13, review E3; `test/architecture/figure_links_guard_test.dart` finds every table with a foreign key to `figures` and checks it); rows with dependants are never replaced, `backdrops.flat_drawing_id` is set null (foreign keys are switched on when the database
opens). Stored strings are fixed names, not Dart identifiers: origin `scanned`/`without_actors`/`backdrop_image`, default role
`fixed`/`movable`/`actor` (through one mapping in `row_codec.dart`, so a value can be added; unknown text reads as `actor`, like the migration's fallback), view `side`/`top`/`front`/`none` with `heading_deg` (side 0 or 180, top 0..359, else null; one mapping, a combination the model doesn't allow reads as side/0), a backdrop's base JSON (`paper` with its fill, or `drawing` with `choices` `keep`/`remove` per figure id; an unknown choice is rejected, not read as a default), an item's `id` and `facing` `left`/`right` (the look wanted on stage); times are ISO-8601 text in UTC. Figures list in save order (`figures.save_order`: each write takes the next value; a review save gives every cut-out it saves a new one in the drafts' order, so the drawing's cut-outs move to the end as a re-insert did; a field write and a replaced plate keep theirs),
drawings newest first. `backdrops` and `backdrop_tags` are legacy (ADR-0013): no longer written, read only by
the handover (oldest first) and dropped before the beta.

Files under `<app documents>/drawings/`: `drawings/<id>.jpg` (the cropped, straightened drawing, JPEG q90, long side ≤ 2048 px),
`thumbs/<id>.jpg` (long side 512 px, JPEG q85: decoded at that size by `dart:ui`, whose codecs refuse a cut-off
file, and encoded by OpenCV in `Isolate.run`; plan [scan-session](../plans/m3-ai-scan-1-scan-session.md)), `sprites/<id>.png` (RGBA, box size)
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
rows are cut-outs; the plate backfill makes the automatic plates. v7 → v8 (ADR-0015 as amended 2026-12-11): the
`figures` table is rebuilt; `suggested_role` becomes `default_role` (`scenery` → `fixed`, `prop` → `movable`, `actor`
and any unknown value → `actor`) and `speaks` becomes `makes_sounds`; plates become `fixed` and silent; rows, tags,
metadata and the save order are kept (no snapshot table). v8 → v9 (ADR-0017 amendment, plan
[ai-scan](../plans/m3-ai-scan-3-ai-scan.md)): `figures` gets `family_edited` (the fields the family set, comma-separated
names `name`, `defaultRole`, `makesSounds`, `orientation`; unknown names ignored), every existing name marked as the
family's; the empty table `drawing_analyses` is created. v9 → v10 (ADR-0017 amendment, plan
[figure-parts](../plans/m3-ai-scan-7-figure-parts.md)): the empty table `figure_part_analyses` is created (one row per
figure: when, model, parts format version, language, the AI's parts and the parts before; `library/data/parts_record_codec.dart`,
record version 1). v10 → v11 (plan [scan-follow-ups](../plans/m4-story-spike-2-scan-follow-ups.md)): `figures` gets
`found_by_ai` (false for every existing figure). v11 → v12 (plan
[ask-the-ai-again](../plans/m4-one-tap-story-7-ask-the-ai-again.md)): the empty table `figure_assessments` is created
(one row per figure, cascade on delete: when, model, format version, language, the assessment and what it changed;
`library/data/figure_assessment_codec.dart`, record version 1). v12 → v13 (plan
[review-fixes-one-tap-story](../plans/m4-single-review-fixes-one-tap-story.md), review E3): `figures` is rebuilt with
`save_order` (no default) filled from the rowid, so the save order is a column and a review save can update kept rows
in place; rows, ids, tags, metadata and every linked record are kept. Metadata sections are versioned JSON read by `metadata_codec.dart`
(`measured` by `measured_version`, `description` by its `version` key; a measured section it can't read (newer) reads
as absent and is not overwritten). The description (version 3 since plan [mouths](../plans/m4-one-tap-story-6-mouths.md):
the figure's `mouth`; versions 1 and 2 read strictly, as "no mouth") keeps unknown keys in `unknown` and writes them
back; a newer version is read as far as this version understands it (missing keys empty, unknown words skipped) and is
never rewritten: the description writes refuse it (`StateError`, ADR-0026). The parts record (version 2: `mouth` in
the result and in "before"; version 1 reads as "no mouth") keeps unknown keys too and a newer one reads leniently but
is never replaced. The scan record (version 3 since plan [glow-tags](../plans/m4-lighting-looks-2-glow-tags.md),
ADR-0026; version 2 reads as "no light words") keeps unknown keys on every object it reads and writes them back, keeps
an unknown word of a closed list in a finding as stored under its own key, and reads a newer version as far as it understands it
(before, architecture review A8: as none); `applyAnalysis` refuses to replace a newer one (`StateError`) and
`applyAnalysisTo` leaves it alone ("back to the background" under a newer record only deletes the figure); the same refusal holds for `applyParts` over a newer parts record; the scan and parts runs ask `canStoreAnalysis` / `canStoreParts` before they send, so
nothing is paid for that can't be kept, and show "That didn't work" without "try again" (`AnalysisNotStored`); a broken row may be replaced.

Thumbnails made before plan [scan-session](../plans/m3-ai-scan-1-scan-session.md) are `thumbs/<id>.png`;
`thumbnailBytes` reads the JPEG first, then the old PNG, and deleting a drawing deletes both. `ThumbnailBackfill`
(started by `drawingLibraryProvider` last, after the metadata backfill) makes each old thumbnail again as JPEG from the
stored drawing and deletes the PNG, one drawing at a time, idempotent and stoppable; a drawing whose file is missing
keeps its PNG.

## Scanning drawings
The start screen and the library's Images tab open `ScanScreen`: "Take a photo" (system camera) or "Choose photos" (system photo picker, up to 10
at once, no full photo-library access because no metadata is requested). Each photo gets its own crop step: OpenCV
looks for the sheet, the family drags the four corners (56 dp handles, a magnifier above the finger, a shake when a
move would make the quadrilateral non-convex), can reset them, turn the drawing a quarter (the arrow on the top side
moves one side clockwise) or skip the photo, and saves. **In the look** (plan
[design-scan](../plans/m5-themes-design-11-design-scan.md), usability finding U7): every step is a `PaperScreen` with
its own written title ("Scan a picture", "Picture 1 of 2", "Scanned"), the step's instruction is a paper note under
the heading (`PaperScreen.note`), and the photo lies on the neutral mat (`DrawingMat`) with half a handle of room on
every side, so each corner handle (a drawn ring, an `OverlayMark`) keeps its whole 56-point hit area inside the
picture area and never lies under the instruction; the up mark stays whole after "Turn" (it sits inside the paper).
The step's buttons stand under the photo, beside it when the screen is wide; with enlarged text they take at most
42 % of the height and scroll. The session ends with the drawings saved in it ("Scan more" or
"Done"). Each saved drawing is a `Drawing` with origin `Scanned`; the library's Images tab shows them newest first.

The session's rules live in `ScanSession` (`scanning/presentation/scan_session.dart`, a `ChangeNotifier` like `ReviewController`,
plan [scan-session](../plans/m3-ai-scan-1-scan-session.md)); `ScanScreen` renders its state and forwards taps. Phases:
`pick`, `finding` (reading the photo, finding the paper), `adjust` (the crop step: `moveCorners`, `resetCorners`,
`rotate`), `saving` (straighten and `addDrawing`), `done` (the session's saved drawings; `more` starts another round).
It talks only to the ports `PhotoSource`, `PaperScanner` and `DrawingLibrary`. Rules: at most `maxPhotosPerSession`
photos per round (more are discarded at once); a saved or skipped photo is kept (only in the app's temporary
storage, never logged) until the round ends (`done`) or the session ends early (`cancel`, the screen closing), then
every photo of the round is discarded; an unreadable photo is discarded at once, noted, and the next one follows. In a
crop step after the first, `back` (the app bar's back arrow and the system back, through the screen's `PopScope`) goes
to the previous readable photo's crop step with the corners it was left with, and the current photo keeps its own;
saving a photo again stores the new drawing, deletes the one saved for it earlier in the session (`deleteDrawing`; it
has no figures yet) and puts the new one in its place in `saved`; skip leaves an earlier save as it is; on the first
photo and once the round is done, back leaves the screen (plan [ai-review-fixes](../plans/m4-single-ai-review-fixes.md),
Decision 3). Back while a later photo is read ("Looking for the paper …") goes to the previous photo once the photo is
read, also when it turns out unreadable (`ScanSession._backPending`); while the first photo is read or a drawing is stored it is ignored. Leaving with
drawings saved in this session (back on the first photo or after the round) asks `askToLeaveUnreviewed` first, naming
the photos not saved yet, which "Stop" drops as before; the summary's "Done" button doesn't ask (plan
[exploration-fixes](../plans/m4-single-exploration-fixes.md), U20). A failed save goes back to the crop step with the photo kept; a second tap while a step runs does
nothing; nothing is stored after the session closed during straightening. At the end the family may let the AI analyse the
session's drawings (see "The AI scan").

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

**One "Find figures"** (plan [one-tap-story](../plans/m4-one-tap-story-2-one-tap-story.md), 2026-12-20): the end of a
scan offers one "Find figures". With an AI account connected (`aiAccountConnectedProvider`) and the switch "With the
AI" on (default on, remembered on the device; off on the screen while Kritzel AI is the way and not set up yet,
`aiNeedsSetUpProvider`, until the family turns it on, so a scan never opens its set-up unasked; plan
kritzel-ai-provider), the AI scan runs first for the saved pictures (consent and cost gate as
below), then the review cuts with the AI's boxes and the model; without it the review cuts as before. "Stage set from
an image" offers "Find the figures" for a picture without cut-outs and comes back with the AI's draft preselected.

**The chain** (`FindFigures`, ADR-0017 amendment of 2026-12-20): `straighten` → `estimate` → `run(drawing, analyze:,
hint:, save:)` with progress (`Analysing`, `Analysed`, `AnalysisFailed`, `Cutting`) and one end (`FiguresSaved`,
`FiguresFound`, `FindFailed`, `FindStopped`); a failed scan goes on without the AI; `cancel()` ends after the running
step. Its caller is `stories`' one-tap story; the family's prompt goes along as the scan's hint (a text part after the
picture: a name or role it clearly gives for a drawn figure is used, nothing is invented; the record doesn't keep it).
For a picture that already has part of it (plan
[one-tap-from-anywhere](../plans/m5-themes-design-8-one-tap-from-anywhere.md)) the chain runs the later steps alone:
`run(…, look: false)` cuts and finds the parts without a second AI look (a picture looked at but not cut), and
`findParts(drawing, …)` only asks for the parts of a saved picture's actors that have none
(`FindParts.actorsWithoutParts`; whose parts are asked for is one rule, `isPartsActor` in `library`). What a picture
has is `FigureCatalog.progress(drawing)` → `PictureProgress` (`aiLooked`, `figures`, `actorsWithoutParts`, `isCut`);
which steps a run skips is `stories`' rule.

**"What next?"** (plan item-pages-and-links: a flow ends on what it made). A scan that goes through the review ends
on `ScanWhatNextScreen` (`scanning/presentation/what_next_screen.dart`) instead of where it began: the figures cut
out of the scanned pictures and the pictures themselves, each a link to its page through `drawings`' door, then
"Story in one tap" (the app's `storyInOneTapProvider`, when wired and for at most six pictures; then the filled
button) and "Make a stage set" (the app's `MakeStageSetDrafts`, when wired), "Scan more" (another scan in its place)
and "Done".
The review (`FigureReviewScreen.then`) and the AI's results (`AiResultsPager.then`) go on to it in their place when
they are finished; leaving either with back closes as before, to where the scan began. "Done" on the scan screen
without finding figures closes too.

## The AI scan
Plan [ai-scan](../plans/m3-ai-scan-3-ai-scan.md), [ADR-0017](../architecture/adr/0017-ai-scan.md) with its amendment.
Two places send a drawing, both in the foreground and only after the parent's consent (`ensureAiConsent`, behind the
parent gate the first time):
- **At the end of a scan**, "Let the AI analyze and name the figures" under the send notice
  (`AiSendNotice.estimated`: the number of pictures and their summed estimate). `AiScanRun`
  (`ai_scan/presentation/ai_scan_run.dart`) sends one request per picture in order; each row shows waiting, running, the
  result ("3 figures found") or the failure's message with "Try again" (and "AI settings" where the way out is there);
  "Stop" ends after the running request, and leaving the screen stops the same way. "Find figures" waits while a
  request runs; skipping the AI keeps the flow as before.
- **From an image's menu**, "Let the AI analyze": a dialog with the notice (for an analysed image first "Analyzed on
  …", analysing again replaces the AI's values, the family's stay; cancel sends nothing), then the progress and the
  summary ("3 figures named, 1 more found").

Every answer is stored and applied the moment it arrives (`DrawingLibrary.applyAnalysis`, one transaction): the
record in `drawing_analyses` (the whole answer with its extras and figures without a box, what changed, the unmatched
findings, and the findings the family put back into the background (`rejected`); `library/data/analysis_codec.dart`,
record version 3, a version-1 record reads with none rejected, a version-2 record with no light words), the drawing's description, and per matched figure (IoU ≥ 0.3
of the boxes in 0..1, then mutual centre containment; `library/domain/finding_match.dart`) the name, default role, "makes
sounds", orientation and description, each only where the AI gave a value and the family hasn't set one (a figure's
`familyEdited`, a description's `editedByFamily`; a name the previous analysis set may be replaced). Plates are not matched (their box is the whole drawing); a finding whose figure was deleted is open again; a stored
description this version can't read is left as it is. `Drawing.analysedAt` marks an analysed drawing (a small mark on its thumbnail); a figure
whose name is the AI's says "Named by the AI" in its sheet and in the review until the family changes it. The figure
sheet shows a figure's fields with `FigureFields` (below), then the family's own tags (`TagEditor`).

The review (`ReviewController`) reads the stored record: new figures it finds take the unmatched findings' name, role,
"makes sounds" and orientation (`withFindings`, `ReviewFigure.ai`; also after "Find figures again"); a field the family changes or clears in the review is
theirs.

**The cut assist** (plan [ai-cut-assist](../plans/m3-ai-scan-4-ai-cut-assist.md), ADR-0017's second amendment): before
matching, `assistCut` uses the open findings' boxes to fix the local cut, on the device. First, pieces of one figure
lying inside a finding's box (two or more, together matching it clearly better than any one; `findJoins`) are joined,
clipped to the grown box (owner, 2026-12-17). Then a figure holding findings that
cover less than 70 % of its box is split at their centres inside their boxes (grown by 4 %; `findMerges`,
`FigureCutter.separate`); the rest stays a figure of its own. A finding no figure shows is cut inside its box
(`FigureCutter.cutInBox`: GrabCut kept to the ink; none when it is too small or fills the box to all four sides).
Plates, fixed figures, saved references and findings on them are left alone. Those figures carry `foundByAi`: a
sparkle badge on the canvas ("Found by the AI") and a hint when selected. Saving stores the mark with the figure
(`Figure.foundByAi`, schema 11; plan [scan-follow-ups](../plans/m4-story-spike-2-scan-follow-ups.md)); it records
where the cut came from, stays through every edit and shows as the "Found by the AI" badge at the top of the figure's
fields in the figure sheet and the AI results pager. A merge of two or more figure findings is seeded with each
finding's own area (`splitSeeds`: the figure's pixels in its box that no other box covers, an inner box keeping its
pixels against a box that holds it; the centre when none is left), several seeds per part (`FigureCutter.separate`'s
`groups`); with fewer, the centres. A split part whose box IoU with its finding is under
`CutAssistRules.minSplitIou` (0.4) is no match: that finding is cut in its box instead. An image whose record still has open
findings with a box offers "Cut out the N figures the AI found" (its menu, `drawingCutAiFound`, and the analysis
result, `aiAnalyzeCutFound`; `StoredAnalysis.findingsToCut`): a "Cut more" round (`aiFoundOnly`) proposing only the
figures that show one (a background finding on a saved background figure is not counted: it is that figure; a
finding whose cut fails stays open and offered). If a split or a cut fails, the review loads as without the assist.
On the six real photos with the default model's answers: actors acceptable without a tap
2 → 15 of 18 (17 of 18 with the own-area seeds, plan scan-follow-ups); on the 17 made-up photos that replaced them in the
repository (plan [replace-real-drawings](../plans/m5-single-replace-real-drawings.md), [evaluation](../evaluations/made-up-drawings.md)) 42 of 73 actors and 38 of 92 items (43 and 37 on the Linux CI runner) ([evaluation](../evaluations/ai-scan.md), "Cut assist", `test/features/drawings/ai_cut_assist_eval_test.dart`). Saving stores the values before the AI in the record and applies the findings to the saved figures
(`applyAnalysisTo`); typed names and picked orientations of new figures are marked as the family's.

**The cut-out model** (plan [cut-out-fix](../plans/m4-single-cut-out-fix.md), [ADR-0025](../architecture/adr/0025-cut-assist-on-device-model.md)):
when the build carries EfficientSAM-S (`FigureModel.available()`), `assistCut` cuts the open findings with a box with
the model instead (one encoder run per drawing, one decoder run per box, within `CutAssistRules.modelTimeout`, 30 s;
`FigureProposals` and `ReviewController` take another limit as `modelTimeout`, which only the device test
`cut_out_model_test` uses, 150 s on CI's stalling emulators):
each mask grows with the ink pieces it touches (`FigureCutter.growWithInk`), a pixel two findings claim goes to the one
whose box alone holds it, else to the smaller box (`arbitrateFindings`, `cut_repair.dart`; a heart inside the owl's box
is the heart's), an empty mask is cut in its box as above, a mask that is a saved figure is left out; the local
figures lose the taken pixels, and a rest (opened by 2 px) of at least `minKeptPartShare` stays a figure without a
finding; the open findings the model didn't take (a background finding over a background element) match the local
figures as below. The model's check (`available()`, on Android the first copy) counts against the same time limit, and
a run past it is told to stop (`cancelled`) and frees its sessions; runs never overlap. Without the model, on a
failure or after the timeout, the steps above run, then a repair (`_repaired`):
the leftovers are joined to a finding's figure (whole when at least 60 % lies in its grown box, else their part in the
box touching it; a background piece only to a background finding; a leftover in several findings' boxes only to the
smallest; never one holding another finding's centre; `withLeftovers`), holes filled, cut to the ink within 4 px
(`trimToInk`), the actors' boxes take back pieces of their own figure that leftovers or actors hold
(`boxesArbitrate`), holes filled; the repaired figures arbitrate with actors first. The model's files come through
`BundledCutOutModel` on `PinnedPack` (`lib/core/pinned_pack.dart`, [ADR-0045](../architecture/adr/0045-models-come-with-the-app.md); 53 MB
at half precision; iOS in place, Android a checked copy in `<app support>/drawings/cut-out-model/efficientsam-s-v2/`); `EfficientSamFigureModel` opens its sessions per call and
closes them; its licence is on the licence page (`registerCutOutModelLicence`, called from `runKritzelTheater`, `lib/app/run_kritzel_theater.dart`). On the
six real photos with the default model's answers ([evaluation](../evaluations/cut-out-quality.md), "Fix"): the model
path 18 of 18 actors whole, the fallback 17 of 18 (`checkWholeFigure`, sprite included,
`test/features/drawings/review/cut_out_quality_eval_test.dart` with the recorded model masks, now on the made-up set
in `test/fixtures/drawings/photos/model-masks/`: the model path 30 of 73, the fallback 21 of 73, the misses listed in its
README; the real model on the device in `integration_test/cut_out_model_test.dart`, 11 of 18 on the six made-up device copies on an Android emulator, the test's floor).

**Checking the results** (plan [ai-results-review](../plans/m3-ai-scan-5-ai-results-review.md), ADR-0017's third
amendment): `AiResultsPager` (`ai_scan/presentation/ai_results_pager.dart`) pages through each picture and its cut-outs (left
to right); it opens from the analysis result ("Check the results", `aiAnalyzeCheck`), after the review of photos
analysed at the end of a scan (`FigureReviewScreen.checkAiResults`: the last save goes on to it for the analysed
pictures) and from an analysed image's menu ("AI results", `drawingAiResults`). The pager and the figure sheet share
the field widgets (`figure_fields.dart`: `FieldRow`, `FigureFields`, `AiTagChips`; `drawing_fields.dart`:
`DrawingFields`); each field edits in place and writes at once as the family's. A field still holding the AI's value
shows a small undo back to the value before the AI (`AppliedFigure.canUndo`/`canUndoDescription`,
`AppliedAnalysis.canUndoDrawing`); the undo is the family's too, so analysing again keeps it. After an undo the row
shows a redo instead (`fieldRedo-<id>`, "Put the AI's value back") while the field holds the value from before the AI
and that differs from the AI's (`canRedo`/`canRedoDescription`/`canRedoDrawing`, `StoredParts.canRedo`; plan
[ai-review-fixes](../plans/m4-single-ai-review-fixes.md), Decision 4); it writes the AI's value (`redone…`) as the
family's, and while the fields stay open its undo shows again (`afterRedo`: the family mark the redo left doesn't
count), so undo and redo take turns; a hand edit to another value ends both, and opened again later, a redone field
counts like a hand pick of the AI's value (no undo). No new stored state: the record holds both values. Fixed tag
words are shown localized (`ai_labels.dart`), open ones as stored.

The pager's app bar back and the system back go to the previous page and leave on the first ("Done" leaves from any
page; with `then`, the scan's "What next?", "Done" goes on to that screen in the pager's place). The page of every
cut-out has "Not a figure" (`aiResultsToBackground`; owner, 2026-12-25: not only figures the AI found), the one way
`putFigureBack` (see "Item pages, doors and 'New' marks"): after one question that names where the figure is used
(no parent gate: a correction of the scan, not a delete) the figure is deleted
through `FigureDeleter` (`library/domain/figure_deleter.dart`, provided by `figureDeleterProvider`), the one delete the
Figures tab uses too: `deleteFigure` (record, files, tags, metadata, parts record; stage sets that showed it skip it),
then for a cut-out its drawing's automatic plate painted again in the background (one cut-out fewer painted out, so its
area shows the drawing again; redone at the next start if it fails, see "Background plates"). The page goes, the picture's other figures are numbered again and the next page shows
(the previous one at the end); a picture whose last figure goes keeps its picture page. A figure matched to a finding
goes through `FigureDeleter.putBackIntoBackground` → `DrawingLibrary.putBackIntoBackground` (plan
[exploration-fixes](../plans/m4-single-exploration-fixes.md), Decision 1): in the same transaction as the delete its
finding moves into the record's `rejected` (`rejectFinding`, `apply_rules.dart`; refused for the automatic plate and a
figure without a match; under a newer record the figure is only deleted and the record left as it is, plan glow-tags), so neither `reopenDeletedFindings` nor "Cut out the N figures the AI
found" (`findingsToCut`) offers it again, and applying the record to new figures skips it; a new analysis starts a new
record without rejections. A figure without a match (cut by the cut assist, then not matched) is deleted as before.
A figure deleted in the Figures tab still opens its finding again (it is meant to be cut again).

**Finding parts** (plan [figure-parts](../plans/m3-ai-scan-7-figure-parts.md), ADR-0017's fifth amendment): never
part of the scan; only on the family's request, per figure or for figures it picks. The figure fields (figure sheet and
the pager's figure pages) have a parts row: "Find parts (AI)" when the figure has none, "Find again" in the row's menu
when it has some; a figure under 200 px on its long side (`AnalysisLimits.minPartsLongSide`, `canFindParts`; plates
never) says it is too small instead of sending. An image's menu has "Find parts of figures" (`drawingFindParts`,
`FindPartsScreen`): the image in the existing `DrawingFigureChooser` with the actors big enough chosen at first, a list
below marking figures that are too small or already have parts, and "Find parts of N figures". Both ask once
(`findPartsWithAi`: the send notice with the estimate and, when chosen figures already have parts, "3 of 5 figures
already have parts. Find them again? This replaces them."), then `ensureAiConsent`, then `FigurePartsRun` sends one
request per figure (the stored sprite as `PartsInput` with the figure's name and "what"; the analyzer lays it on white
at 768 px) with the scan's progress rows, "Try again" and "Stop". Each answer is applied at once
(`DrawingLibrary.applyParts`, one transaction): the record in `figure_part_analyses` (the AI's parts and the parts
before, extras kept) and the description's `parts` replaced as the AI's (the family's parts mark dropped, other fields
kept). The row shows the parts as chips (label, colour; tooltip with summary, link and what it hangs on) above the
sprite with each part's box, attach point and a line to its parent (`PartsOverlay`, `parts_overlay.dart`); tapping a
chip highlights its part, its ✕ (a 48 × 48 target, `RemovableChip` in `lib/core/widgets`, also used by the AI's tag
chips and the `TagEditor`) removes it (children move to its parent; a family edit) and shows "Part removed" with
"Undo", which writes the parts back as they were (one level; plan [exploration-fixes](../plans/m4-single-exploration-fixes.md),
U18 and U26). The note is the look's (`showNote`, at the top edge, above sheets too). Undo (`StoredParts.canUndo`)
shows while the parts are still the AI's answer and differ from before, and writes the parts before as the family's;
then a redo puts the answer back (`StoredParts.canRedo`/`redone`, as for the other fields).
Parts are suggestions for M6 (animating a part, cutting it out and attaching it again); nothing uses them yet.

**The mouth** (plan [mouths](../plans/m4-one-tap-story-6-mouths.md), ADR-0017's amendment "the mouth, and parts in
the one-tap chain"): the parts answer (format 2) also has `mouth`, the box around the drawn mouth (`[]` for none),
stored as `FigureParts.mouth` in the record and `FigureDescription.mouth` beside the parts (one field for undo and the
family's edits). The overlay draws it as a dark box (`mouthColour`) with a "Mouth" / "Mund" chip; its ✕ removes it
("Mouth removed", undo). Removing a part keeps the mouth. The stage opens and closes it while the figure speaks
(`theater`, "Talking"). Setting one by hand waits for an improved figure editor.

**Parts in the one-tap chain:** the use case `FindParts` (`ai_scan/domain/find_parts_use_case.dart`) sends, stores and
applies a parts request (`call`, what `FigurePartsRun` does per figure) or the parts of a drawing's actors
(`forActors`, after `actorsOf` read the saved figures back with the scan's roles: not `fixed`, `canFindParts`). The
chain (`FindFiguresChain`, optional `findParts`) runs it after the save when it analyses (`FindingParts`,
`PartsFound`); the one-tap chain asks per drawing (`oneTapPartsAsking`, `drawing_parts_request.dart`,
`drawing_parts_response.dart`: the straightened picture with up to eight actors' boxes as text, the answers mapped
into each figure's box), within the parts budget the gate's estimate counted (`partsBoundUsd`: twelve actors per
picture).

**Asking the AI again** (plan [ask-the-ai-again](../plans/m4-one-tap-story-7-ask-the-ai-again.md); ADR-0017, amendment
"asking the AI again for one figure"): after the family changed a figure (its cut, its name, its parts), "Ask the AI
again" / "Die KI nochmal fragen" (`figureAskAgain`, in `FigureFields` after the colours) sends that figure's sprite on
white with its current name and, only when the family set it, its "what" (the model repeats a "what" it is sent;
live check in `docs/evaluations/ai-scan.md`) (`FigureInput`, `figure_assessment_request.dart`: the scan's figure fields
without box and colours) behind the send notice, consent and cost gate; a figure under 200 px says it is too small
(`figureAskAgainTooSmall`, `canAssessFigure`). The use case `ReassessFigure` re-reads the figure, sends, stores the
answer in `figure_assessments` (one row per figure, the latest; record version 1, unknown fields kept, a newer record
never replaced) and applies it with `applyAssessment` (the scan's `applyFinding`: the family's values win);
`latestApplied` picks the newer of the drawing's scan entry and the figure's assessment for the undo and the next
apply, so an undo goes back to the value from before the AI first changed the field (a review save keeps the kept
figures' records; the review's late match of an assessed figure to an open finding replaces its record with the scan
entry). `askAgainWithAi` asks and shows
progress like the parts run (question, Stop, Retry, Settings, "n changes"). It is on the AI results' figure page (next
to "Put back into the background"; the page's note on unknown elements counts the assessment's too) and in the
library's figure sheet, for every cut-out figure; the review's "saved" note offers it (`reviewSavedAskAgain`) for the
saved figures whose cut changed (`ReviewSession.recut`) and that the AI found.

Failure messages (`aiScanFailureMessage`): the AI's problems through `ai_access`' `aiProblemMessage` (not connected,
no consent, key refused, no credit, too many requests (the free models' daily limit with its reset time), offline,
provider unavailable, the model can't be used (any more; choose another in the AI settings), unreadable answer (try
again)); the scan's own: picture couldn't be prepared, and "That didn't work" when the answer can't be stored because
the record or description it would replace was written by a newer app version (`AnalysisNotStored`, left as it is;
architecture review A8). The schemas are built with `ai_access`' `PortableSchema` and read with `FieldReader`, an
`AnswerReader` with boxes, points and tags (`TagSet.fromAnswer`, shared with `stories`).

**Lights and glows** (plan [glow-tags](../plans/m4-lighting-looks-2-glow-tags.md), ADR-0017 amendment "lights and
glows"): the scan (format 3) and the assessment (format 2) ask per figure its `light` words (what kind of light it is:
sun, moon, star, lamp, candle, fire, window, rainbow, magic, other light) and `glow` words (`optional` and a colour
hint), and the scan asks that every drawn sun, moon and star be a figure of its own with the role `fixed`
(`scanLightsParagraph`, before the family's words). The words are figure tags (no new stored form); since plan
[effects-round-2](../plans/m4-single-effects-round-2.md) their category is `lightsource` ("Light source" /
"Lichtquelle"), while the scan's request and answer keep the wire key `light` and its format-3 glow words
(`scanTagKey`, `scanGlowWords`, `scanTagWords` beside the request map them; owner, Q2: until plan B measures the scan
again); the AI results and
the figure sheet show and edit them in their own rows (`light_fields.dart`, placed by `FigureFields` after the tags
row, which leaves them out), one light word and `optional` plus one colour hint, each row with its own undo and redo.
`FigureCatalog.lights` gives the light findings that no painted-out figure matches and that don't lie mostly inside
a painted-out figure's box (`plateLights`: a light cut as a figure or as part of one left the plate, one put back into
the background is on it again); the theater uses them from plan 5 of the batch.
`FigureCatalog.clouds` gives the drawn clouds by the same rule (`plateClouds`: the findings whose kind words name a
cloud, `SkyTags`; plan [drawn-clouds](../plans/m5-lights-stage-6-drawn-clouds.md)). Both read the one plate rule of
`plate_findings.dart` (review "Lights & stage" H4): for the automatic plate (no `plate:`), every cut-out is painted
out; with `plate:` for one plate, a stage set's chosen plate (`ChosenRemoved`) counts only the cut-outs it painted
out, so a cut-out light or cloud it kept is still on it (a kept sun is the stage's key by day); a figure that is no
plate of the drawing reads none. `DriftDrawingLibrary` only reads the rows (one helper for both). A chosen plate
keeps no boxes of its own: a cut-out deleted or put back since it was made no longer counts as painted out (until
ADR-0034's repaint), and a re-cut one counts with its new box (follow-up in `TASKS.md`).
Nothing about images, prompts or answers is logged.

**Language check (plan [language-check](../plans/m5-easy-ai-access-content-safety-3-language-check.md)):** the scan,
"Find parts" and "Ask the AI again" label the family's texts they send (`ScanTextKind`: the one-tap `hint`, a
figure's `figureName` with its id) and map the gateway's language check to `AnalysisUnsuitableRequest` (nothing sent;
"Show where" names the place, a figure without a fix since `ai_scan` can't reach the Figures tab's sheet) and
`AnalysisUnsuitableAnswer` (the answer kept; "Show anyway" behind the parent gate applies it with no new request:
`flagged:` on `AnalyzeDrawing`, `FindParts`, `ReassessFigure`). "Report this" on the AI results' pages
(`aiResultsReport`) sends a mail draft through `ai_access`.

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
   inverted distance (0.2), so each figure floods up to its own outline (`library/data/imaging/outline_relief.dart`, shared with the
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
±1. At the time of writing: separate 0.97–0.99, touching 20 of 20 (IoU mostly ≥ 0.9), noisy counts exact. The test
photos are the 17 made-up ones in `test/fixtures/drawings/photos/` since plan
[replace-real-drawings](../plans/m5-single-replace-real-drawings.md) (2026-12-23; `test/support/test_photos.dart` reads
another folder of the same layout from `KRITZEL_PHOTOS_DIR`, e.g. the real set kept locally); the numbers below are the
six real photos' (then `test/fixtures/drawings/real/`, ground truth in `expected.json`, plan
[segmentation-refinement](../plans/m2.5-figure-model-library-3-segmentation-refinement.md)) are measured: paper corners within 3 % of the photo's
long side (full-frame sheets 4 % with the inset), *ideal* (a candidate with box IoU ≥ 0.7 holding no other actor's
seed) reported per photo, *acceptable* (after seed taps, a part with box IoU ≥ 0.6 holding only its own seed) asserted
for every actor except the known gaps listed with their numbers in the photos' README, measured with one tap per actor
(A) and with an extra tap on each background element merged with an actor (B). With the boxes widened to the whole
figures (owner, 2026-12-11): ideal 2/18, acceptable A 3/18, B 7/18 (with the earlier, too tight boxes 1/18, 5/18,
6/18). Items (props and scenery, 36, confirmed by the owner on 2026-12-11) are measured the same way
and reported only: ideal 7/36, acceptable A 15/36, B 15/36. Colour and
stroke-width cues were measured and left out (they raised no count). On the made-up set: paper corners 11 of 17 within
the bound, candidates at least the actors on 15 of 17, ideal 14/73, acceptable A 16/73, B 20/73 (19/73 on the Linux CI runner), items A 21/92, B
17/92; every miss is a named gap in the set's README ([evaluation](../evaluations/made-up-drawings.md)).
**Time bound:** a 2048 px drawing should segment in under 3 s on the CI simulators and emulators; the integration
test fails above 10 s and reports the measured time.

## Reviewing figures
After a scan session, "Find figures" on the summary opens the review of the session's drawings, one after another
("Next" saves and goes on, the last "Save" closes it); in the library, a drawing's "Edit cut-outs" opens its review. A drawing with saved
figures loads them for editing (masks from their PNGs) instead of segmenting again; "find figures again" in the menu
replaces them with fresh candidates (one undo step); a fresh figure that overlaps one already there by half or more
(IoU) keeps its library id and default role. A saved figure whose mask file is missing is rebuilt from its sprite's alpha; if
neither can be read, the drawing doesn't open (rather than dropping that figure on save) and offers "Try again" and
"Skip" (on to the next drawing). Leaving with unsaved changes (back, system back) asks "Save", "Discard" or "Cancel";
the session is clean when its history step is the one loaded or last saved, so undoing back to it counts as no change.
With several drawings, back on drawing n > 1 opens drawing n − 1 again in the same mode (a drawing whose figures were
saved loads them; saving again replaces them); in the leave question "Discard" drops this drawing's changes and goes
back too, "Save" saves and goes back (saving the only drawing left to review closes or goes on to the AI's results, as
its "Save" button does). Back on drawing 1 while later drawings were never left forward (saved or skipped) asks the
shared question `askToLeaveUnreviewed` (`library/presentation/leave_unreviewed.dart`: "Stop here?", "N pictures are
saved but their figures aren't cut yet …", "Stop" / "Continue"; plan
[exploration-fixes](../plans/m4-single-exploration-fixes.md), U17).
Every successful save re-renders the drawing's automatic background plate in the background.

**"Cut more from this image"** (`FigureReviewScreen(drawings: [d], mode: ReviewMode.more)`, from the drawing's action
sheet above "Edit cut-outs"): the drawing's saved cut-outs are shown as dimmed, numbered references outside the
session (never saved, deleted or changed); the session starts with fresh candidates minus those whose mask overlaps a
saved figure with IoU ≥ 0.8 (`withoutExisting`); every tool works as in "Edit cut-outs", plus **"Copy in"**, which
turns a tapped reference into a new figure with the same mask, name, default role and "makes sounds" (not linked to it), so it can be merged
with other parts into a combined figure. The title says "Cut more" and the save button "Add figures" (German "Hinzufügen", short enough for a phone's app bar); save calls
`addFigures` with the session's figures (none: nothing is saved), which appends them and leaves the existing figures,
their tags, metadata and the backdrops untouched. When nothing new was found, the hint says "No new figures found"
(naming "New figure" and "Copy in") and the tool row scrolls "New figure" into view.
**Feedback (usability review U10):** after "Separate" the hint says how many figures it made ("Separated into n
figures. Check each one; join what belongs together."); every save shows a note at the top edge (`showNote`) with the number of figures saved,
which stays when the review closes.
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

**Canvas:** the drawing on the neutral mat (`DrawingMat`: never tinted, textured or framed), with each figure's
outline in one of the look's two overlay colours (`OverlayColours`, by the figure's number, over a light or dark
under-stroke so it reads on any drawing), selected figures filled half-transparent with a heavier line, and a
scissors mark on figures from an automatic split ("check the cut" in the hint line while one is selected). The split
mark and the AI mark are drawn marks without a paper piece that take no taps (`OverlayMark`, usability finding U8):
only actions look like buttons. **The scissors moment:** figures that are new in the review (found, separated, cut,
tapped) lift once, one after another, each for at most 600 ms (`scissorsMoment`); more than six at once lift together
in 320 ms, and with reduced motion they are simply shown. The figures' paint has its own repaint boundary, so a brush
stroke repaints the canvas alone (`test/features/drawings/review/review_canvas_speed_test.dart`, run with
`KRITZEL_REVIEW_BENCH=1`). Zoom to 8× and pan with two fingers (`InteractiveViewer`); every tool works in image
coordinates, so zooming gives detail. Masks are edited over the whole drawing at a working size (long side ≤ 1024 px)
and scaled up to the drawing's pixels on save.

**Tools** (one active at a time; big icon buttons with labels, a vertical rail in landscape, a scrolling row in
portrait whose scroll bar always shows, with buttons sized so the last visible one is cut; choosing a tool scrolls its
own controls ("Separate", the brush sizes) into view; the hint above has up to four lines): *Select* (tap to select or deselect, several at once; a tap on paper clears), *Merge* (two or more selected →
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

**Name and look.** The review asks no role questions (plan
[default-roles](../plans/m2.6-library-stage-sets-4-default-roles.md)): the selected figure's panel (`FigurePanel`; the
side panel in landscape; on a tablet held upright a strip of a fifth of the screen's height under the canvas, which keeps
the full width with the tools as a bottom strip (usability finding U34); a bottom sheet from the compact figure row
on phones in portrait, whose button "Name and look" stands beside the figure's small picture and name) holds an optional name (40 characters typed, normalized on save; a longer AI name is kept) and
**"How is it drawn?"**: four big view tiles (from the side, from above, from the front, no direction;
[ADR-0012](../architecture/adr/0012-figure-orientation.md)); a side view shows the left/right toggle, a view from above
eight arrow buttons (45° steps) around the figure's thumbnail; switching to a side view keeps the nearer look, to a
view from above the current heading. A new figure's orientation is guessed from its pre-sorted role
(`ReviewFigure.guessOrientation`: background elements without a direction, actors and props from the side looking right,
usability review U9), and the panel says "The app's guess: tap what fits." until the family picks one (picking the
guessed one counts, one undo step; tapping the already selected "Right" counts too). The tool buttons' labels shrink to
the button's height at large text sizes instead of overflowing (`TileLabel` in a `FittedBox`, U16). Panel and row are inert while the review is busy.
"Save"/"Next" saves at once. **Offline pre-sort** (`presortDefaultRole`, silent): filling less than a fifth of its
box and at least as wide as tall (a hill line, a scribble), a band wider than 85 % and at most 40 % tall (a branch, the ground),
or touching the bottom edge, at least a third as wide and at most a quarter tall (ground) → fixed; smaller than 3 % of
the area (a sparse shape taller than wide, a stick figure, by its box, not its ink) → movable; else actor (makes
sounds), however tall. Tuned on 2026-12-14 against the segmentation of the real
photos (usability review U5): people 7/7 as actors (3/7 before), props 3/4, stroke-like leftovers fixed instead of
movable; scenery is rarely told apart by size (1/8). A figure loaded from the library keeps its stored default role and "makes
sounds"; parts made by a cut, erase or separation take the pre-sort, and a merge keeps the larger figure's values. The
family changes the default role in the figure sheet. AI suggestions replace the pre-sort in M3.

**Save** cuts every figure out at the drawing's size in one background isolate (`FigureCutter.cutOut`: box, RGBA sprite,
8-bit mask PNG) and replaces the drawing's figures through `DrawingLibrary.saveFigures`; figures loaded from the
library keep their ids, removed ones are deleted. No image is logged. The working mask is scaled up with linear
interpolation, smoothed with a Gaussian of σ = 0.7 working pixels and thresholded at 128 (`smoothMaskToDrawing`), so
edges don't step by the scale; parts narrower than 3 working pixels (pen arms, loose pixels), which the smoothing would
wipe out, are added back at nearest-neighbour scale. The stored mask is binary and its box stays tight; the sprite's
alpha is opaque inside the mask and outside it the mask blurred with σ = 0.7 px (a 1–2 px soft edge), and reading a
sprite back as a mask thresholds it at 128. Back is held while the review is busy (saving, refining, finding figures).

## Library tabs, flat images and the handover
The library is a screen of the app shell (`LibraryHomeScreen` in `lib/app`, "Library" on the start screen) with the
tabs Stories, Images, Figures, Stage sets and Sounds (in English the UI calls a drawing a "picture": the tab reads
"Pictures", German "Bilder"; exploration U29, `test/core/l10n_words_test.dart` keeps "drawing" and "image" out of
`app_en.arb`); this module provides two of the tab bodies (widgets without a
Scaffold, each loading its own data through `LibraryLoader` and loading again on every `DrawingLibrary.changes`, kept
alive while off screen so switching tabs keeps the scroll position, a failed reload keeping what was shown) and the
shared pieces in `library/presentation/library_widgets.dart`, which the Stage sets tab of `stories` uses too:
**`ImagesTab`** (a big "Scan a picture" tile that opens `ScanScreen`, then the scanned drawings; a tap opens the picture's page, `PicturePage`, which replaced the action sheet of eleven actions (exploration U24,
plan item-pages-and-links; see "Item pages, doors and 'New' marks"); "Open as scene" is gone with plan default-roles) and **`FiguresTab`** (every figure with its default-role icon and its name (a `TileLabel`: a single word shrinks to fit
rather than being cut, U16); a drawing's background plates
come first within its figures, with a badge that shows only their kind (an icon, "Background" as its tooltip); a plate
without a name of its own is named after its picture, numbered among that picture's plates with the automatic one
first (`plateNamesOf`: "Background of Dec 18", "Background 2 of Dec 18", or with the picture's title "Background of
Forest"; exploration U30), and the automatic plate shows an info button ("Goes with its picture"; a tap says it goes
when its picture is deleted) where the others have their delete; a tap opens its sheet:
sprite, name field, for a cut-out the default role as three big tiles Fixed / Movable / Actor (`DefaultRoleTiles`,
the stage set editor's words and icons) under "Starting role when placed in a stage set" and the switch "Speaks /
makes sounds" (choosing a role sets the switch to that role's default, the switch may then be changed; written at
once through `updateFigure`), for a plate its badge instead, then tags). `ImagesTab` takes an optional `TryOnStage`
callback (wired by the shell to the stories module's try-on-stage screen on the whole drawing) and an optional
`MakeStageSet` callback (wired to the stories module's stage set from an image) and an optional `MakeStory` callback
(wired to the stories module's maker; each action shows only with its callback). **"Story in one tap"** (plan
one-tap-from-anywhere) is a door the shell wires once for the whole module, `storyInOneTapProvider` (`StoryInOneTap`,
in `library/presentation/item_links.dart`; unwired or on a trip from the story maker it is null and nothing shows):
the primary action of a picture's page (`drawingStoryInOneTap`; "Make a stage set" and "Cut out more" follow), the
pick bar's action for one to `maxImagesPerStageSet` picked pictures (`imagesStoryInOneTap`) and a button of "What
next?". With `pickForStory` the tab is the picker of "From my pictures": it is in pick mode from the start, a tap
picks, the bar has that one action, nothing can be deleted or scanned, and "Done" or back leaves the screen.
`FiguresTab` takes an optional
`MakeStory` too: "Make a story" is the bar's door and starts pick mode (a tick on each picked figure, background plates not
pickable; see "Finding things"); nothing is stored. **`DrawingFigureChooser`** (exported, generic) shows a drawing contained in its box with its cut-outs'
outlines (from their masks, read with `FigureCutter.readMask` and scaled to a long side of 256; the box until a mask is
read or if it can't be), numbered 1.. in list order in the look's overlay colours, each tappable (`onToggle`); larger targets
lie below smaller ones (at least 32 px) so a small figure on a big one stays tappable; the `marked` ones are hatched in
the second overlay colour. A number badge (`CountBadge`, takes no taps) sits inside its own figure's outline, at the
point farthest from the outline (`MaskShape.innermost`); a figure smaller than the badge has it beside it, on free
room, with a lead line to the figure (usability finding U33). The outline geometry (`MaskShape`, `mask_shape.dart`) is shared with the review canvas. `stories` uses it to choose
the parts taken out of a background plate; a `ChosenRemoved` plate made there is deleted again by `stories` when the
stage set it was made for is left unsaved or when "Change what stays" replaces it and no stage set uses it. **Finding things** (plan [library-filter-sort](../plans/m5-themes-design-6-library-filter-sort.md),
[ADR-0032](../architecture/adr/0032-one-query-shape-for-the-library.md)): the Figures and the Pictures tab start with the look's `FindBar`: one search
field with its search targets, the filter button and sheet with removable marks, the sort button, the tab's door and
"Pick". What a tab offers is its fields in domain code: `figureFields` (`library/domain/figure_fields.dart`, over
`FigureListing`: a figure with its stories and stage sets; targets name, what it is, description, tags; filters kind,
starting role, sounds, tags, the described categories, main colour, size, mouth and parts, named, used, from picture;
sort newest, name, most used, biggest; groups by picture, tag, story) and `pictureFields`
(`library_tabs/domain/picture_fields.dart`, over `PictureListing`: targets title, setting, description, the described
words, its figures' names; filters the AI looked, figures cut out, a stage set, a story, nothing made yet, the described
words; sort newest, name, most figures; groups by day and by word). The query lives in a notifier per tab (`figuresFindProvider`, `picturesFindProvider`,
`findProvider()` in `library/presentation/library_find.dart`), kept while the app runs and scoped again for a trip.
`LibraryFindBar` is the one adapter from fields, query and labels (`FindLabels`) to the look's plain values
(`findValuesOf`); `nothingFoundOf` shows "Nothing fits" with the one drop that helps (`dropsThatHelp`) and "Show all".
`stories` and `editor` use the adapter and `figureFields` through `drawings.dart`. Grouped, a tab shows headed
sections (`figureSection-…`): by picture (thumbnail and date, newest first, "Other" last), by tag (an item under
every tag it has, "No tag" last), by story (by title, "Not in a story" last). Where figures are used
comes from `resourceUsageProvider` (`allUses(figure)`), and the tab reloads on its `changes`
(`LibraryLoader(alsoOn:)`). **Pick mode** is the same on both tabs: a long press or "Pick" starts it, a tap picks or
drops, the look's `PickBar` (pinned under the bar; compact where it is narrow) shows the count, "All", "None", the
tab's actions and "Done", and back leaves it (`PickBack` in `lib/core/widgets/pick_back.dart`, always around the list so it
keeps its place; it holds the back only on the tab on screen, which the shell says through `ShownPage`). Figures: "Make a story" (with the story door), tags for all picked
(`askTagsToAdd`, no gate; a figure that already carries 20 tags keeps them and a note says so, `showTagsNoRoom`) and delete (one parent gate naming every user once; not while the users are unknown).
Pictures: "Make a stage set" (numbered in tap order, at most `maxImagesPerStageSet`; more can be picked to delete, the
action is then off with a note) and delete (their figures and plates go with them, their users named once). A figure's sheet shows "Used in": the stage sets and stories that use it as chips, or
"Not in a stage set or story yet". The Pictures tab's bar has the door "Scan a picture" (`imagesScanDoor`; the big scan tile stays at the list's
start) and, from two pictures on, "Several pictures → one stage set" (`imagesSelectSeveral`), which starts pick mode. The tab switches "Existing figures" and "Existing stage sets" are gone (plan item-pages-and-links): a picture's
page shows its figures, stage sets and stories themselves; the filter "From picture" stays in the filter sheet. Sections are headed grids (two columns on a phone in portrait, more by
width). The tag editor (`TagEditor`) shows the tags as big chips with ✕, an "Add tag" field and the library's tags as
suggestion chips (most used first, filtered by what is typed); every change is written at once (only the newest
write's result is shown; a failed write shows the stored tags again), and a tag typed but not added is kept when the
sheet closes, like a typed name. Editing names and tags needs no parent gate (organising); deleting a drawing or a
figure is behind it (`confirmByParent` in `lib/core`: hold a button for 2 s). Its dialog names the users first
(`usesOfAll` from `resources`, `usedInText`: "Used in “Meadow”, “Dragon trip” and 2 more."; a drawing: its own users and those of its
figures and plates, which go with it), then the delete proceeds; the users fall back (a placeholder figure, paper). A figure is deleted through
`FigureDeleter` (the delete and, for a cut-out, the plate painted again), shared with the AI results' "back to the
background", which needs no gate (a correction of the scan). Plans
[backdrops-and-preview](../plans/m2-capture-extract-8-backdrops-and-preview.md), [tags-and-library-views](../plans/m2.5-figure-model-library-7-tags-and-library-views.md), [library-tabs](../plans/m2.6-library-stage-sets-2-library-tabs.md), [stage-sets](../plans/m2.6-library-stage-sets-3-stage-sets.md).

- **Flat images** (`FlatImages`, [ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md)):
  `render(fill | plate, items)` paints a 2048 × 1152 JPEG (q90) for a stage set screen of `stories`: the base is the
  fill, or the plate's opaque image contained and centred on the paper colour; then the items back to front
  (`FlatImageItem`: figure, x (centre) and y (foot line) in 0..1, scale, wanted look) at their foot points with their
  scale × 35 % of the height, mirrored and turned by `displayPose`, alpha-blended, by `OpenCvBackdropRenderer` in an
  isolate; an image base with transparency (a cut-out chosen as base) is blended onto the paper. Items whose figure
  or sprite is missing are skipped. Nothing is stored: `stories` keeps the bytes. `stamp(plate, figures)` tells what
  `render` would read now (existence, orientation, an image hash), so `stories` knows when a stored one is stale.
- **Handover** (`BackdropHandover`, implemented by `DriftDrawingLibrary`): `pending()` lists the saved backdrops of
  M2.5 not yet handed over, oldest first, as `LegacyBackdrop` (name, tags, times, a `LegacyPaper` fill or a
  `LegacyDrawing` base whose kept figures come with their original place from `originalPlace`, and the items whose
  figure still exists, each with the figure's `DefaultRole` and `makesSounds`); `finish(id)`
  deletes the backdrop, its tags and its flat image (`BackdropImage` drawing). `stories` imports each one before it
  finishes it, so a crash in between imports it again under the same id (an upsert).
- **Original places:** `originalPlaces(drawing, figures)` maps every given figure to its place on the stage: the
  drawing is fitted like an image backdrop (contain, centred); a figure stands at the centre-bottom of its box through
  that fit, its scale is its box height there relative to the base figure height, clamped to 0.1–3.0 (`originalPlace`
  does this for one figure); figures without a sprite file are skipped. The handover uses it for a drawing base's kept
  figures. It is the drawn place only: how big a figure stands in a stage set is `stories`' balancing rule (plan
  [figure-balancing](../plans/m5-lights-stage-7-figure-balancing.md)). Nothing new is stored. The actor-free drawings (`WithoutActors`) of M2.5's original setup are no longer
  made and are deleted when the library is first used.

```mermaid
flowchart LR
  lib["FiguresTab / ImagesTab (hosted by lib/app: LibraryHomeScreen)"] -- "TryOnStage(drawing), wired in lib/app" --> theater["theater: TryOnStageScreen"]
  stories -- "stage set screens" --> flats["FlatImages"] --> renderer["OpenCvBackdropRenderer"]
  stories -- "pending / finish, once at start" --> handover["BackdropHandover (DriftDrawingLibrary)"] --> legacy[("backdrops, backdrop_tags (legacy)")]
  lib --> gate["lib/core: parent gate"]
```

### Item pages, doors and "New" marks
Plan [item-pages-and-links](../plans/m5-themes-design-7-item-pages-and-links.md),
[ADR-0033](../architecture/adr/0033-item-pages-link-through-the-shell.md),
[ADR-0034](../architecture/adr/0034-a-figure-put-back-plates-follow.md).

- **The look** (plan [design-home-library](../plans/m5-themes-design-10-design-home-library.md)): the Figures and
  Pictures tabs, both pages, "Find parts" and their sheets and dialogs are built from `themes`' components
  (`PaperScreen`, `PaperCard`, `IconAction`, `KritzelButton`, `PaperDialog`, `showPaperSheet`, `showNote`); a figure
  shows in a `CutOutFrame`; the role and view choosers use `LookChoiceTile` (the Material `ChoiceTile` is gone since
  plan design-stories-editor: the stage set editor, the add-scene dialog and the way sheet use the look's tiles; the
  module's entry exports the neutral mat `DrawingMat` for the stage set screens instead). A figure's colours are
  swatches, one per distinct colour with its name once (`ColourSwatches`, usability U31). Chips, switches, check
  boxes, text fields and popup menus stay Material, themed.
- **Pages.** A picture and a figure each have one page, a route built on `themes`' `ItemPage` with three zones: what
  it is, what it belongs to, what you can do. `PicturePage` (`library_tabs/presentation/picture_page.dart`, opened
  only by `openPicture`): the picture with its cut-outs outlined (a tap on one offers "Open" and "Not a figure"), its
  name and facts; the rows "Figures", "Stage sets" and "Stories" (read through `ResourceUsage`); first action "Make
  a stage set" (else "Cut more"), the rarer ones (edit cut-outs, the AI's actions, rename, try on stage, make a
  story, delete behind the parent gate) under "more". While a one-tap run works on the picture
  (`picturesInOneTapProvider` in `library/presentation/item_links.dart`, empty until the shell fills it from
  `stories`' `oneTapPicturesProvider`), "Cut out more", "Cut out the figures the AI found" (also in the analysis
  result) and "Delete" are unavailable and a line on the page says why; the Pictures tab's pick bar holds its
  "Delete" back the same way while such a picture is picked. The figure's page (`figure_sheet.dart`, opened by
  `openFigureSheet`; its key stays `figureSheet`) has "From this picture" and "Used in" as links, "Not a figure" and
  "Delete". A flow started from a page returns to that page.
- **Doors.** A link to a thing is a `ResourceRef`; `ItemLinks` (`library/presentation/item_links.dart`,
  `drawingsItemLinksProvider`) holds the two doors `open` and `preview`, both null until the app shell fills them
  (`lib/app/item_links.dart`: `openItem`, `previewItem`). Every page's route is named `ItemLinks.routeName(ref)`, so
  the shell returns to a page that is already open below instead of opening it twice, when only other things'
  pages (and their dialogs) lie above it; with a flow's screen in between (the story maker, a library trip, an
  editor) it opens the page anew on top, so no flow closes unasked. The draft's review carries its story's route
  name, so a link to a draft returns to its review. A page whose thing is gone closes its own route
  (`closeOwnRoute` in `lib/core/widgets`), also from below another screen. `ai_scan`'s "Rename the
  figure" (review G9) opens the figure's page through the same door. `stories` re-exports this `ItemLinks` type for
  its own provider.
- **"Not a figure"** is one function, `putFigureBack(context, ref, figure)` (`library/presentation/put_figure_back.dart`):
  one question that names the stage sets and stories using the figure, no parent gate, nothing while the users are
  unknown, never for a plate; then `FigureDeleter.putBackIntoBackground`. Its callers: the figure's page, the
  picture's page, the AI's results, and in `stories` the stage set editor's figure panel and the story review's
  cast. The figure review's remove tool carries the same words. "Delete" keeps the parent gate.
- **"New" marks** (`library/presentation/new_marks.dart`; Decision 8 of the plan). A tile carries "New" while its
  thing was made since the app started (`createdAt` against `newSinceProvider`, read by the shell at start and
  restarted after the sample pack's install) and was not opened yet (`openedItemsProvider`, set by the pages'
  openers through `markOpened`). Nothing is stored. `NewMark` wraps the tiles of the Pictures and Figures tabs and,
  in `stories`, of the Stage sets and Stories tabs; the mark itself is `NewPill` in `lib/core/widgets`.
