// SPDX-License-Identifier: AGPL-3.0-or-later

/// `one_tap`, a part of `stories` (ADR-0018, review E1): the ways to start a story. The "Create
/// a story" chooser ([CreateStoryScreen], [openCreateStory]; the way chosen last remembered on
/// the device), "One picture, one tap" and "One idea, one tap" (the use case [OneTapStory] with
/// its session [OneTapSession], [OneTapScreen] over its controller; plans one-tap-story and
/// story-types-b-c) and the story doors the library's tabs are given ([LibraryStoryDoors]).
/// It writes through `writing`'s one write path (`WriteStory`, review E2) and opens `maker`'s
/// maker and review (sharing its widgets, problems, doors, trip and remembered choice); uses
/// the parts `maker`, `writing`, `library`, `stage_sets` and `script`.
///
/// The entry the other parts of `stories` use (the module's own public entry is `stories.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/stories.md, "One tap (part)".
library;

export 'domain/made_together_use_case.dart'
    show
        ChainAction,
        ChainDone,
        ChainOpen,
        ChainRow,
        ChainStep,
        ChainThing,
        MadeTogether;
export 'domain/one_tap_session.dart'
    show OneTapPicture, OneTapRow, OneTapSession, OneTapState, OneTapStep;
export 'domain/one_tap_story_use_case.dart'
    show
        FromNewPhotos,
        FromPictures,
        FromStageSet,
        OneTapDone,
        OneTapEnd,
        OneTapFailed,
        OneTapMaterial,
        OneTapRun,
        OneTapStart,
        OneTapStopped,
        OneTapStory,
        OneTapWriteFailed,
        OneTapWriteFailure;
export 'presentation/create_story_screen.dart'
    show CreateStoryScreen, CreateStoryWay, createStoryWays, openCreateStory;
export 'presentation/library_doors.dart'
    show
        LibraryStoryDoors,
        openOneTap,
        openOneTapFromPictures,
        openOneTapOnStageSet;
export 'presentation/made_together_screen.dart'
    show
        MadeTogetherScreen,
        madeTogetherRoute,
        madeTogetherRouteName,
        openMadeTogether;
export 'presentation/one_tap_screen.dart' show OneTapScreen;
export 'presentation/one_tap_providers.dart'
    show
        OpenThingsOfPicture,
        PickForOneTap,
        madeTogetherProvider,
        oneTapPicturesProvider,
        oneTapRunningProvider,
        oneTapStoryProvider,
        pickForOneTapOverrides,
        pickForOneTapProvider,
        thingsOfPictureProvider;
