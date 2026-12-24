// SPDX-License-Identifier: AGPL-3.0-or-later

import 'ai_failure.dart';
import 'ai_model.dart';
import 'ai_provider_definition.dart';
import 'ai_request.dart';
import 'ai_result.dart';

/// The public gateway every AI task goes through (ADR-0016 item 1). Throws an [AiFailure] for
/// everything the family can run into; a request beyond the limits (`request_limits.dart`: too
/// many or too large images, too much text) is a consumer bug and throws an [ArgumentError]
/// before anything is sent.
abstract interface class AiGateway {
  /// Sends [request] with the model of its slot and returns the parsed answer. Throws an
  /// [AiFailure], or an [ArgumentError] for a request beyond the limits.
  Future<AiResult> complete(AiRequest request);

  /// What [request] would cost with the model of its slot; null when the prices are unknown
  /// (offline, not connected, no consent yet). Throws an [ArgumentError] for a request beyond
  /// the limits, like [complete].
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

/// How a request asks for its answer's shape: a strict JSON Schema as the response format where
/// the model supports structured outputs, otherwise JSON mode (`response_format: json_object`)
/// with the schema in the instructions; the gateway's output check and the consumer's check
/// stand in for the provider's (plan provider-port, D3).
enum AiOutputMode { strictSchema, jsonObject }

/// One AI provider the gateway can send to (ADR-0027 decision 1): built from an
/// [AiProviderDefinition]. One HTTP send per call, no retries. Throws an [AiFailure].
abstract interface class AiProvider {
  /// The definition it was built from.
  Future<AiProviderDefinition> definition();

  /// Sends [request] (as the gateway passes it on: the preamble already added) to [model] with
  /// [apiKey], asking for the answer's shape by [mode].
  Future<AiResult> send(
      {required String apiKey,
      required String model,
      required AiRequest request,
      AiOutputMode mode = AiOutputMode.strictSchema});

  /// Checks [apiKey] and reports its label, limit and usage (`GET /key`).
  Future<KeyInfo> keyStatus(String apiKey);

  /// The models the provider offers, with their capabilities and prices.
  Future<List<AiModelInfo>> models();

  /// Exchanges a login code with its PKCE verifier for a new key, for a definition whose
  /// `login` is [openRouterPkceLogin]; [AiModelUnsupported] for any other.
  Future<String> exchangeCode(String code, String verifier);
}
