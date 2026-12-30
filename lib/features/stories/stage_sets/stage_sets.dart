// SPDX-License-Identifier: AGPL-3.0-or-later

/// `stage_sets`, a part of `stories` (ADR-0018): the stage sets the family builds and keeps to
/// play stories in: the model, the store (`StageSetLibrary` on `stories.sqlite`, whose database
/// this part holds), flat images, plates, who plays in a play-through, drafts from the AI scan, the stage
/// set AI, the editor and the Stage sets tab; what the theater reads of them (`StageSetCatalog`)
/// and the port its screens open shows on (`ShowStage`, ADR-0023). Uses the part `script`.
///
/// The entry the other parts of `stories` use (the module's own public entry is `stories.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/stories.md, "Structure (level 2)".
library;

export 'domain/stage_set.dart'
    show
        PaperScreenBase,
        PlacedFigure,
        PlacedFigureId,
        PlateScreenBase,
        ScreenBase,
        ScreenDirection,
        ScreenId,
        ScreenWay,
        StageRole,
        StageScreen,
        StageSet,
        StageSetId,
        StageSetLimits;
export 'domain/picture_stage_sets.dart' show stageSetsShowing;
export 'domain/stage_set_fields.dart'
    show StageSetListing, StageSetFind, stageSetFields;
export 'presentation/stage_sets_tab.dart'
    show stageSetListingsOf, stageSetFindLabels, stageSetsFindProvider;
export 'domain/sample_stage_sets.dart' show SampleStageSets;
export 'domain/stage_set_drafts.dart' show DraftCutOut, DraftHint, draftHintOf;
export 'domain/screen_lights.dart'
    show
        LightLookup,
        PlacedScreenCloud,
        PlacedScreenLight,
        PlateScreenCloud,
        PlateScreenLight,
        ScreenCloud,
        ScreenLight,
        screenClouds,
        screenLights;
export 'domain/screen_refs.dart' show screenOfRef, screenRefOf;
export 'domain/stage_set_flats.dart' show PictureArea, StageSetFlats;
export 'domain/stage_set_from_pictures_use_case.dart'
    show PlateChoice, PlateNotMade, SavedStageSet, StageSetFromPictures;
export 'domain/stage_set_library.dart' show FlatId, StageSetLibrary;
export 'domain/stage_set_show.dart' show ShowFigure;
export 'domain/start_size.dart' show placedStartScale;
export 'presentation/item_links.dart'
    show
        ItemLinks,
        ItemPreview,
        OpenItem,
        StoryOnStageSetInOneTap,
        stageSetOneTapProvider,
        storiesItemLinksProvider,
        storiesMadeTogetherProvider;
export 'presentation/show_stage.dart'
    show ShowStage, UnwiredShowStage, showStageProvider;
export 'presentation/stage_set_canvas.dart' show StageSetCanvas;
export 'presentation/stage_set_editor_screen.dart' show editStageSetDescription;
export 'presentation/stage_set_page.dart'
    show StageSetDoors, StageSetPage, StageSetPreview, openStageSet;
export 'presentation/stage_set_from_images.dart'
    show makeStageSetDrafts, makeStageSetFromImages;
export 'presentation/stage_sets_providers.dart'
    show
        lightLookupProvider,
        sampleStageSetsProvider,
        stageSetFlatsProvider,
        stageSetFromPicturesProvider,
        stageSetLibraryProvider,
        stageSetUsageProvider,
        storiesDatabaseProvider;
