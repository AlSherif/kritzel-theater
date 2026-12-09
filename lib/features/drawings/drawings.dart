// SPDX-License-Identifier: AGPL-3.0-or-later

/// drawings: turns a photo of a drawing into named, cut-out figures and keeps them (drawings,
/// figure sprites, masks, names, scenery layouts).
///
/// Public entry point of the module: other modules import only this file. The library is the
/// `DrawingLibrary` port, reached through `drawingLibraryProvider`; its ids are this module's own
/// (`stories` maps them to `FigureRef`/`DrawingRef` with the same string). See
/// docs/modules/drawings.md.
library;

export 'domain/actor_free.dart' show ActorFreeBackdrops;
export 'domain/drawing.dart'
    show Drawing, DrawingOrigin, Scanned, WithoutActors;
export 'domain/drawing_library.dart' show DrawingLibrary;
export 'domain/figure.dart'
    show
        Figure,
        FigureDraft,
        FigureFacing,
        FigureKind,
        FigureLimits,
        PixelBox,
        normalizeCanSpeak,
        normalizeName;
export 'domain/ids.dart' show DrawingId, FigureId, LayoutId, newRandomId;
export 'domain/mask.dart' show Candidate, Mask;
export 'domain/scenery_layout.dart'
    show
        GradientLayoutFill,
        LayoutFill,
        LayoutItem,
        LayoutLimits,
        SceneryLayout,
        SolidLayoutFill;
export 'domain/paper_corners.dart'
    show PaperCorners, PaperDetection, PaperPoint;
export 'domain/scan_ports.dart'
    show PaperScanner, PhotoSource, PickedPhoto, maxPhotosPerSession;
export 'domain/segmenter.dart' show Segmenter, maxCandidates;
export 'presentation/drawings_providers.dart'
    show
        actorFreeBackdropsProvider,
        drawingLibraryProvider,
        paperScannerProvider,
        photoSourceProvider,
        segmenterProvider;
export 'presentation/my_drawings_screen.dart' show MyDrawingsScreen;
export 'presentation/scan_screen.dart' show ScanScreen;
