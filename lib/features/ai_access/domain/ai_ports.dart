// SPDX-License-Identifier: AGPL-3.0-or-later

import 'ai_model.dart';
import 'ai_request.dart';
import 'ai_result.dart';

/// The public gateway every AI task goes through (ADR-0016 item 1). Throws an [AiFailure].
abstract interface class AiGateway {
  /// Sends [request] with the model of its slot and returns the parsed answer.
  Future<AiResult> complete(AiRequest request);

  /// What [request] would cost with the model of its slot; null when the prices are unknown
  /// (offline, not connected, no consent yet).
  Future<CostEstimate?> estimate(AiRequest request);
}

/// Whether the parent has given the current consent: today's consent version, for the provider
/// the requests go to (ADR-0016 item 5). Without it the gateway refuses every request.
abstract interface class ConsentCheck {
  Future<bool> hasCurrentConsent();
}

/// Where the provider key is kept (secure storage only).
abstract interface class KeyStore {
  Future<String?> read();
  Future<void> write(String key);
  Future<void> delete();
}

/// The model per slot: the parent's choice or the default.
abstract interface class ModelChoice {
  Future<String> modelFor(AiModelSlot slot);
}

/// What the provider's key check reports.
final class KeyInfo {
  const KeyInfo(
      {this.label, this.limitUsd, required this.usageUsd, this.remainingUsd});

  final String? label;

  /// The key's spending limit in USD; null = no limit.
  final double? limitUsd;

  /// What the key has used so far, in USD.
  final double usageUsd;
  final double? remainingUsd;
}

/// The AI provider (OpenRouter or an OpenAI-compatible endpoint). Throws an [AiFailure].
abstract interface class AiProvider {
  Future<AiResult> complete(
      {required String apiKey,
      required String model,
      required AiRequest request});

  /// Checks [apiKey] and reports its label, limit and usage.
  Future<KeyInfo> checkKey(String apiKey);

  /// The models the provider offers.
  Future<List<AiModelInfo>> models();
}
