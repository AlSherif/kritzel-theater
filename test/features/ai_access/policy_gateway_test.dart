// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';

import 'support.dart';

final class _BrokenModels implements ModelChoice {
  const _BrokenModels();

  @override
  Future<String> modelFor(AiModelSlot slot) async =>
      throw StateError('No default model');
}

/// The gate's policy (ADR-0016): no consent, no request; no key, not connected; the model of the
/// slot.
void main() {
  const gemini = AiModelInfo(
    id: 'google/gemini-3.1-flash-lite',
    name: 'Gemini',
    takesImages: true,
    structuredOutputs: true,
    promptUsdPerToken: 0.00000025,
    completionUsdPerToken: 0.0000015,
  );

  PolicyGateway gateway(
          {required bool consent,
          String? key = 'sk-test',
          FakeProvider? provider,
          MemoryKeyStore? keys}) =>
      PolicyGateway(
        consent: FixedConsent(consent),
        keys: keys ?? MemoryKeyStore(key),
        models: const FixedModels('google/gemini-3.1-flash-lite'),
        provider: provider ?? FakeProvider(),
      );

  test('without consent it fails before reading the key or calling anything',
      () async {
    var httpCalls = 0;
    final keys = MemoryKeyStore('sk-test');
    final noConsent = PolicyGateway(
      consent: const FixedConsent(false),
      keys: keys,
      models: const FixedModels('m'),
      provider: OpenAiCompatibleProvider(http: MockClient((_) async {
        httpCalls++;
        return http.Response('{}', 200);
      })),
    );
    await expectLater(
        noConsent.complete(visionRequest()), throwsA(isA<AiNoConsent>()));
    expect(await noConsent.estimate(visionRequest()), isNull);
    expect(httpCalls, 0);
    expect(keys.reads, 0);
  });

  test('without a key it is not connected', () async {
    final provider = FakeProvider();
    await expectLater(
        gateway(consent: true, key: null, provider: provider)
            .complete(visionRequest()),
        throwsA(isA<AiNotConnected>()));
    expect(provider.calls, isEmpty);
  });

  test('with consent and a key it sends with the model of the slot', () async {
    final provider = FakeProvider();
    final result = await gateway(consent: true, provider: provider)
        .complete(visionRequest());
    // The model list first, for the output mode (plan provider-port), then one send.
    expect(provider.calls, ['models', 'complete google/gemini-3.1-flash-lite']);
    expect(result.model, 'google/gemini-3.1-flash-lite');
  });

  test('provider failures pass through unchanged (no retry)', () async {
    final provider = FakeProvider(failure: const AiRateLimited());
    await expectLater(
        gateway(consent: true, provider: provider).complete(visionRequest()),
        throwsA(isA<AiRateLimited>()));
    expect(provider.calls.where((c) => c.startsWith('complete')), hasLength(1));
  });

  test('estimate uses the prices of the slot model', () async {
    final provider = FakeProvider(list: [gemini]);
    final estimate = await gateway(consent: true, provider: provider)
        .estimate(visionRequest(maxOutputTokens: 1000));
    // The estimate counts what is sent: the kid-safe preamble too.
    final expected = estimateCost(
        visionRequest(
            maxOutputTokens: 1000,
            instructions:
                AudienceRules.child.systemMessage('Name the figures.')),
        gemini);
    expect(estimate!.minUsd, expected.minUsd);
    expect(estimate.maxUsd, expected.maxUsd);
    // Unknown model, offline or not connected: no estimate.
    expect(
        await gateway(consent: true, provider: FakeProvider())
            .estimate(visionRequest()),
        isNull);
    expect(
        await gateway(
                consent: true,
                provider: FakeProvider(failure: const AiOffline()))
            .estimate(visionRequest()),
        isNull);
    expect(await gateway(consent: true, key: null).estimate(visionRequest()),
        isNull);
    // A defaults file without the slot: no estimate rather than an error.
    expect(
        await PolicyGateway(
          consent: const FixedConsent(true),
          keys: MemoryKeyStore('sk'),
          models: const _BrokenModels(),
          provider: FakeProvider(list: [gemini]),
        ).estimate(visionRequest()),
        isNull);
  });
}
