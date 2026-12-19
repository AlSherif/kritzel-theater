// SPDX-License-Identifier: AGPL-3.0-or-later

/// audio: the family's sounds and voices (ADR-0019): plays clips (part `playback`) and speaks
/// lines with the app's own voices or the device's (part `voices`, from the next step).
///
/// Public entry point of the module: other modules import only this file. `audio` knows no
/// stories, scripts, theater or AI. Inside, the module has enforced parts, each a folder with its
/// own layers and an entry `<part>/<part>.dart`; see docs/modules/audio.md, "Structure (level 2)".
library;

export 'playback/domain/audio_playback.dart'
    show AudioPlayback, Clip, ClipFormat, PlaybackUnavailable;
export 'playback/presentation/device_playback.dart' show DevicePlayback;
