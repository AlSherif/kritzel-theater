// SPDX-License-Identifier: AGPL-3.0-or-later

/// `writing`, a part of `stories` (ADR-0018): the writer. The [ScriptAuthor] port (write a
/// story, change it in a round) with its adapter on `ai_access`'s gateway (`data/`: the LLM
/// format, its schema, instructions, parser and mapping to format v3); the [StoryRequest] the
/// writer is asked, built from a story's brief over the chosen stage sets and the library's
/// figure facts (text only); the modifier list (tones, genres, story seeds); the family's own
/// lines; the change round's merge that keeps untouched scenes. The prompt and review screens
/// come with plan prompt-screen. Uses the parts `script`, `stage_sets` and `library`.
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
        maxStoryInputCharacters,
        paperPlace,
        suggestedLook;
export 'presentation/writing_providers.dart'
    show scriptAuthorProvider, storyMaterialProvider;
