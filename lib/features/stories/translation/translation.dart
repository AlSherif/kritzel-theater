// SPDX-License-Identifier: AGPL-3.0-or-later

/// `translation`, a part of `stories` (ADR-0018): "Translate this story" (plan
/// versions-and-translation) without its screen, which is the part `maker`'s. The
/// [StoryTranslator] port (a story's texts and title into the other language) with its adapter
/// on `ai_access`'s gateway (`data/`: the translator's own LLM format), and the use case
/// [TranslateStory], which keeps the translation as a new story based on the original. Uses the
/// parts `script` and `library`, not the writer (`writing`).
///
/// The entry the other parts of `stories` use (the module's own public entry is `stories.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/stories.md, "Translate this
/// story (part `translation`)".
library;

export 'domain/story_translator.dart'
    show
        StoryTranslator,
        TranslatedTexts,
        TranslationAiFailed,
        TranslationAiProblem,
        TranslationInvalid,
        TranslationProblem,
        TranslationTooLong,
        TranslationUnsuitableAnswer,
        TranslationUnsuitableRequest;
export 'domain/translate_story_use_case.dart'
    show TranslateStory, TranslationNotStored, withoutRecordings;
export 'presentation/translation_providers.dart'
    show storyTranslatorProvider, translateStoryProvider;
