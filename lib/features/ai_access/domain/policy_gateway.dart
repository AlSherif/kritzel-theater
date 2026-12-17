// SPDX-License-Identifier: AGPL-3.0-or-later

import 'ai_failure.dart';
import 'ai_model.dart';
import 'ai_ports.dart';
import 'ai_request.dart';
import 'ai_result.dart';
import 'cost_gate.dart';
import 'kid_safe_prompt.dart';
import 'output_check.dart';
import 'request_limits.dart';

/// The gate's policy in front of the provider (ADR-0016), in this order: no current consent, no
/// request ([AiNoConsent], checked before the key is read or anything is sent); no key,
/// [AiNotConnected]; a request beyond the limits throws an [ArgumentError] before sending; the
/// system message starts with the [kidSafePreamble]; the model of the request's slot; the
/// answer must pass [checkOutput] with the request's field limits ([AiInvalidOutput]). The provider adds the privacy settings
/// (`data_collection: deny`). What a paid request cost is added to today's spend in [costs] (the
/// cost gate's total), also when its answer is then refused (by the client: cut off or unreadable;
/// or by the output check): it was paid.
final class PolicyGateway implements AiGateway {
  PolicyGateway({
    required ConsentCheck consent,
    required KeyStore keys,
    required ModelChoice models,
    required AiProvider provider,
    CostGateStore? costs,
  })  : _consent = consent,
        _keys = keys,
        _models = models,
        _provider = provider,
        _costs = costs;

  final ConsentCheck _consent;
  final KeyStore _keys;
  final ModelChoice _models;
  final AiProvider _provider;
  final CostGateStore? _costs;

  /// Throws an [AiFailure]; an [ArgumentError] for a request beyond the limits (a consumer bug);
  /// a [StateError] only when the bundled defaults lack the slot (a build error, caught by
  /// `model_settings_test`).
  @override
  Future<AiResult> complete(AiRequest request) async {
    if (!await _consent.hasCurrentConsent()) throw const AiNoConsent();
    final key = await _keys.read();
    if (key == null) throw const AiNotConnected();
    checkRequestLimits(request);
    final model = await _models.modelFor(request.slot);
    final sent = _withPreamble(request);
    final AiResult result;
    try {
      result =
          await _provider.complete(apiKey: key, model: model, request: sent);
    } on AiInvalidOutput {
      // Cut off at the token cap or not readable: the provider charged it all the same, at an
      // unknown cost; the upper estimate counts.
      await _addSpent(
          model, sent, const AiUsage(inputTokens: 0, outputTokens: 0));
      rethrow;
    }
    await _addSpent(model, sent, result.usage);
    return AiResult(
        json: checkOutput(result.json, fieldLimits: request.fieldLimits),
        model: result.model,
        usage: result.usage);
  }

  /// Adds what the request cost to today's spend: the provider's reported cost, else the upper
  /// estimate from the model's prices (nothing when they can't be read); a free model costs
  /// nothing. Only the number is kept; a store that fails never costs the answer.
  Future<void> _addSpent(String model, AiRequest sent, AiUsage usage) async {
    final costs = _costs;
    if (costs == null || isFreeModel(model)) return;
    var cost = usage.costUsd;
    if (cost == null) {
      try {
        for (final info in await _provider.models()) {
          if (info.id == model) cost = estimateCost(sent, info).maxUsd;
        }
      } on Object {
        // The spend stays as it is: an unknown cost.
      }
    }
    try {
      if (cost != null) await costs.addSpent(cost);
    } on Object {
      // Never lose a paid answer over its bookkeeping.
    }
  }

  /// [request] as it is sent: the kid-safe preamble before the consumer's instructions.
  static AiRequest _withPreamble(AiRequest request) => AiRequest(
        slot: request.slot,
        instructions: withKidSafePreamble(request.instructions),
        parts: request.parts,
        schemaName: request.schemaName,
        jsonSchema: request.jsonSchema,
        maxOutputTokens: request.maxOutputTokens,
        fieldLimits: request.fieldLimits,
      );

  @override
  Future<CostEstimate?> estimate(AiRequest request) async {
    // The model list is public, but no consumer path contacts the provider before consent
    // (the parent's settings may: the key check and the model list, without kids' data).
    // A request beyond the limits fails here too, so no cost is shown for it.
    checkRequestLimits(request);
    if (!await _consent.hasCurrentConsent()) return null;
    if (await _keys.read() == null) return null;
    try {
      final id = await _models.modelFor(request.slot);
      final models = await _provider.models();
      for (final model in models) {
        if (model.id == id) {
          return estimateCost(_withPreamble(request), model);
        }
      }
      return null;
    } on AiFailure {
      return null;
    } on StateError {
      return null;
    } on FormatException {
      return null;
    }
  }
}
