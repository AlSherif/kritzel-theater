// SPDX-License-Identifier: AGPL-3.0-or-later

/// ai_access: connects the parent's OpenRouter account and is the only way off the device for AI
/// requests (consent, the audience's preamble, limits, output check, `data_collection: deny`, model per
/// slot, the parent's cost gate; ADR-0005, ADR-0016). Consumers ask for consent and the cost gate
/// with [ensureAiSend] before every send and show [AiSendNotice] at their send button; they build their schemas with [PortableSchema], read
/// answers with [AnswerReader] and show failures through [AiProblem] (architecture review A5).
///
/// Public entry point of the module: other modules import only this file, and use the gateway
/// only in their `data/` adapters behind their own domain ports. The client, the login, the key
/// store, the model settings and the consent check stay private. See docs/modules/ai_access.md.
library;

export 'gateway/domain/ai_failure.dart'
    show
        AiFailure,
        AiInvalidKey,
        AiInvalidOutput,
        AiModelUnsupported,
        AiNoConsent,
        AiNoCredit,
        AiNotConnected,
        AiOffline,
        AiProviderUnavailable,
        AiRateLimited,
        AiUnsuitableContent,
        AiUnsuitableInput,
        InputFinding;
export 'gateway/domain/ai_ports.dart' show AiGateway;
export 'gateway/domain/ai_problem.dart' show AiProblem;
export 'gateway/domain/answer_reader.dart' show AnswerReader, numbersOf;
export 'gateway/domain/portable_schema.dart'
    show checkPortableSchema, PortableSchema;
export 'gateway/domain/ai_request.dart'
    show
        AiImage,
        AiModelSlot,
        AiPart,
        AiRequest,
        AiText,
        AiTextOrigin,
        AiTextPart,
        AnswerCheck,
        AnswerVerdict,
        RepairRequest;
export 'gateway/domain/ai_result.dart'
    show AiRepair, AiResult, AiUsage, CostEstimate;
export 'gateway/presentation/ai_limit_message.dart'
    show dailyLimitMessage, rateLimitMessage;
export 'gateway/presentation/ai_problem_message.dart'
    show
        AiAllowanceUse,
        aiProblemMessage,
        aiProblemNeedsSettings,
        aiTextLanguageOf,
        aiUsesAllowance;
export 'gateway/presentation/ai_providers.dart'
    show
        aiAccountConnectedProvider,
        aiAllowanceInUseProvider,
        aiConnectionProvider,
        aiGatewayProvider,
        aiNeedsSetUpProvider,
        currentAudienceProvider;
export 'gateway/presentation/ai_send_notice.dart' show AiSendNotice;
export 'gateway/presentation/managed_ai_access.dart' show startAiAccess;
export 'safety/domain/audience_rules.dart' show AiAudience, AudienceRules;
export 'settings/presentation/ai_settings_screen.dart' show AiSettingsScreen;
export 'settings/presentation/unsuitable_dialogs.dart'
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
export 'gateway/domain/ai_report.dart' show ReportContext, supportAddress;
export 'gateway/presentation/report_ai_output.dart'
    show reportAiOutput, reportThisLabel;
export 'gateway/presentation/ensure_ai_consent.dart'
    show ensureAiConsent, ensureAiSend;
