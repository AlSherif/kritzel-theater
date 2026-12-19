// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `playback` of `audio`: plays a sound file as it is ([AudioPlayback], [Clip]). Used by the
/// part `voices` (the own voices' rendered clips) and, through the module's entry, by the theater
/// (recorded lines). See docs/modules/audio.md, "Structure (level 2)".
library;

export 'domain/audio_playback.dart'
    show AudioPlayback, Clip, ClipFormat, PlaybackUnavailable;
export 'presentation/device_playback.dart' show DevicePlayback;
