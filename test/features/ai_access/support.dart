// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_provider_definition.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';

/// A recorded OpenRouter response from `test/fixtures/openrouter/`.
String fixture(String name) =>
    File('test/fixtures/openrouter/$name').readAsStringSync();

/// A small vision request: instructions, one text and one image part.
AiRequest visionRequest(
        {int maxOutputTokens = 500,
        String instructions = 'Name the figures.',
        List<AiPart>? parts,
        Map<String, int> fieldLimits = const {}}) =>
    AiRequest(
      slot: AiModelSlot.vision,
      instructions: instructions,
      parts: parts ??
          [
            const AiText('Boxes 1 and 2.'),
            AiImage(Uint8List.fromList([1, 2, 3, 4]), 'image/jpeg'),
          ],
      schemaName: 'figure_names',
      jsonSchema: const {
        'type': 'object',
        'properties': {
          'figures': {'type': 'array'},
        },
        'required': ['figures'],
        'additionalProperties': false,
      },
      maxOutputTokens: maxOutputTokens,
      fieldLimits: fieldLimits,
    );

/// A key store in memory.
final class MemoryKeyStore implements KeyStore {
  MemoryKeyStore([this.key]);

  String? key;
  int reads = 0;

  @override
  Future<String?> read() async {
    reads++;
    return key;
  }

  @override
  Future<void> write(String key) async => this.key = key;

  @override
  Future<void> delete() async => key = null;
}

/// A consent check with a fixed answer.
final class FixedConsent implements ConsentCheck {
  const FixedConsent(this.given);

  final bool given;

  @override
  Future<bool> hasCurrentConsent() async => given;
}

/// A fixed model per slot.
final class FixedModels implements ModelChoice {
  const FixedModels(this.model);

  final String model;

  @override
  Future<String> modelFor(AiModelSlot slot) async => model;
}

/// A provider that records its calls and answers from fields.
final class FakeProvider implements AiProvider {
  FakeProvider(
      {this.info,
      this.failure,
      this.list = const [],
      this.answer = const {'ok': true},
      this.costUsd,
      AiProviderDefinition? definition})
      : defined = definition ?? AiProviderDefinition.openRouterOwn;

  KeyInfo? info;
  Object? failure;
  List<AiModelInfo> list;
  AiProviderDefinition defined;

  /// The JSON object [send] answers with.
  Map<String, Object?> answer;

  /// Answers [send] gives in turn before [answer] (a map is returned, anything else thrown).
  final script = <Object>[];

  /// The cost [send] reports (null: none).
  double? costUsd;

  /// What [send] alone throws (an answer the client rejects after it was paid for).
  Object? completeFailure;
  final calls = <String>[];

  /// The request [send] got last, as the gateway passed it on, and every one in turn.
  AiRequest? lastRequest;
  final requests = <AiRequest>[];

  /// The output mode of every send in turn.
  final modes = <AiOutputMode>[];

  @override
  Future<AiProviderDefinition> definition() async => defined;

  @override
  Future<AiResult> send(
      {required String apiKey,
      required String model,
      required AiRequest request,
      AiOutputMode mode = AiOutputMode.strictSchema}) async {
    calls.add('complete $model');
    lastRequest = request;
    requests.add(request);
    modes.add(mode);
    if (failure case final failure?) throw failure;
    if (completeFailure case final failure?) throw failure;
    final next = script.isEmpty ? answer : script.removeAt(0);
    if (next is! Map<String, Object?>) throw next;
    return AiResult(
        json: next,
        model: model,
        usage: AiUsage(inputTokens: 1, outputTokens: 1, costUsd: costUsd));
  }

  @override
  Future<KeyInfo> keyStatus(String apiKey) async {
    calls.add('checkKey $apiKey');
    if (failure case final failure?) throw failure;
    return info ?? const KeyInfo(usageUsd: 0);
  }

  @override
  Future<List<AiModelInfo>> models() async {
    calls.add('models');
    if (failure case final failure?) throw failure;
    return list;
  }

  @override
  Future<String> exchangeCode(String code, String verifier) async {
    calls.add('exchange $code');
    return 'sk-or-v1-new';
  }
}

/// The model a [ScriptedGateway] sends to, with output-only prices (16,000 output tokens: 0.0016
/// USD).
const scriptedModel = AiModelInfo(
  id: 'meta/muse-ember-1.1',
  name: 'Muse Ember 1.1',
  takesImages: true,
  structuredOutputs: true,
  jsonMode: true,
  promptUsdPerToken: 0,
  completionUsdPerToken: 1e-7,
);

/// The real gateway (its order and its one send-check-repair loop, plan provider-port) with
/// consent, a key and [scriptedModel] (named [model]), on a [FakeProvider] that answers
/// [answers] in turn (a map is returned, anything else thrown); each send costs [costUsd].
/// [requests] are the requests as sent (the kid-safe preamble first), [estimated] the ones
/// estimated.
class ScriptedGateway implements AiGateway {
  ScriptedGateway(List<Object> answers,
      {double? costUsd = 0.002,
      String model = 'meta/muse-ember-1.1',
      AudienceSetting? audience,
      WordListSource? words})
      : provider = FakeProvider(costUsd: costUsd, list: [
          AiModelInfo(
            id: model,
            name: model,
            takesImages: true,
            structuredOutputs: true,
            jsonMode: true,
            promptUsdPerToken: scriptedModel.promptUsdPerToken,
            completionUsdPerToken: scriptedModel.completionUsdPerToken,
          ),
        ])
          ..script.addAll(answers) {
    _gateway = PolicyGateway(
      consent: const FixedConsent(true),
      keys: MemoryKeyStore('sk-or-v1-test'),
      models: FixedModels(model),
      provider: provider,
      audience: audience,
      words: words,
    );
  }

  final FakeProvider provider;
  late final PolicyGateway _gateway;
  final estimated = <AiRequest>[];

  /// The requests as the provider got them.
  List<AiRequest> get requests => provider.requests;

  @override
  Future<AiResult> complete(AiRequest request) => _gateway.complete(request);

  @override
  Future<CostEstimate?> estimate(AiRequest request) {
    estimated.add(request);
    return _gateway.estimate(request);
  }
}
