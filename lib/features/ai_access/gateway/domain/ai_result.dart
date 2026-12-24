// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../safety/safety.dart' show AiAudience;

/// Tokens used by one completion and its cost in USD when the provider reports it.
final class AiUsage {
  const AiUsage(
      {required this.inputTokens, required this.outputTokens, this.costUsd});

  final int inputTokens;
  final int outputTokens;

  /// The cost the provider charged, in USD; null when it doesn't say.
  final double? costUsd;
}

/// What became of the gateway's one repair (plan provider-port, D3).
enum AiRepair {
  /// None was needed: the first answer passed (or the request has no check).
  none,

  /// The repair's answer is the one returned.
  repaired,

  /// The repair came back worse (unreadable or with a blocking problem): the first answer, with
  /// only problems that don't block, is returned; the repair's is in [AiResult.otherAnswer].
  notTaken,

  /// The repair request would go beyond the limits: the first answer is returned.
  notSent,

  /// The repair send failed (offline, a limit, the provider): the first answer is returned.
  failed,
}

/// The answer of a completion: the parsed JSON object (it matched the request's schema as far as
/// the provider enforces it, passed the output check and the consumer's check; consumers still
/// validate), the model that answered and the usage of every send. With a check (`AiRequest.check`)
/// the gateway may have sent twice ([sends]); [problems] are what the check still finds in the
/// returned answer (never blocking), [repair] what became of the repair, and [otherAnswer] the
/// other answer that came back (the first one when the repair's is returned, the repair's when it
/// was not taken): paid for, never dropped. [audience] is the audience whose rules the answer was
/// made under and [hasExtraRules] whether the parent's extra rules were in force (plan
/// audience-setting): the gateway reads the setting for each request, the consumer can't choose.
final class AiResult {
  const AiResult({
    required this.json,
    required this.model,
    required this.usage,
    this.sends = 1,
    this.problems = const [],
    this.repair = AiRepair.none,
    this.otherAnswer,
    this.audience = AiAudience.child,
    this.hasExtraRules = false,
  });

  final Map<String, Object?> json;
  final String model;

  /// The tokens and cost of every send together.
  final AiUsage usage;

  /// How many requests were sent (1 or 2).
  final int sends;
  final List<String> problems;
  final AiRepair repair;
  final Map<String, Object?>? otherAnswer;

  /// The audience whose rules the request was sent under (a known one: an unknown setting reads
  /// as [AiAudience.child]).
  final AiAudience audience;

  /// Whether the parent's extra rules were added after the fixed rules.
  final bool hasExtraRules;
}

/// What a request will cost, from the model's prices: the input (text and images) plus no output
/// ([minUsd]) up to the full output cap ([maxUsd]); with a check, [maxUsd] also counts the
/// gateway's one repair.
final class CostEstimate {
  const CostEstimate({required this.minUsd, required this.maxUsd});

  final double minUsd;
  final double maxUsd;
}
