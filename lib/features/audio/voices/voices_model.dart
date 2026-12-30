// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `voices` of `audio`: a spoken line, its speakers and the voice port
/// of `voices.dart`, without the voices, their providers and settings, for the module's model
/// entry `audio_model.dart` (ADR-0040). `scripts/check_boundaries.py` checks that it exports only
/// `domain/` files.
library;

export 'domain/spoken_line.dart'
    show
        LineSpeaker,
        NarratorSpeaker,
        RoleLineSpeaker,
        SpokenLine,
        VoiceLimits,
        VoiceShape;
export 'domain/voice_packs.dart' show VoicePacks;
export 'domain/voice_source.dart' show VoiceSource, VoiceUnavailable;
