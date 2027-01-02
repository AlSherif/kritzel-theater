// SPDX-License-Identifier: AGPL-3.0-or-later

/// `library`, a part of `stories` (ADR-0018): the family's stories: the Story model, the
/// versioned storage format (`data/`, private) and the Stories tab; the story store comes with
/// the batch "Story foundations". It may use `stage_sets`.
///
/// The entry the other parts of `stories` use (the module's own public entry is `stories.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/stories.md, "Structure (level 2)".
library;

export 'domain/own_line.dart'
    show
        AnyoneSpeaks,
        FigureSpeaks,
        LineSpeaker,
        NarratorSpeaks,
        OneOfSpeaks,
        OtherSpeaker,
        OwnLine,
        goneSpeakers,
        namedNow,
        narratorWords,
        ownLinesOf,
        parseOwnLines;
export 'domain/sent_texts.dart' show FlaggedText, SentText, SentTextKind;
export 'domain/story.dart'
    show
        ScriptedStory,
        Story,
        StoryBrief,
        StoryBriefLimits,
        StoryContent,
        StoryId,
        newStoryId,
        translationTargetOf;
export 'domain/story_audience.dart' show StoryAudience;
export 'domain/story_marks.dart' show StoryMarks;
export 'domain/story_library.dart'
    show StoryLibrary, StoryNotSaved, StorySummary, StoryUnreadable;
export 'domain/story_versions.dart'
    show
        StoryChain,
        StoryVersion,
        newVersionOf,
        rebaseAfterDelete,
        storyChains,
        versionOf,
        withAudience;
export 'domain/story_fields.dart' show StoryFind, StoryListing, storyFields;
export 'presentation/stories_tab.dart' show StoriesTab, storiesFindProvider;
export 'presentation/story_page.dart'
    show
        OpenStory,
        StoryDoors,
        StoryMadeFrom,
        StoryPage,
        StoryPreview,
        openStory;
export 'presentation/story_audience_chip.dart'
    show StoryAudienceChip, audienceLabels;
export 'presentation/report_story.dart' show reportStory;
export 'presentation/story_editing.dart'
    show StoryEditing, storyEditingProvider;
export 'presentation/story_providers.dart'
    show storiesResourceUsageProvider, storyLibraryProvider;
export 'presentation/story_stage.dart' show StoryStage, storyStageProvider;
