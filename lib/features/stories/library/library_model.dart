// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `library` of `stories`: the Story model and its domain rules of
/// `library.dart`, without the Stories tab, its providers and the story store, for the domain and
/// data code of the other parts and for the module's model entry `stories_model.dart`
/// (ADR-0040). Its whole compile closure is pure Dart; `scripts/check_boundaries.py` checks that
/// it exports only `domain/` files.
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
export 'domain/playable_story.dart' show PlayableStories, PlayableStory;
export 'domain/sample_stories.dart' show SampleStories;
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
export 'domain/picture_stories.dart'
    show picturesOfStories, usersOfPictureThings;
export 'domain/story_fields.dart' show StoryListing;
export 'domain/story_versions.dart'
    show
        StoryChain,
        StoryVersion,
        newVersionOf,
        rebaseAfterDelete,
        storyChains,
        versionOf,
        withAudience;
