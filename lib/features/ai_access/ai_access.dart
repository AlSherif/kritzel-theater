// SPDX-License-Identifier: AGPL-3.0-or-later

/// ai_access: connects the parent's OpenRouter account and is the only way off the device for AI
/// requests (consent, kid-safe preamble, limits, output check, `data_collection: deny`, model per
/// slot, the parent's cost gate; ADR-0005, ADR-0016). Consumers ask for consent and the cost gate
/// with [ensureAiSend] before every send and show [AiSendNotice] at their send button; they build their schemas with [PortableSchema], read
/// answers with [AnswerReader] and show failures through [AiProblem] (architecture review A5).
///
/// Public entry point of the module: other modules import only this file, and use the gateway
/// only in their `data/` adapters behind their own domain ports. The client, the login, the key
/// store, the model settings and the consent check stay private. See docs/modules/ai_access.md.
library;

export 'domain/ai_failure.dart'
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
        AiRateLimited;
export 'domain/ai_ports.dart' show AiGateway;
export 'domain/ai_problem.dart' show AiProblem;
export 'domain/answer_reader.dart' show AnswerReader, numbersOf;
export 'domain/portable_schema.dart' show checkPortableSchema, PortableSchema;
export 'domain/ai_request.dart'
    show AiImage, AiModelSlot, AiPart, AiRequest, AiText;
export 'domain/ai_result.dart' show AiResult, AiUsage, CostEstimate;
export 'presentation/ai_limit_message.dart'
    show dailyLimitMessage, rateLimitMessage;
export 'presentation/ai_problem_message.dart'
    show aiProblemMessage, aiProblemNeedsSettings, aiTextLanguageOf;
export 'presentation/ai_providers.dart'
    show aiAccountConnectedProvider, aiConnectionProvider, aiGatewayProvider;
export 'presentation/ai_send_notice.dart' show AiSendNotice;
export 'presentation/ai_settings_screen.dart' show AiSettingsScreen;
export 'presentation/ensure_ai_consent.dart' show ensureAiConsent, ensureAiSend;
