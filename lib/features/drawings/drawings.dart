// SPDX-License-Identifier: AGPL-3.0-or-later

/// drawings: turns a photo of a drawing into named, cut-out figures and keeps them (drawings,
/// figure sprites, masks, names, background plates), and paints flat images for the stage sets
/// of `stories` (ADR-0015).
///
/// Public entry point of the module: other modules import only this file. The library is the
/// `DrawingLibrary` port, reached through `drawingLibraryProvider`; its ids are this module's own
/// (`stories` maps them to `FigureRef`/`DrawingRef` with the same string). See
/// docs/modules/drawings.md.
library;

export 'domain/backdrop_handover.dart'
    show
        BackdropHandover,
        LegacyBackdrop,
        LegacyBase,
        LegacyDrawing,
        LegacyFigure,
        LegacyPaper;
export 'domain/background_plates.dart'
    show AllCutOutsRemoved, BackgroundPlates, ChosenRemoved, PlateRecipe;
export 'domain/description_vocabulary.dart' show SizeClass, TagCategory, TagSet;
export 'domain/drawing.dart'
    show BackdropImage, Drawing, DrawingOrigin, Scanned, WithoutActors;
export 'domain/drawing_library.dart' show DrawingLibrary;
export 'domain/flat_images.dart' show FlatImageItem, FlatImages;
export 'domain/figure.dart'
    show
        DefaultRole,
        Figure,
        FigureDraft,
        FigureLimits,
        PixelBox,
        defaultMakesSounds,
        normalizeName;
export 'domain/figure_orientation.dart'
    show DisplayPose, FigureOrientation, FigureView, StageFacing, displayPose;
export 'domain/ids.dart'
    show BackdropId, BackdropItemId, DrawingId, FigureId, newRandomId;
export 'domain/mask.dart' show Candidate, Mask;
export 'domain/metadata.dart'
    show
        ColourShare,
        ColourWord,
        DrawingMetadata,
        FigureMetadata,
        MeasuredDrawing,
        MeasuredLook;
export 'domain/stage_layout.dart'
    show SetupFigure, StageFrame, originalPlace, originalPlaces;
export 'domain/scenery_layout.dart'
    show
        GradientLayoutFill,
        LayoutFill,
        LayoutItem,
        LayoutLimits,
        SolidLayoutFill;
export 'domain/paper_corners.dart'
    show PaperCorners, PaperDetection, PaperPoint;
export 'domain/scan_ports.dart'
    show PaperScanner, PhotoSource, PickedPhoto, maxPhotosPerSession;
export 'domain/segmenter.dart' show Segmenter, maxCandidates;
export 'domain/tags.dart'
    show LibrarySection, TagCount, TagLimits, groupByDrawing, groupByTag;
export 'presentation/drawings_providers.dart'
    show
        backdropHandoverProvider,
        backgroundPlatesProvider,
        drawingLibraryProvider;
export 'presentation/scanning_providers.dart'
    show paperScannerProvider, photoSourceProvider;
export 'presentation/review_providers.dart' show segmenterProvider;
export 'presentation/rendering_providers.dart' show flatImagesProvider;
export 'presentation/drawing_figure_chooser.dart' show DrawingFigureChooser;
export 'presentation/drawing_thumbnail.dart' show DrawingThumbnail;
export 'presentation/figure_fields.dart' show AiTagChips;
export 'presentation/figure_sprite.dart' show FigureSprite;
export 'presentation/figures_tab.dart' show FiguresTab;
export 'presentation/images_tab.dart' show ImagesTab;
export 'presentation/library_widgets.dart'
    show
        LibraryFocusNotifier,
        LibraryView,
        LibraryViewChooser,
        LibraryViewNotifier,
        MakeStageSet,
        MakeStageSetDrafts,
        ShowFromDrawing,
        TryOnStage,
        askLibraryName,
        libraryActionTile,
        drawingChipLabels,
        libraryDrawingHeader,
        libraryEmpty,
        libraryFocusNothing,
        libraryGridOf,
        libraryLabelHeader,
        librarySection,
        scannedDrawings,
        figuresFocusProvider,
        showFiguresOf;
export 'presentation/role_tiles.dart' show ChoiceTile;
export 'presentation/tag_editor.dart' show TagEditor;
export 'presentation/scan_screen.dart' show ScanScreen;
