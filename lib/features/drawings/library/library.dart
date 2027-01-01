// SPDX-License-Identifier: AGPL-3.0-or-later

/// `library`, a part of `drawings`: the drawings and figures the family keeps: the store (`DrawingLibrary` on `drawings.sqlite` and its files), the shared types (ids, figure, drawing, tags, metadata, descriptions, the scan and parts records), background plates, the legacy backdrop handover and the small widgets every part shows.
///
/// The entry the other parts of `drawings` use (the module's own public entry is `drawings.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/drawings.md, "Structure (level 2)".
library;

export 'domain/background_plates.dart' show BackgroundPlates, platesFirst;
export 'domain/colours.dart' show Lab;
export 'domain/description_vocabulary.dart' show NormPoint, NormRect, SizeClass;
export 'domain/drawing.dart' show Drawing;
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
export 'domain/figure_deleter.dart' show FigureDeleter;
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
export 'domain/stage_layout.dart' show StageFrame;
export 'domain/stored_analysis.dart'
    show
        AppliedAnalysis,
        AppliedFigure,
        latestApplied,
        StoredAnalysis,
        StoredAssessment,
        StoredParts;
export 'presentation/drawing_mat.dart' show DrawingMat, drawingMatColourOf;
export 'presentation/drawing_thumbnail.dart' show DrawingThumbnail;
export 'presentation/figure_sprite.dart' show FigureSprite;
export 'presentation/item_links.dart'
    show
        ItemLinks,
        ItemPreview,
        OpenItem,
        StoryInOneTap,
        drawingsItemLinksProvider,
        drawingsMadeTogetherProvider,
        picturesInOneTapProvider,
        storyInOneTapProvider;
export 'presentation/library_providers.dart'
    show
        backgroundPlatesProvider,
        drawingLibraryProvider,
        figureDeleterProvider,
        resourceUsageProvider;
export 'presentation/library_find.dart'
    show
        FindLabels,
        FindNotifier,
        FindProvider,
        LibraryFindBar,
        askTagsToAdd,
        figuresFindProvider,
        findProvider,
        picturesFindProvider,
        findValuesOf,
        nothingFoundOf,
        pickButton,
        showTagsNoRoom;
export 'presentation/usage_names.dart' show useName;
export 'presentation/picture_preview.dart' show PicturePreview;
export 'presentation/new_marks.dart'
    show NewMark, markOpened, newSinceProvider, openedItemsProvider;
export 'presentation/put_figure_back.dart' show putFigureBack;
export 'presentation/library_widgets.dart'
    show
        askLibraryName,
        libraryActionTile,
        drawingDateLabels,
        libraryDrawingHeader,
        libraryEmpty,
        libraryGridOf,
        libraryLabelHeader,
        LibraryLoader,
        librarySection,
        MakeStageSet,
        MakeStageSetDrafts,
        scannedDrawings,
        MakeStory,
        TryOnStage,
        typedNameLimit;
export 'presentation/leave_unreviewed.dart' show askToLeaveUnreviewed;
export 'presentation/orientation_choice.dart' show OrientationChoice;
export 'presentation/role_tiles.dart'
    show DefaultRoleTiles, roleIcon, roleLabel;
export 'presentation/tag_editor.dart' show TagEditor, TagEditorState;
