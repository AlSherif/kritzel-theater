// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';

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
      this.costUsd});

  KeyInfo? info;
  Object? failure;
  List<AiModelInfo> list;

  /// The JSON object [complete] answers with.
  Map<String, Object?> answer;

  /// The cost [complete] reports (null: none).
  double? costUsd;

  /// What [complete] alone throws (an answer the client rejects after it was paid for).
  Object? completeFailure;
  final calls = <String>[];

  /// The request [complete] got last, as the gateway passed it on.
  AiRequest? lastRequest;

  @override
  Future<AiResult> complete(
      {required String apiKey,
      required String model,
      required AiRequest request}) async {
    calls.add('complete $model');
    lastRequest = request;
    if (failure case final failure?) throw failure;
    if (completeFailure case final failure?) throw failure;
    return AiResult(
        json: answer,
        model: model,
        usage: AiUsage(inputTokens: 1, outputTokens: 1, costUsd: costUsd));
  }

  @override
  Future<KeyInfo> checkKey(String apiKey) async {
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
}
