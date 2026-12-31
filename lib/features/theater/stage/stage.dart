// SPDX-License-Identifier: AGPL-3.0-or-later

/// `stage`, a part of `theater` (ADR-0023): plays a validated script on the Flame stage. The
/// timeline runner with its ports (`StagePort`, `TheaterImages`, `TheaterClips`), the sprite
/// turn, the stage style and role voices, the stage preferences and the "Stage" settings, the
/// game with its figures, scenery and scene changes and `TheaterScreen`; the lines are spoken and
/// the clips played by `audio`. Uses `captions` (the line on screen and the frame's dress),
/// `lighting`, `scene_look`, `effects`, `looks` and `weather`.
///
/// The entry the other parts of `theater` use (the module's own public entry is `theater.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/theater.md, "Structure (level 2)".
library;

export 'domain/theater_clips.dart' show TheaterClips;
export 'domain/theater_images.dart'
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
export 'presentation/scene_start_view.dart' show SceneStartView;
export 'presentation/stage_settings_screen.dart' show StageSettingsScreen;
export 'presentation/figure_component.dart' show TalkMotion;
export 'presentation/theater_game.dart' show StageActivity;
export 'presentation/theater_screen.dart'
    show ShowEndAction, TheaterProbe, TheaterScreen;
