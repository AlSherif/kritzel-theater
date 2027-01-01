// SPDX-License-Identifier: AGPL-3.0-or-later

/// drawings: turns a photo of a drawing into named, cut-out figures and keeps them (drawings,
/// figure sprites, masks, names, background plates), and paints flat images for the stage sets
/// of `stories` (ADR-0015).
///
/// Public entry point of the module: other modules import only this file. Other modules read the
/// library through the narrow `FigureCatalog` port (`figureCatalogProvider`, ADR-0018); its
/// writes stay inside the module, except the plates (`BackgroundPlates`) and flat images
/// (`FlatImages`) `stories` asks for. Its ids are this module's own (`stories` maps them to
/// `FigureRef`/`DrawingRef` with the same string). The family's tag rules come from `resources`.
///
/// Inside, the module has parts (`library`, `rendering`, `ai_scan`, `review`, `scanning`,
/// `library_tabs`, `image_check`), each a folder with its own layers and an entry `<part>/<part>.dart` that the
/// other parts use; `scripts/check_boundaries.py` enforces them. See docs/modules/drawings.md,
/// "Structure (level 2)".
library;

export 'library/domain/backdrop_handover.dart'
    show
        BackdropHandover,
        LegacyBackdrop,
        LegacyBase,
        LegacyDrawing,
        LegacyFigure,
        LegacyPaper;
export 'library/domain/background_plates.dart'
    show AllCutOutsRemoved, BackgroundPlates, ChosenRemoved, PlateRecipe;
export 'library/domain/description_vocabulary.dart' show SizeClass;
export 'library/domain/drawing.dart'
    show BackdropImage, Drawing, DrawingOrigin, Scanned, WithoutActors;
export 'library/domain/drawing_clouds.dart' show DrawingCloud;
export 'library/domain/drawing_lights.dart' show DrawingLight;
export 'library/domain/figure_catalog.dart'
    show FigureCatalog, FigureEntry, PictureProgress, isPartsActor;
export 'rendering/domain/contact_sheets.dart' show ContactSheets;
export 'rendering/domain/flat_images.dart'
    show FlatArea, FlatImageItem, FlatImages, containedInFlat;
export 'library/domain/figure.dart'
    show
        DefaultRole,
        Figure,
        FigureDraft,
        FigureLimits,
        PixelBox,
        defaultMakesSounds,
        normalizeName;
export 'library/domain/figure_orientation.dart'
    show DisplayPose, FigureOrientation, FigureView, StageFacing, displayPose;
export 'library/domain/ids.dart'
    show BackdropId, BackdropItemId, DrawingId, FigureId, newRandomId;
export 'review/domain/mask.dart' show Candidate, Mask;
export 'library/domain/metadata.dart'
    show
        ColourShare,
        ColourWord,
        DrawingMetadata,
        FigureMetadata,
        MeasuredDrawing,
        MeasuredLook;
export 'library/domain/stage_layout.dart'
    show SetupFigure, StageFrame, originalPlace, originalPlaces;
export 'library/domain/sample_drawings.dart' show SampleDrawings;
export 'library/domain/scenery_layout.dart'
    show
        GradientLayoutFill,
        LayoutFill,
        LayoutItem,
        LayoutLimits,
        SolidLayoutFill;
export 'scanning/domain/paper_corners.dart'
    show PaperCorners, PaperDetection, PaperPoint;
export 'scanning/domain/scan_ports.dart'
    show PaperScanner, PhotoSource, PickedPhoto, maxPhotosPerSession;
export 'scanning/domain/find_figures_use_case.dart'
    show
        Analysed,
        AnalysisFailed,
        Analysing,
        Cutting,
        FiguresFound,
        FiguresSaved,
        FindFailed,
        FindFigures,
        FindFiguresEnd,
        FindFiguresProgress,
        FindFiguresRun,
        FindingParts,
        FindStopped,
        PartsFound;
export 'scanning/domain/straighten_photo_use_case.dart'
    show PaperNotFound, PhotoUnreadable, StraightenOutcome, Straightened;
export 'review/domain/segmenter.dart' show Segmenter, maxCandidates;
export 'review/presentation/cut_out_model_licence.dart'
    show registerCutOutModelLicence;
export 'image_check/domain/check_pictures_use_case.dart'
    show
        CheckPictures,
        CheckPicturesCancelled,
        PictureCheckOutcome,
        PicturesClear,
        PicturesFlagged,
        PicturesNotChecked;
export 'image_check/domain/picture_check.dart'
    show
        ImageCheckRules,
        PictureChecker,
        PictureFinding,
        PictureScorer,
        PictureToCheck,
        ScoreChecker,
        noPictureChecker;
export 'image_check/domain/share_decision.dart'
    show ShareDecision, ShareWay, decideShare;
export 'image_check/presentation/image_check_model_licence.dart'
    show registerImageCheckModelLicence;
export 'image_check/presentation/image_check_providers.dart'
    show checkPicturesProvider, pictureCheckersProvider;
export 'image_check/presentation/share_pictures_flow.dart'
    show ShareAfterCheck, ShareCheckResult, sharePicturesAfterCheck;
export 'library/presentation/library_providers.dart'
    show
        backdropHandoverProvider,
        backgroundPlatesProvider,
        figureCatalogProvider,
        resourceUsageProvider,
        sampleDrawingsProvider;
export 'scanning/presentation/scanning_providers.dart'
    show findFiguresProvider, paperScannerProvider, photoSourceProvider;
export 'review/presentation/review_providers.dart' show segmenterProvider;
export 'rendering/presentation/rendering_providers.dart'
    show contactSheetsProvider, flatImagesProvider;
export 'review/presentation/drawing_figure_chooser.dart'
    show DrawingFigureChooser;
export 'library/presentation/drawing_thumbnail.dart' show DrawingThumbnail;
export 'ai_scan/presentation/ai_labels.dart' show fixedTagWordLabels;
export 'ai_scan/presentation/figure_fields.dart' show AiTagChips;
export 'library/presentation/figure_sprite.dart' show FigureSprite;
export 'library/presentation/item_links.dart'
    show
        ItemLinks,
        ItemPreview,
        OpenItem,
        StoryInOneTap,
        drawingsItemLinksProvider,
        drawingsMadeTogetherProvider,
        picturesInOneTapProvider,
        storyInOneTapProvider;
export 'library_tabs/presentation/figures_tab.dart' show FiguresTab, openFigure;
export 'library_tabs/presentation/images_tab.dart' show ImagesTab;
export 'library_tabs/presentation/picture_page.dart'
    show PictureDoors, PicturePage, openPicture;
export 'library_tabs/presentation/picture_flows.dart'
    show cutFiguresOf, findPartsOf;
export 'library/presentation/picture_preview.dart' show PicturePreview;
export 'library/presentation/new_marks.dart'
    show NewMark, markOpened, newSinceProvider, openedItemsProvider;
export 'library/presentation/put_figure_back.dart' show putFigureBack;
export 'library/presentation/library_widgets.dart'
    show
        MakeStageSet,
        MakeStageSetDrafts,
        MakeStory,
        TryOnStage,
        askLibraryName,
        libraryActionTile,
        drawingChipLabels,
        libraryDrawingHeader,
        libraryEmpty,
        libraryGridOf,
        libraryLabelHeader,
        librarySection,
        scannedDrawings;
export 'library/domain/figure_fields.dart'
    show FigureListing, FigureFind, figureFields;
export 'library/presentation/library_find.dart'
    show
        FindLabels,
        FindNotifier,
        FindProvider,
        LibraryFindBar,
        askTagsToAdd,
        figuresFindProvider,
        findProvider,
        findValuesOf,
        nothingFoundOf,
        pickButton,
        showTagsNoRoom,
        picturesFindProvider;
export 'library_tabs/presentation/figure_find_labels.dart'
    show figureFindLabels, pictureLabelsOf, tagSpelling;
export 'library/presentation/drawing_mat.dart' show DrawingMat;
export 'library/presentation/role_tiles.dart' show LookChoiceTile, roleLabel;
export 'library/presentation/tag_editor.dart' show TagEditor, TagEditorState;
export 'scanning/presentation/scan_screen.dart' show ScanScreen;
export 'scanning/presentation/find_figures_step.dart' show findFiguresIn;
export 'scanning/presentation/paper_crop_screen.dart' show askPaperCorners;
