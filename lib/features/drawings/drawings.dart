// SPDX-License-Identifier: AGPL-3.0-or-later

/// drawings: turns a photo of a drawing into named, cut-out figures and keeps them (drawings,
/// figure sprites, masks, names, saved backdrops).
///
/// Public entry point of the module: other modules import only this file. The library is the
/// `DrawingLibrary` port, reached through `drawingLibraryProvider`; its ids are this module's own
/// (`stories` maps them to `FigureRef`/`DrawingRef` with the same string). See
/// docs/modules/drawings.md.
library;

export 'domain/actor_free.dart' show ActorFreeBackdrops;
export 'domain/backdrop_handover.dart'
    show
        BackdropHandover,
        LegacyBackdrop,
        LegacyBase,
        LegacyDrawing,
        LegacyFigure,
        LegacyPaper,
        StartingRole;
export 'domain/background_plates.dart'
    show AllCutOutsRemoved, BackgroundPlates, ChosenRemoved, PlateRecipe;
export 'domain/drawing.dart'
    show BackdropImage, Drawing, DrawingOrigin, Scanned, WithoutActors;
export 'domain/drawing_library.dart' show DrawingLibrary;
export 'domain/flat_images.dart' show FlatImageItem, FlatImages;
export 'domain/figure.dart'
    show
        Figure,
        FigureDraft,
        FigureLimits,
        PixelBox,
        SuggestedRole,
        normalizeName,
        normalizeSpeaks;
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
    show
        DrawingStageBackdrop,
        OriginalSetupBackdrop,
        SavedStageBackdrop,
        SetupFigure,
        StageBackdrop,
        autoArrange,
        StageFrame,
        originalSetup;
export 'domain/scenery_layout.dart'
    show
        GradientLayoutFill,
        LayoutFill,
        LayoutItem,
        LayoutLimits,
        SolidLayoutFill;
export 'domain/saved_backdrop.dart'
    show
        BackdropBase,
        BackdropFlats,
        BaseFigureChoice,
        DrawingBase,
        PaperBase,
        SavedBackdrop;
export 'domain/paper_corners.dart'
    show PaperCorners, PaperDetection, PaperPoint;
export 'domain/scan_ports.dart'
    show PaperScanner, PhotoSource, PickedPhoto, maxPhotosPerSession;
export 'domain/segmenter.dart' show Segmenter, maxCandidates;
export 'domain/tags.dart' show TagCount, TagLimits;
export 'presentation/drawings_providers.dart'
    show
        actorFreeBackdropsProvider,
        backdropHandoverProvider,
        backdropFlatsProvider,
        backgroundPlatesProvider,
        drawingLibraryProvider,
        flatImagesProvider,
        paperScannerProvider,
        photoSourceProvider,
        segmenterProvider;
export 'presentation/backdrops_tab.dart' show BackdropsTab;
export 'presentation/drawing_thumbnail.dart' show DrawingThumbnail;
export 'presentation/figure_sprite.dart' show FigureSprite;
export 'presentation/figures_tab.dart' show FiguresTab;
export 'presentation/images_tab.dart' show ImagesTab;
export 'presentation/library_widgets.dart' show TryOnStage;
export 'presentation/scan_screen.dart' show ScanScreen;
