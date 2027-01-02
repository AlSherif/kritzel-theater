// SPDX-License-Identifier: AGPL-3.0-or-later

/// stories: writes, edits, keeps and shares stories and keeps their formats (the script model,
/// the Story model, story formats, AI writing with repair, `.story` bundles) and stage sets.
///
/// Public entry point of the module: other modules import this file, or the pure model entry
/// `stories_model.dart` when they need only the model (ADR-0040). It exports the script
/// model whole (the part `script`: [StoryScript], [validateScript] → [ValidScript], the limits;
/// ADR-0003, ADR-0023) and the Story model: a [Story] with metadata and sealed [StoryContent]
/// ([ScriptedStory], holding a raw script). The storage format and the story store are private
/// to the module; the library's Stories tab ([StoriesTab]) lists and deletes the stored stories
/// and plays them through the [StoryStage] port, which the theater implements and the
/// composition root wires ([storyStageOverrides]), and opens the story editor through the
/// [StoryEditing] port the `editor` module implements ([storyEditingOverrides]); the editor
/// loads and saves through [StoryLibrary] ([storyLibraryProvider]), edits with the script's
/// pure edit operations, shows a scene's start made playable ([playableStoriesProvider]) and
/// swaps a scene's background with [showScreenChooser]; [storiesResourceUsageProvider] answers "where
/// is this used" for the composition root to wire ([storiesUsageOverrides], ADR-0020). Stage
/// sets (ADR-0015) live in `stories.sqlite`: the library's Stage sets tab ([StageSetsTab]) and a
/// stage set made from an image ([StageSetFromImageScreen]). What the theater reads: a stored
/// story made ready to play ([playableStoriesProvider]), the stage sets through the narrow
/// [StageSetCatalog] ([stageSetCatalogProvider]; the only stage set port for other modules: the
/// stage set write port stays inside, review "Lighting & looks" F4), who plays in a stage set's show
/// ([stageSetCasting], [ShowFigure]) and the stage set canvas for its chooser. The writer's
/// doors ([openStoryMaker], [openStoryDraft], [makeNewStoryFrom], plan prompt-screen; "Create a
/// story", [openCreateStory], plan one-tap-story; "Translate this story", [translateStoryFrom],
/// plan versions-and-translation) are
/// passed by the composition root to the library's tabs, which don't use the writer; the
/// maker's trip into the library ([VisitLibrary], plan story-types-b-c) is a door the
/// composition root wires with the library screen ([visitLibraryOverrides]).
///
/// "What the AI asked for" ([AiWishesScreen], plan ai-wishes-and-test-stories) is the part
/// `ai_wishes`' screen, which the composition root links from the settings hub.
///
/// Inside, the module has parts (ADR-0018): `script` (the script model and its validation),
/// `ai_wishes` (what the writer's AI asked for that the app lacks, counted on the device),
/// `stage_sets` (stage sets, their database, editor, tab and AI) and `library` (the Story model,
/// its storage format, the story store and the Stories tab), `writing` (the writer, the one
/// write path `WriteStory`; no screens), `translation` (the translator; no screens), `maker`
/// ("Make a story" and the review, the doors, the library trip, "Translate this story"'s
/// screen; review "Lighting & looks" F1), `one_tap` (the "Create a story" chooser, the one-tap
/// ways and the library tabs' story doors), later `sharing`; each a folder with its
/// own layers and an entry `<part>/<part>.dart` that the other parts use;
/// `scripts/check_boundaries.py` enforces them. See docs/modules/stories.md, "Structure (level
/// 2)".
library;

export 'script/script.dart';
export 'ai_wishes/ai_wishes.dart' show AiWishesScreen;
export 'library/domain/own_line.dart'
    show
        AnyoneSpeaks,
        FigureSpeaks,
        LineSpeaker,
        NarratorSpeaks,
        OneOfSpeaks,
        OtherSpeaker,
        OwnLine,
        ownLinesOf,
        parseOwnLines;
export 'library/domain/playable_story.dart' show PlayableStories, PlayableStory;
export 'library/domain/sample_stories.dart' show SampleStories;
export 'library/domain/story.dart'
    show
        ScriptedStory,
        Story,
        StoryBrief,
        StoryBriefLimits,
        StoryContent,
        StoryId;
export 'library/domain/story_audience.dart' show StoryAudience;
export 'library/domain/story_library.dart'
    show StoryLibrary, StoryNotSaved, StoryUnreadable;
export 'library/domain/story_fields.dart' show StoryFind;
export 'library/presentation/stories_tab.dart'
    show StoriesTab, storiesFindProvider;
export 'library/presentation/story_page.dart'
    show
        OpenStory,
        StoryDoors,
        StoryMadeFrom,
        StoryPage,
        StoryPreview,
        openStory;
export 'library/presentation/story_editing.dart'
    show
        StoryEditing,
        UnwiredStoryEditing,
        storyEditingOverrides,
        storyEditingProvider;
export 'library/presentation/story_providers.dart'
    show
        playableStoriesProvider,
        sampleStoriesProvider,
        storiesResourceUsageProvider,
        storiesUsageOverrides,
        storyLibraryProvider;
export 'library/presentation/story_stage.dart'
    show StoryStage, UnwiredStoryStage, storyStageOverrides, storyStageProvider;
export 'stage_sets/domain/stage_set.dart'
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
export 'stage_sets/domain/screen_lights.dart'
    show
        PlacedScreenCloud,
        PlacedScreenLight,
        PlateScreenCloud,
        PlateScreenLight,
        ScreenCloud,
        ScreenLight;
export 'stage_sets/domain/stage_set_catalog.dart'
    show StageSetCatalog, StageSetShowImages;
export 'stage_sets/domain/stage_set_flats.dart' show PictureArea;
export 'stage_sets/domain/stage_set_show.dart'
    show ShowFigure, StageSetCasting, stageSetCasting;
export 'stage_sets/presentation/item_links.dart'
    show
        ItemLinks,
        ItemPreview,
        OpenItem,
        StoryOnStageSetInOneTap,
        stageSetOneTapProvider,
        storiesItemLinksProvider,
        storiesMadeTogetherProvider;
export 'stage_sets/presentation/show_stage.dart' show ShowStage;
export 'stage_sets/presentation/stage_set_editor_screen.dart'
    show editStageSetDescription;
export 'stage_sets/presentation/stage_set_page.dart'
    show
        MakeStoryOnStageSet,
        StageSetDoors,
        StageSetPage,
        StageSetPreview,
        TryStageSet,
        openStageSet;
export 'stage_sets/presentation/screen_chooser.dart' show showScreenChooser;
export 'stage_sets/presentation/stage_set_canvas.dart'
    show ScreenCountBadge, StageSetCanvas;
export 'stage_sets/presentation/stage_set_from_image_screen.dart'
    show StageSetFromImageScreen;
export 'stage_sets/presentation/stage_set_from_images.dart'
    show makeStageSetDrafts, makeStageSetFromImages;
export 'stage_sets/presentation/stage_sets_providers.dart'
    show stageSetCatalogProvider;
export 'stage_sets/domain/stage_set_fields.dart' show StageSetFind;
export 'stage_sets/presentation/stage_sets_tab.dart'
    show StageSetsTab, stageSetsFindProvider;
export 'one_tap/presentation/create_story_screen.dart' show openCreateStory;
export 'one_tap/presentation/library_doors.dart' show LibraryStoryDoors;
export 'one_tap/domain/made_together_use_case.dart' show MadeTogether;
export 'one_tap/presentation/made_together_screen.dart'
    show MadeTogetherScreen, madeTogetherRouteName, openMadeTogether;
export 'one_tap/presentation/one_tap_providers.dart'
    show
        OpenThingsOfPicture,
        PickForOneTap,
        madeTogetherProvider,
        oneTapPicturesProvider,
        oneTapRunningProvider,
        pickForOneTapOverrides,
        pickForOneTapProvider,
        thingsOfPictureProvider;
export 'maker/presentation/library_trip.dart'
    show
        LibraryTrip,
        LibraryTripBar,
        LibraryTripCollector,
        VisitLibrary,
        visitLibraryOverrides,
        visitLibraryProvider;
export 'writing/presentation/look_vocabulary_provider.dart'
    show
        UnwiredLookVocabulary,
        lookVocabularyOverrides,
        lookVocabularyOverridesFrom,
        lookVocabularyProvider;
export 'maker/presentation/story_doors.dart'
    show makeNewStoryFrom, openStoryDraft, openStoryMaker;
export 'maker/presentation/story_maker_screen.dart' show StoryMakerScreen;
export 'maker/presentation/translate_story_screen.dart' show translateStoryFrom;
export 'writing/presentation/writing_providers.dart' show scriptAuthorProvider;
