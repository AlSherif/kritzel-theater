// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of `audio` (ADR-0040): the ports a caller fills or uses to make sound (the
/// voice [VoiceSource] with [SpokenLine], the player [AudioPlayback] with [Clip], the
/// [SoundFocus]) and a recorded line's id [RecordingId] with the catalog port [RecordingCatalog],
/// without a widget, a provider or an adapter. For code that needs the ports but not the module's
/// screens: the theater's stage parts, and a second composition root such as the web stage, which
/// supplies its own implementations.
///
/// Its whole compile closure (every import and export, whatever `show` names) is pure Dart;
/// `scripts/check_boundaries.py` checks it (`moduleModelEntry`). The module's public entry
/// `audio.dart` keeps every name it exports; modules may import either.
library;

export 'playback/playback_model.dart'
    show
        AudioPlayback,
        Clip,
        ClipFormat,
        PlaybackUnavailable,
        QuietPlayback,
        SoundClaim,
        SoundFocus,
        SoundUse;
export 'recordings/recordings_model.dart' show RecordingCatalog, RecordingId;
export 'voices/voices_model.dart'
    show
        LineSpeaker,
        NarratorSpeaker,
        RoleLineSpeaker,
        SpokenLine,
        VoiceLimits,
        VoicePacks,
        VoiceShape,
        VoiceSource,
        VoiceUnavailable;
