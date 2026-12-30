// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `playback` of `audio`: the playback and sound focus ports of
/// `playback.dart`, without the device player and the providers, for the module's model entry
/// `audio_model.dart` (ADR-0040). `scripts/check_boundaries.py` checks that it exports only
/// `domain/` files.
library;

export 'domain/audio_playback.dart'
    show AudioPlayback, Clip, ClipFormat, PlaybackUnavailable;
export 'domain/quiet_playback.dart' show QuietPlayback;
export 'domain/sound_focus.dart' show SoundClaim, SoundFocus, SoundUse;
