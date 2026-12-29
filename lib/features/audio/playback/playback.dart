// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `playback` of `audio`: plays a sound file as it is ([AudioPlayback], [Clip]), plays a short
/// bundled sound quietly beside whatever else sounds ([QuietPlayback], plan motion-and-sound) and
/// knows who holds the speaker and the microphone ([SoundFocus], plan screen-hints). Used by the parts
/// `voices` (the own voices' rendered clips), `recordings`, `dictation` and `hints` and, through
/// the module's entry, by the theater (recorded lines, a show's claim). See docs/modules/audio.md,
/// "Structure (level 2)".
library;

export 'domain/audio_playback.dart'
    show AudioPlayback, Clip, ClipFormat, PlaybackUnavailable;
export 'domain/quiet_playback.dart' show QuietPlayback;
export 'domain/sound_focus.dart' show SoundClaim, SoundFocus, SoundUse;
export 'presentation/device_playback.dart'
    show DevicePlayback, DeviceQuietPlayback;
export 'presentation/sound_focus_provider.dart' show soundFocusProvider;
