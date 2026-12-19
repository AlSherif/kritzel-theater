// SPDX-License-Identifier: AGPL-3.0-or-later

/// theater: performs a story script as a paper-puppet show (Flame stage, timeline runner,
/// captions); the lines are spoken and recorded clips played by `audio`.
///
/// Public entry point of the module: other modules import only this file.
/// See docs/modules/theater.md.
library;

export 'stage/domain/theater_clips.dart' show TheaterClips;
export 'stage/domain/theater_images.dart'
    show FigureImage, SpriteOrientation, SpriteView, TheaterImages;
export 'stage/presentation/stage_settings_screen.dart' show StageSettingsScreen;
export 'stage/presentation/theater_game.dart' show StageActivity;
export 'stage/presentation/theater_screen.dart'
    show TheaterProbe, TheaterScreen;
