// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `library` of `drawings`: the same domain types and rules as
/// `library.dart`, without its widgets and providers, for the domain code of the other parts.
/// A domain file's whole import closure stays free of Flutter, plugins and databases (ADR-0023);
/// `scripts/check_boundaries.py` checks that this file exports only `domain/` files.
library;

export 'domain/background_plates.dart'
    show BackgroundPlates, ChosenRemoved, platesFirst;
export 'domain/colours.dart' show Lab;
export 'domain/description_vocabulary.dart' show NormPoint, NormRect, SizeClass;
export 'domain/drawing.dart' show Drawing, Scanned;
export 'domain/drawing_analysis.dart'
    show
        AnalysisLimits,
        AnswerExtras,
        DrawingAnalysis,
        DrawingFindings,
        FigureAssessment,
        FigureFinding,
        FigureParts,
        PartFinding,
        PartLink,
        withoutPart;
export 'domain/drawing_library.dart' show DrawingLibrary;
export 'domain/figure.dart'
    show
        defaultMakesSounds,
        DefaultRole,
        Figure,
        FigureDraft,
        FigureField,
        FigureLimits,
        normalizeName,
        PixelBox;
export 'domain/figure_catalog.dart'
    show FigureCatalog, PictureProgress, isPartsActor;
export 'domain/figure_fields.dart' show FigureListing, FigureFind, figureFields;
export 'domain/figure_orientation.dart'
    show displayPose, DisplayPose, FigureOrientation, StageFacing;
export 'domain/finding_match.dart'
    show boxCentre, findJoins, findMerges, matchFindings, normalizedBox;
export 'domain/ids.dart' show DrawingId, FigureId;
export 'domain/metadata.dart'
    show
        ColourShare,
        ColourWord,
        DescriptionSource,
        DrawingDescription,
        DrawingDescriptionField,
        FigureDescription,
        FigureDescriptionField,
        FigureMetadata,
        maxMainColours,
        MeasuredLook;
export 'domain/drawing_clouds.dart' show DrawingCloud, plateClouds;
export 'domain/drawing_lights.dart' show DrawingLight, plateLights;
export 'domain/scenery_layout.dart'
    show GradientLayoutFill, LayoutFill, SolidLayoutFill;
export 'domain/stage_layout.dart' show SetupFigure, StageFrame, originalPlaces;
export 'domain/stored_analysis.dart'
    show
        AppliedAnalysis,
        AppliedFigure,
        latestApplied,
        StoredAnalysis,
        StoredAssessment,
        StoredParts;
