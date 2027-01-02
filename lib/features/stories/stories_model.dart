// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of `stories` (ADR-0040): the script model whole (the part `script`), the Story
/// model with [StoryAudience], the stage set model, and [decodeStory], the storage format's reader
/// (ADR-0003: the formats are serializers of the central contract), without a widget, a provider
/// or an adapter. For code that needs the model but not the module's screens: the theater's stage
/// parts, and a second composition root such as the web stage.
///
/// Its whole compile closure (every import and export, whatever `show` names) is pure Dart: no
/// Flutter, plugin, database or `presentation/` file, and no `data/` file but the named reader
/// `library/data/story_storage_codec.dart` with the format files beside it;
/// `scripts/check_boundaries.py` checks it (`moduleModelEntry`, `modelEntryReaders`). The module's
/// public entry `stories.dart` keeps every name it exports; modules may import either.
library;

export 'script/script.dart';
export 'library/library_model.dart'
    show
        AnyoneSpeaks,
        FigureSpeaks,
        LineSpeaker,
        NarratorSpeaks,
        OneOfSpeaks,
        OtherSpeaker,
        OwnLine,
        PlayableStories,
        PlayableStory,
        SampleStories,
        ScriptedStory,
        Story,
        StoryAudience,
        StoryBrief,
        StoryBriefLimits,
        StoryContent,
        StoryId,
        StoryLibrary,
        StoryNotSaved,
        StoryUnreadable;
export 'library/data/story_storage_codec.dart'
    show StoryFormatException, StoryFormatProblem, decodeStory;
export 'stage_sets/stage_sets_model.dart'
    show
        PaperScreenBase,
        PictureArea,
        PlacedFigure,
        PlacedFigureId,
        PlacedScreenCloud,
        PlacedScreenLight,
        PlateScreenBase,
        PlateScreenCloud,
        PlateScreenLight,
        ScreenBase,
        ScreenCloud,
        ScreenDirection,
        ScreenId,
        ScreenLight,
        ScreenWay,
        ShowFigure,
        StageRole,
        StageScreen,
        StageSet,
        StageSetCasting,
        StageSetCatalog,
        StageSetId,
        StageSetLimits,
        StageSetShowImages,
        stageSetCasting;
