// SPDX-License-Identifier: AGPL-3.0-or-later

/// `maker`, a part of `stories` (ADR-0018, review "Lighting & looks" F1): the screens and the
/// screen state around the writer. "Make a story" ([StoryMakerScreen]) and its review
/// ([StoryReviewScreen], [storyReviewRoute]) with their controller and its problems
/// ([MakerProblem], [makerProblemOf]); the shared writing widgets ([WritingProblemCard],
/// [writingColumn], ...); the doors the library's tabs are given ([openStoryMaker],
/// [openStoryDraft], [makeNewStoryFrom], plan prompt-screen); the maker's trip into the library
/// ([VisitLibrary], [LibraryTripCollector], plan story-types-b-c); "Translate this story"'s
/// screen ([TranslateStoryScreen], [translateStoryFrom], plan versions-and-translation); the way
/// of creating a story remembered on this device ([createStoryChoicesProvider]); the playbill,
/// the wait while a story is written ([Playbill], [PlaybillCover], [PlaybillBrief]; plan
/// playbill). Uses the parts
/// `writing` (the writer, the translator and the maker session's rules), `library`,
/// `stage_sets` and `script`.
///
/// The entry the other parts of `stories` use (the module's own public entry is `stories.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/stories.md, "Maker (part)".
library;

export 'presentation/library_trip.dart'
    show
        LibraryTrip,
        LibraryTripBar,
        LibraryTripCollector,
        VisitLibrary,
        visitLibraryOverrides,
        visitLibraryProvider;
export 'presentation/maker_providers.dart' show createStoryChoicesProvider;
export 'presentation/playbill.dart' show Playbill, PlaybillCover;
export 'presentation/playbill_controller.dart' show PlaybillBrief;
export 'presentation/story_doors.dart'
    show makeNewStoryFrom, openStoryDraft, openStoryMaker;
export 'presentation/story_maker_screen.dart' show StoryMakerScreen;
export 'presentation/story_maker_controller.dart'
    show
        MakerFailed,
        MakerNotSaved,
        MakerProblem,
        MakerTooMuch,
        MakerUnsuitableAnswer,
        MakerUnsuitableRequest,
        makerProblemOf;
export 'presentation/unsuitable_places.dart'
    show WritingFixes, resolveWritingRequest;
export 'presentation/story_review_screen.dart'
    show StoryReviewScreen, storyReviewRoute;
export 'presentation/translate_story_screen.dart'
    show
        TranslateStoryScreen,
        openTranslateStory,
        translateLabel,
        translateStoryFrom;
export 'presentation/writing_widgets.dart'
    show
        WritingProblemCard,
        openWritingAiSettings,
        everyonePlaysSwitch,
        withLibrarySwitch,
        wishNote,
        writingButtonHeight,
        writingColumn,
        writingHeading;
