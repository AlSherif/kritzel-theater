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
export 'presentation/ai_limit_message.dart';
export 'presentation/ai_problem_message.dart';
export 'presentation/ai_providers.dart';
export 'presentation/consent_dialog.dart';
export 'presentation/ensure_ai_consent.dart';
export 'presentation/managed_ai_access.dart';
