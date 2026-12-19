// SPDX-License-Identifier: AGPL-3.0-or-later

/// stories: writes, edits, keeps, shares and plays stories (the Story model, story formats, AI writing with repair, `.story` bundles).
///
/// Public entry point of the module: other modules import only this file. Today it exports the
/// Story model: a [Story] with metadata and sealed [StoryContent] ([ScriptedStory], holding a raw
/// script). The storage format and the story store are private to the module; the library's
/// Stories tab ([StoriesTab]) lists, plays and deletes the stored stories, and
/// [storiesResourceUsageProvider] answers "where is this used" for the composition root to wire
/// ([storiesUsageOverrides], ADR-0020). Stage sets (ADR-0015) live in
/// `stories.sqlite`: the library's Stage sets tab ([StageSetsTab]), "try on stage"
/// ([TryOnStageScreen] with a [ShowChoice]) and a stage set made from an image
/// ([StageSetFromImageScreen]).
///
/// Inside, the module has parts (ADR-0018): `stage_sets` (stage sets, their database, editor,
/// tab and AI) and `library` (the Story model, its storage format, the story store and the
/// Stories tab), later
/// `writing` and `sharing`; each a folder with its own layers and an entry `<part>/<part>.dart`
/// that the other parts use; `scripts/check_boundaries.py` enforces them. See
/// docs/modules/stories.md, "Structure (level 2)".
library;

export 'script/script.dart';
export 'library/domain/story.dart'
    show ScriptedStory, Story, StoryContent, StoryId;
export 'stage_sets/domain/stage_set.dart' show StageSetId, StageSetLimits;
export 'stage_sets/presentation/preview_backdrops.dart'
    show ImageShow, PaperShow, ShowChoice, StageSetShow;
export 'stage_sets/presentation/stage_set_from_image_screen.dart'
    show StageSetFromImageScreen;
export 'stage_sets/presentation/stage_set_from_images.dart'
    show makeStageSetDrafts, makeStageSetFromImages;
export 'stage_sets/presentation/stage_sets_tab.dart'
    show StageSetsTab, TryStageSet, showStageSetsOf, stageSetsFocusProvider;
export 'library/presentation/stories_tab.dart' show StoriesTab;
export 'library/presentation/story_providers.dart'
    show storiesResourceUsageProvider, storiesUsageOverrides;
export 'stage_sets/presentation/try_on_stage_screen.dart' show TryOnStageScreen;
