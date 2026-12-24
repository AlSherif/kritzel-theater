// SPDX-License-Identifier: AGPL-3.0-or-later

/// `writing`, a part of `stories` (ADR-0018): the writer and the translator, no screens. The
/// [ScriptAuthor] port (write a story, change it in a round) with its adapter on `ai_access`'s
/// gateway (`data/`: the LLM format, its schema, instructions, parser and mapping to the script);
/// the [StoryRequest] the writer is asked, built from a story's brief over the chosen stage sets
/// and the library's figure facts (text only); the modifier list (tones, genres, story seeds);
/// the family's own lines; the change round's merge that keeps untouched scenes; the one write
/// path [WriteStory] with the maker session's pure rules ([MakerInputs], [briefOf], ...); the
/// [StoryTranslator] port and [TranslateStory] (plan versions-and-translation); the writer's
/// providers. Uses the parts `script`, `stage_sets`, `library` and `ai_wishes`. Its screens
/// ("Make a story", the review, "Translate this story", the doors, the library trip) are the
/// part `maker`'s (review "Lighting & looks" F1).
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
        AuthorUnsuitableAnswer,
        AuthorUnsuitableRequest,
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
    show
        MakerInputs,
        backgroundFigureName,
        briefOf,
        canWrite,
        changeRequestsOf,
        finishedOf,
        keepInBackgroundRequest,
        linesOf,
        maxMakerLineLength,
        maxMakerOwnLines,
        maxMakerPromptLength,
        newVersionOf,
        speakerName,
        storyWith,
        surpriseSeed,
        takenOutOfBackground,
        withinMakerLimits;
export 'domain/story_request_source.dart' show StoryRequestSource;
export 'domain/story_translator.dart'
    show
        StoryTranslator,
        TranslatedTexts,
        TranslationAiFailed,
        TranslationInvalid,
        TranslationProblem,
        TranslationTooLong,
        TranslationUnsuitableAnswer,
        TranslationUnsuitableRequest;
export 'domain/sent_texts.dart' show FlaggedText, SentText, SentTextKind;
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
export 'presentation/writing_providers.dart'
    show
        scriptAuthorProvider,
        storyMaterialProvider,
        storyTranslatorProvider,
        translateStoryProvider,
        writeStoryProvider;
