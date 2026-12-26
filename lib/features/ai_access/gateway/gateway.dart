// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `gateway` of `ai_access` (the bottom part): the one way off the device for AI requests:
/// the request and its answer, the parent's consent, the cost gate, the policy gateway with its
/// output check and its one repair, the provider port with its definitions and the
/// OpenAI-compatible adapter, the connection, the consent dialog, `ensureAiSend` and
/// `AiSendNotice`. The other parts use it only through this entry (its `data/` stays private);
/// see docs/modules/ai_access.md, "Structure (level 2)".
library;

export 'domain/ai_connection.dart';
export 'domain/ai_failure.dart';
export 'domain/ai_model.dart';
export 'domain/ai_ports.dart';
export 'domain/ai_problem.dart';
export 'domain/ai_provider_definition.dart' show openRouterOwnId;
export 'domain/ai_request.dart';
export 'domain/ai_result.dart';
export 'domain/cost_gate.dart';
export 'presentation/ai_limit_message.dart'
    show dailyLimitMessage, rateLimitMessage;
export 'presentation/ai_problem_message.dart'
    show
        AiAllowanceUse,
        aiProblemMessage,
        aiProblemNeedsSettings,
        aiTextLanguageOf,
        aiTextLanguages,
        aiUsesAllowance;
// Port-typed providers and the notifiers only (review G4): the providers typed by a `data/`
// class, the raw provider and the key store stay inside the part; the gateway's wiring and the
// tests reach them through the file itself (`test/architecture/gateway_entry_test.dart`).
export 'presentation/ai_providers.dart'
    show
        aiAccountConnectedProvider,
        aiAllowanceInUseProvider,
        aiConnectionProvider,
        aiConsentProvider,
        aiCostGateProvider,
        aiGatewayProvider,
        aiModelCatalogProvider,
        aiNeedsSetUpProvider,
        aiSpentTodayProvider,
        aiSubscriptionOfferedProvider,
        aiWayProvider,
        consentCheckProvider,
        currentAudienceProvider,
        modelPreferencesProvider;
export 'presentation/consent_dialog.dart' show AiConsentDialog, askForAiConsent;
export 'presentation/ensure_ai_consent.dart'
    show ensureAiConsent, ensureAiSend, usdAmount;
export 'presentation/managed_ai_access.dart'
    show ManagedAiAccess, managedAiAccessProvider, startAiAccess;
