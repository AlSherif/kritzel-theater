// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `settings` of `ai_access` (→ `gateway`, `safety`): the grown-ups' AI settings screen with
/// the connection, the consent, the cost gate, the model picker per slot, the audience and the
/// words marked as fine; the language check's dialogs (plan language-check), which open the AI
/// settings for the extra rules. See
/// docs/modules/ai_access.md, "Structure (level 2)".
library;

export 'presentation/ai_settings_screen.dart' show AiSettingsScreen;
export 'presentation/unsuitable_dialogs.dart'
    show
        InputFix,
        UnsuitableAnswerChoice,
        UnsuitableFinding,
        UnsuitableInputChoice,
        UnsuitablePlace,
        confirmShowAnyway,
        resolveUnsuitable,
        resolveUnsuitableInput,
        unsuitableAudienceName;
