// SPDX-License-Identifier: AGPL-3.0-or-later

/// audio: the family's sounds and voices (ADR-0019): plays clips as they are (part `playback`)
/// and speaks lines with the app's own voices or the device's text-to-speech and Personal Voice,
/// with the family's voice choices and the Voices settings (part `voices`), turns speech into
/// text on the device (part `dictation`, ADR-0024) and keeps the family's recordings with the
/// record sheet and the Sounds tab (part `recordings`, plan record-in-place) and speaks the
/// screens' hints (part `hints`, plan screen-hints) under one sound focus (part `playback`).
///
/// Public entry point of the module: other modules import this file, or the pure model entry
/// `audio_model.dart` when they need only the ports (ADR-0040). `audio` knows no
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
export 'dictation/presentation/dictation_setting_card.dart'
    show DictationSettingCard;
export 'dictation/presentation/ensure_dictation.dart' show ensureDictation;
export 'hints/domain/screen_hints_use_case.dart' show HintLine;
export 'hints/presentation/hint_setting_card.dart' show HintSettingCard;
export 'hints/presentation/screen_hint.dart' show ScreenHint;
export 'playback/domain/audio_playback.dart'
    show AudioPlayback, Clip, ClipFormat, PlaybackUnavailable;
export 'playback/domain/quiet_playback.dart' show QuietPlayback;
export 'playback/domain/sound_focus.dart' show SoundClaim, SoundFocus, SoundUse;
export 'playback/presentation/device_playback.dart'
    show DevicePlayback, DeviceQuietPlayback;
export 'playback/presentation/sound_focus_provider.dart'
    show soundFocusProvider;
export 'recordings/domain/recorder.dart'
    show Recorder, RecorderFailure, RecorderProblem;
export 'recordings/domain/recording.dart'
    show Recording, RecordingId, RecordingKind, RecordingLimits;
export 'recordings/domain/recording_catalog.dart' show RecordingCatalog;
export 'recordings/domain/recording_tidier.dart' show RecordingTidier;
export 'recordings/presentation/item_links.dart'
    show ItemLinks, ItemPreview, OpenItem, soundItemLinksProvider;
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
export 'recordings/presentation/new_marks.dart' show newSoundsSinceProvider;
export 'recordings/presentation/sound_page.dart' show SoundPage, openSound;
export 'recordings/presentation/sounds_tab.dart'
    show SoundsFindNotifier, SoundsTab, soundsFindProvider;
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
export 'voices/presentation/voice_settings_section.dart'
    show VoiceSettingsSection;
