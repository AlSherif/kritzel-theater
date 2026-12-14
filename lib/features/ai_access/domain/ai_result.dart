// SPDX-License-Identifier: AGPL-3.0-or-later

/// Tokens used by one completion and its cost in USD when the provider reports it.
final class AiUsage {
  const AiUsage(
      {required this.inputTokens, required this.outputTokens, this.costUsd});

  final int inputTokens;
  final int outputTokens;

  /// The cost the provider charged, in USD; null when it doesn't say.
  final double? costUsd;
}

/// The answer of a completion: the parsed JSON object (it matched the request's schema as far as
/// the provider enforces it; consumers still validate), the model that answered and the usage.
final class AiResult {
  const AiResult(
      {required this.json, required this.model, required this.usage});

  final Map<String, Object?> json;
  final String model;
  final AiUsage usage;
}

/// What a request will cost, from the model's prices: the input (text and images) plus no output
/// ([minUsd]) up to the full output cap ([maxUsd]).
final class CostEstimate {
  const CostEstimate({required this.minUsd, required this.maxUsd});

  final double minUsd;
  final double maxUsd;
}
