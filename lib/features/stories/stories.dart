// SPDX-License-Identifier: AGPL-3.0-or-later

/// stories: writes, edits, keeps, shares and plays stories (the Story model, story formats, AI writing with repair, `.story` bundles).
///
/// Public entry point of the module: other modules import only this file.
/// Today it exports the Story model: a [Story] with metadata and sealed [StoryContent]
/// ([ScriptedStory], holding a raw script). The storage format is private to the module.
/// The library's Stories tab is a placeholder ([StoriesTab]); the story store arrives with M4.
/// Stage sets (ADR-0015) live in `stories.sqlite`: the library's Stage sets tab
/// ([StageSetsTab]), "try on stage" ([TryOnStageScreen] with a [ShowChoice]) and a stage set
/// made from an image ([StageSetFromImageScreen]).
/// See docs/modules/stories.md.
library;

export 'domain/story.dart' show ScriptedStory, Story, StoryContent, StoryId;
export 'domain/stage_set.dart' show StageSetId, StageSetLimits;
export 'presentation/preview_backdrops.dart'
    show ImageShow, PaperShow, ShowChoice, StageSetShow;
export 'presentation/stage_set_from_image_screen.dart'
    show StageSetFromImageScreen;
export 'presentation/stage_set_from_images.dart'
    show makeStageSetDrafts, makeStageSetFromImages;
export 'presentation/stage_sets_tab.dart'
    show StageSetsTab, TryStageSet, showStageSetsOf, stageSetsFocusProvider;
export 'presentation/stories_tab.dart' show StoriesTab;
export 'presentation/try_on_stage_screen.dart' show TryOnStageScreen;
