// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `dictation` of `audio`: speech to text on the device (ADR-0024). The [Dictation] port
/// with its own channels on iOS and Android, the rule [dictationRoute] (on the device; the
/// device's service only when a parent switched it on), the parent's setting, [ensureDictation]
/// for a microphone tap and the [DictationButton]. Uses no other part. See
/// docs/modules/audio.md, "Dictation (part dictation)".
library;

export 'domain/dictation.dart'
    show
        Dictation,
        DictationAvailability,
        DictationFailure,
        DictationProblem,
        DictationRoute,
        DictationText,
        NoDictation,
        dictationRoute;
export 'presentation/dictation_button.dart' show DictationButton;
export 'presentation/dictation_providers.dart'
    show dictationLanguageFor, dictationPreferencesProvider, dictationProvider;
export 'presentation/dictation_setting_card.dart' show DictationSettingCard;
export 'presentation/ensure_dictation.dart' show ensureDictation;
