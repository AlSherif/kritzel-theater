// SPDX-License-Identifier: AGPL-3.0-or-later

/// `writing`, a part of `stories` (ADR-0018): the writer. The [ScriptAuthor] port (write a
/// story, change it in a round) with its adapter on `ai_access`'s gateway (`data/`: the LLM
/// format, its schema, instructions, parser and mapping to format v3); the [StoryRequest] the
/// writer is asked, built from a story's brief over the chosen stage sets and the library's
/// figure facts (text only); the modifier list (tones, genres, story seeds); the family's own
/// lines; the change round's merge that keeps untouched scenes; the [StoryTranslator] port and
/// "Translate this story" ([TranslateStory], plan versions-and-translation); "Make a story" and the review
/// (plan prompt-screen: the maker's session, its screens and the doors the library's tabs are
/// given). Uses the parts `script`, `stage_sets` and `library`.
///
/// The entry the other parts of `stories` use (the module's own public entry is `stories.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/stories.md, "Writing (part)".
library;

export 'domain/own_lines.dart'
    show OwnLine, lostOwnLines, narratorNames, ownLinesOf, parseOwnLines;
export 'domain/script_author.dart'
    show
        AuthorAiFailed,
        AuthorAiProblem,
        AuthorInvalid,
        AuthorOwnLinesLost,
        AuthorProblem,
        AuthoredStory,
        ChangeRequest,
        OutlineEntry,
        SceneEntry,
        ScriptAuthor,
        mergeChangedScenes,
        rolesOf;
export 'domain/library_candidates.dart'
    show
        FigureCandidate,
        LibraryChoice,
        StageSetCandidate,
        libraryCandidates,
        maxCandidateFigures,
        maxCandidateStageSets,
        maxCandidatesPerDrawing;
export 'domain/story_making.dart' show StoryMaking;
export 'domain/story_modifiers.dart'
    show
        ModifierKind,
        StoryModifier,
        modifierOf,
        modifiersOf,
        moodOfTone,
        storyGenres,
        storySeeds,
        storyTones,
        toneMoods;
export 'domain/story_request.dart'
    show
        BackgroundFigure,
        FigureFacts,
        StoryFigure,
        StoryPlace,
        StoryRequest,
        StoryRequestBuild,
        StoryRequestReady,
        StoryRequestTooMuch,
        buildStoryRequest,
        figuresTakenFromBackground,
        scriptUses,
        usedOptional,
        maxStoryInputCharacters,
        paperPlace,
        suggestedLook;
export 'domain/story_session.dart'
    show MakerInputs, briefOf, canWrite, newVersionOf;
export 'domain/one_tap_session.dart'
    show OneTapRow, OneTapSession, OneTapState, OneTapStep;
export 'domain/one_tap_story_use_case.dart'
    show
        OneTapDone,
        OneTapEnd,
        OneTapFailed,
        OneTapRun,
        OneTapStopped,
        OneTapStory,
        OneTapWriteFailed,
        OneTapWriteFailure;
export 'domain/story_request_source.dart' show StoryRequestSource;
export 'domain/story_translator.dart'
    show
        StoryTranslator,
        TranslatedTexts,
        TranslationAiFailed,
        TranslationInvalid,
        TranslationProblem,
        TranslationTooLong;
export 'domain/write_story_use_case.dart'
    show
        ChangeEnd,
        ChangeFailed,
        Changed,
        ChangedLate,
        StoryToWrite,
        WriteEnd,
        WriteFailed,
        WriteFailure,
        WriteStory,
        Written,
        WrittenLate;
export 'domain/translate_story_use_case.dart'
    show TranslateStory, TranslationNotStored, withoutRecordings;
export 'presentation/create_story_screen.dart'
    show CreateStoryScreen, CreateStoryWay, createStoryWays, openCreateStory;
export 'presentation/library_doors.dart'
    show LibraryStoryDoors, LibraryTripBar, LibraryTripCollector;
export 'presentation/library_trip.dart'
    show LibraryTrip, VisitLibrary, visitLibraryOverrides, visitLibraryProvider;
export 'presentation/one_tap_screen.dart' show OneTapScreen;
export 'presentation/story_doors.dart'
    show makeNewStoryFrom, openStoryDraft, openStoryMaker;
export 'presentation/story_maker_screen.dart' show StoryMakerScreen;
export 'presentation/story_review_screen.dart' show StoryReviewScreen;
export 'presentation/translate_story_screen.dart'
    show
        TranslateStoryScreen,
        openTranslateStory,
        translateLabel,
        translateStoryFrom;
export 'presentation/writing_providers.dart'
    show
        createStoryChoicesProvider,
        oneTapStoryProvider,
        scriptAuthorProvider,
        storyMaterialProvider,
        storyTranslatorProvider,
        translateStoryProvider,
        writeStoryProvider;
