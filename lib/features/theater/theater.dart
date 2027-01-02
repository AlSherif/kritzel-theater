// SPDX-License-Identifier: AGPL-3.0-or-later

/// theater: performs stories as a paper-puppet show (ADR-0023). It loads what a show needs (the
/// script and the stage sets from `stories`, figures and pictures from `drawings`, voices and
/// recordings from `audio`) and plays it on the Flame stage with captions; it owns the screens
/// Play, Try on stage ([TryOnStageScreen] with a [ShowChoice]) and Play through, which
/// `stories`' screens open through the [TheaterStoryStage] the app shell wires. The story editor
/// composes the stage's [SceneStartView] (a scene's start, with gestures; plan
/// manual-adjustment) on the library's images ([theaterImagesProvider]). Its look definitions
/// (weathers, seasons, times of day, mood looks, effect variants; ADR-0028) reach the writer as
/// `stories`' `LookVocabulary` through [TheaterLookVocabulary], which the app shell wires.
///
/// What the stage needs from the device to make sound comes through its port [StageSound]
/// ([stageSoundProvider]), which the composition root wires (ADR-0040).
///
/// Public entry point of the module: other modules import only this file; a composition root
/// that needs the stage alone imports `theater_stage.dart` (ADR-0040). Inside, the parts
/// `performance`, `stage`, `captions`, `lighting`, `scene_look`, `looks`, `particles`, `weather` and
/// `effects`; see docs/modules/theater.md, "Structure (level 2)".
library;

export 'looks/presentation/theater_look_vocabulary.dart'
    show TheaterLookVocabulary;
export 'stage/domain/theater_clips.dart' show TheaterClips;
export 'stage/domain/theater_images.dart'
    show
        FigureImage,
        LayerCloud,
        LayerLight,
        LightWords,
        PlateCloud,
        PlateLight,
        SpriteBox,
        SpriteOrientation,
        SpriteView,
        StageCloud,
        StageLightSource,
        TheaterImages;
export 'stage/presentation/scene_start_view.dart' show SceneStartView;
export 'stage/presentation/stage_settings_screen.dart' show StageSettingsScreen;
export 'stage/presentation/figure_component.dart' show TalkMotion;
export 'stage/presentation/theater_game.dart' show StageActivity;
export 'stage/presentation/show_audience.dart'
    show ShowAudience, showAudienceProvider;
export 'captions/domain/caption_rules.dart' show CaptionLight;
export 'captions/domain/caption_style.dart' show CaptionBackground;
export 'captions/presentation/stage_dress.dart'
    show
        CaptionInks,
        PlainStageDress,
        StageDress,
        StageMark,
        stageDressProvider;
export 'stage/presentation/stage_sound.dart'
    show StagePlayback, StageSound, stageSoundProvider;
export 'stage/presentation/theater_screen.dart'
    show ShowEndAction, TheaterProbe, TheaterScreen;
export 'performance/presentation/stage_theater_images.dart'
    show theaterImagesProvider;
export 'performance/presentation/show_choice.dart'
    show ImageShow, PaperShow, ShowChoice, StageSetShow;
export 'performance/presentation/show_end_doors.dart'
    show ShowEndDoors, showEndDoorsProvider;
export 'performance/presentation/theater_story_stage.dart'
    show TheaterStoryStage;
export 'performance/presentation/try_on_stage_screen.dart'
    show TryOnStageScreen;
