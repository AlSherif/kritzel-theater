// SPDX-License-Identifier: AGPL-3.0-or-later

/// theater: performs a story script as a paper-puppet show (Flame stage, timeline runner, captions, voices).
///
/// Public entry point of the module: other modules import only this file.
/// See docs/modules/theater.md.
library;

export 'domain/spoken_line.dart'
    show LineSpeaker, NarratorSpeaker, RoleLineSpeaker, SpokenLine;
export 'domain/theater_clips.dart' show TheaterClips;
export 'domain/theater_images.dart'
    show FigureImage, SpriteOrientation, SpriteView, TheaterImages;
export 'domain/voice_source.dart' show VoiceSource, VoiceUnavailable;
export 'presentation/theater_game.dart' show StageActivity;
export 'presentation/theater_screen.dart' show TheaterProbe, TheaterScreen;
export 'presentation/voice_licences.dart' show registerVoiceLicences;
export 'presentation/voice_settings_screen.dart' show VoiceSettingsScreen;
