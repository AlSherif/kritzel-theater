// SPDX-License-Identifier: AGPL-3.0-or-later

/// audio: the family's sounds and voices (ADR-0019): plays clips as they are (part `playback`)
/// and speaks lines with the app's own voices or the device's text-to-speech and Personal Voice,
/// with the family's voice choices and the Voices settings (part `voices`), turns speech into
/// text on the device (part `dictation`, ADR-0024) and keeps the family's recordings with the
/// record sheet and the Sounds tab (part `recordings`, plan record-in-place).
///
/// Public entry point of the module: other modules import only this file. `audio` knows no
/// stories, scripts, theater or AI: a line comes as a [SpokenLine] with its own [VoiceShape].
/// The voice packs are chosen in one place, [voicePacksProvider] (review C3). Inside, the module
/// has enforced parts, each a folder with its own layers and an entry `<part>/<part>.dart`; see
/// docs/modules/audio.md, "Structure (level 2)".
library;

export 'dictation/domain/dictation.dart'
    show
        Dictation,
        DictationAvailability,
        DictationFailure,
        DictationProblem,
        DictationRoute,
        DictationText,
        NoDictation,
        dictationRoute;
export 'dictation/presentation/dictation_button.dart' show DictationButton;
export 'dictation/presentation/dictation_providers.dart'
    show dictationLanguageFor, dictationProvider;
export 'dictation/presentation/ensure_dictation.dart' show ensureDictation;
export 'playback/domain/audio_playback.dart'
    show AudioPlayback, Clip, ClipFormat, PlaybackUnavailable;
export 'playback/presentation/device_playback.dart' show DevicePlayback;
export 'recordings/domain/recorder.dart'
    show Recorder, RecorderFailure, RecorderProblem;
export 'recordings/domain/recording.dart'
    show Recording, RecordingId, RecordingKind, RecordingLimits;
export 'recordings/domain/recording_catalog.dart' show RecordingCatalog;
export 'recordings/domain/recording_tidier.dart' show RecordingTidier;
export 'recordings/presentation/record_sheet.dart'
    show
        RecordSheet,
        RecordSheetResult,
        RecordingKept,
        RecordingRemoved,
        recordingNameFor,
        showRecordSheet;
export 'recordings/presentation/recording_providers.dart'
    show
        recorderProvider,
        recordingCatalogProvider,
        recordingPlaybackProvider,
        recordingTidierProvider,
        recordingUsageProvider;
export 'recordings/presentation/sounds_tab.dart' show SoundsTab;
export 'voices/domain/spoken_line.dart'
    show
        LineSpeaker,
        NarratorSpeaker,
        RoleLineSpeaker,
        SpokenLine,
        VoiceLimits,
        VoiceShape;
export 'voices/domain/voice_packs.dart' show VoicePacks;
export 'voices/domain/voice_source.dart' show VoiceSource, VoiceUnavailable;
export 'voices/presentation/voice_licences.dart' show registerVoiceLicences;
export 'voices/presentation/voice_providers.dart'
    show deviceVoiceProvider, voicePacksProvider;
export 'voices/presentation/voice_settings_screen.dart'
    show VoiceSettingsScreen;
