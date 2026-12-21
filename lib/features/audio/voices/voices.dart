// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `voices` of `audio`: speaks lines ([VoiceSource] with [SpokenLine]) with the app's own
/// voices (voice packs, the clip cache) or the device's text-to-speech and Personal Voice, keeps
/// the family's voice choices and the Voices section of the settings. Uses the part `playback`. See
/// docs/modules/audio.md, "Structure (level 2)".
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
export 'presentation/voice_licences.dart' show registerVoiceLicences;
export 'presentation/voice_providers.dart'
    show deviceVoiceProvider, voicePacksProvider;
export 'presentation/voice_settings_section.dart' show VoiceSettingsSection;
