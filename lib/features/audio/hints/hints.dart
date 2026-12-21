// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `hints` of `audio` (plan screen-hints): the screens' spoken hints. [ScreenHint] (a
/// speaker button that plays a screen's one or two sentences once by itself and again on a tap),
/// [ScreenHints] (when a hint plays, one at a time under the `SoundFocus` of the part
/// `playback`), the [HintMemory] of this device and the parent's [HintSettingCard]. Speaks with
/// the narrator's voice of the part `voices`. See docs/modules/audio.md, "Spoken hints (part
/// hints)".
library;

export 'domain/hint_memory.dart' show HintMemory, InMemoryHintMemory;
export 'domain/screen_hints_use_case.dart' show HintLine, ScreenHints;
export 'presentation/hint_providers.dart'
    show defaultHintMemory, hintMemoryProvider, screenHintsProvider;
export 'presentation/hint_setting_card.dart' show HintSettingCard;
export 'presentation/hint_voice.dart' show hintLanguageFor, hintVoiceProvider;
export 'presentation/screen_hint.dart' show ScreenHint;
