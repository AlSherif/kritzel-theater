// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of `drawings` (ADR-0040, plan module-model-entries): the drawing and figure
/// model, the stage layout of a picture's figures, the flat image rule and the use case that finds
/// a picture's figures, without a widget, a provider or an adapter. For the domain code of other
/// modules (the stage sets and the one-tap story of `stories`).
///
/// Its whole compile closure (every import and export, whatever `show` names) is pure Dart;
/// `scripts/check_boundaries.py` checks it (`moduleModelEntry`). The module's public entry
/// `drawings.dart` keeps every name it exports; modules may import either.
library;

export 'library/library_model.dart'
    show
        BackgroundPlates,
        ChosenRemoved,
        DefaultRole,
        Drawing,
        DrawingId,
        Figure,
        FigureCatalog,
        FigureId,
        PictureProgress,
        Scanned,
        SetupFigure,
        StageFacing,
        StageFrame,
        isPartsActor,
        originalPlaces;
export 'rendering/rendering_model.dart' show containedInFlat;
export 'scanning/scanning_model.dart'
    show
        Analysed,
        AnalysisFailed,
        Analysing,
        Cutting,
        FiguresFound,
        FiguresSaved,
        FindFailed,
        FindFigures,
        FindFiguresRun,
        FindingParts,
        FindStopped,
        PartsFound;
