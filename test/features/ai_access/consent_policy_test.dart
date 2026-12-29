// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/consent_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_provider_definition.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/consent.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/output_check.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/request_limits.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/metadata_jpeg.dart';
import 'support.dart';

/// The parent's consent and the request rules (ADR-0016 item 5, plan parent-consent): no
/// current consent, nothing leaves the device; with it, every request opens with the kid-safe
/// preamble, carries `data_collection: deny`, stays within the limits, and its answer passes the
/// output check.
void main() {
  const openRouter = openRouterOwnId;
  late List<http.Request> sent;
  late String answer;

  setUp(() {
    sent = [];
    answer = '{"figures": []}';
  });

  MockClient fakeOpenRouter() => MockClient((request) async {
        // The gateway reads the public model list for the output mode (plan provider-port);
        // only what carries data is recorded.
        if (request.url.path.endsWith('/models')) {
          return http.Response('{"data": []}', 200);
        }
        sent.add(request);
        return http.Response(
            jsonEncode({
              'model': 'google/gemini-3.1-flash-lite',
              'choices': [
                {
                  'message': {'role': 'assistant', 'content': answer}
                }
              ],
              'usage': {'prompt_tokens': 10, 'completion_tokens': 5},
            }),
            200,
            headers: {'content-type': 'application/json'});
      });

  PolicyGateway gatewayWith(ConsentStore consent) => PolicyGateway(
        consent: consent,
        keys: MemoryKeyStore('sk-or-v1-test'),
        models: const FixedModels('google/gemini-3.1-flash-lite'),
        provider: OpenAiCompatibleProvider(http: fakeOpenRouter()),
      );

  Future<void> storedConsent(
      {int version = consentVersion, String? provider}) async {
    SharedPreferences.setMockInitialValues({
      'ai_access.consent.version': version,
      'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
      'ai_access.consent.provider': provider ?? openRouter,
    });
  }

  group('without the current consent nothing is sent', () {
    for (final (name, setUpConsent) in [
      ('no consent', () async => SharedPreferences.setMockInitialValues({})),
      ('an older consent version', () => storedConsent(version: 0)),
      (
        'consent for another provider',
        () => storedConsent(provider: 'https://ai.example.org/v1')
      ),
    ]) {
      test(name, () async {
        await setUpConsent();
        final gateway = gatewayWith(ConsentStore(provider: openRouter));
        await expectLater(
            gateway.complete(visionRequest()), throwsA(isA<AiNoConsent>()));
        expect(await gateway.estimate(visionRequest()), isNull);
        expect(sent, isEmpty);
      });
    }

    test('a store that can\'t be read counts as no consent', () async {
      final store = ConsentStore(
          provider: openRouter, store: () async => throw StateError('broken'));
      expect(await store.hasCurrentConsent(), isFalse);
      expect(await store.currentConsent(), isNull);
    });
  });

  test(
      'with the current consent one request goes out: kid-safe preamble first, '
      'data_collection deny', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ConsentStore(
        provider: openRouter, now: () => DateTime.utc(2026, 12, 15, 9));
    final consent = await store.give();
    expect(consent.version, consentVersion);
    expect(consent.provider, openRouter);

    final result = await gatewayWith(store).complete(visionRequest());
    expect(result.json, {'figures': []});
    expect(sent, hasLength(1));
    final body = jsonDecode(sent.single.body) as Map<String, Object?>;
    final messages = body['messages']! as List;
    final system = messages.first as Map;
    expect(system['role'], 'system');
    expect(system['content'] as String, startsWith(kidSafePreamble));
    expect(system['content'] as String, endsWith('\n\nName the figures.'));
    expect(body['provider'],
        {'data_collection': 'deny', 'require_parameters': true});
  });

  test('withdrawing the consent refuses again; the key stays', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ConsentStore(provider: openRouter);
    await store.give();
    final keys = MemoryKeyStore('sk-or-v1-test');
    final gateway = PolicyGateway(
      consent: store,
      keys: keys,
      models: const FixedModels('m'),
      provider: OpenAiCompatibleProvider(http: fakeOpenRouter()),
    );
    await gateway.complete(visionRequest());
    await store.withdraw();
    await expectLater(
        gateway.complete(visionRequest()), throwsA(isA<AiNoConsent>()));
    expect(sent, hasLength(1));
    expect(keys.key, 'sk-or-v1-test');
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test('the consent survives a restart (the store is read anew)', () async {
    SharedPreferences.setMockInitialValues({});
    final givenAt = DateTime.utc(2026, 12, 15, 9, 30);
    await ConsentStore(provider: openRouter, now: () => givenAt).give();
    final prefs = await SharedPreferences.getInstance();
    final saved = {
      for (final key in prefs.getKeys()) key: prefs.get(key)!,
    };
    // A fresh start: new preferences with what was on disk, a new store.
    SharedPreferences.setMockInitialValues(saved);
    final again = await ConsentStore(provider: openRouter).currentConsent();
    expect(again, isNotNull);
    expect(again!.givenAt, givenAt);
    expect(again.version, consentVersion);
    // The same record doesn't count for another provider.
    expect(
        await ConsentStore(provider: 'https://ai.example.org/v1')
            .hasCurrentConsent(),
        isFalse);
  });

  group('limits are checked before anything is sent', () {
    final image = AiImage(Uint8List(16), 'image/jpeg');
    for (final (name, request) in [
      (
        'more than 4 images',
        visionRequest(parts: List.filled(maxImagesPerRequest + 1, image))
      ),
      (
        'an image over 2 MB',
        visionRequest(
            parts: [AiImage(Uint8List(maxImageBytes + 1), 'image/jpeg')])
      ),
      (
        'an image with EXIF (device model, GPS)',
        visionRequest(parts: [
          AiImage(bareJpegWithMetadata(withXmp: false), 'image/jpeg')
        ])
      ),
      (
        'an image with an XMP packet',
        visionRequest(parts: [
          AiImage(bareJpegWithMetadata(withExif: false), 'image/jpeg')
        ])
      ),
      (
        'more than 22,000 characters of text',
        visionRequest(
            instructions: 'x' * 10000,
            parts: [AiText('y' * (maxTextCharacters - 10000 + 1))])
      ),
    ]) {
      test(name, () async {
        SharedPreferences.setMockInitialValues({});
        final store = ConsentStore(provider: openRouter);
        await store.give();
        await expectLater(
            gatewayWith(store).complete(request), throwsArgumentError);
        await expectLater(
            gatewayWith(store).estimate(request), throwsArgumentError);
        expect(sent, isEmpty);
      });
    }

    test('exactly at the limits it passes', () {
      checkRequestLimits(visionRequest(
        instructions: 'x' * 10000,
        parts: [
          AiText('y' * (maxTextCharacters - 10000)),
          for (var i = 0; i < maxImagesPerRequest; i++)
            AiImage(Uint8List(maxImageBytes), 'image/png'),
        ],
      ));
    });
  });

  group('the output check', () {
    test('an answer that is not one JSON object is invalid', () {
      for (final answer in <Object?>[
        null,
        [1, 2],
        'text',
        42,
      ]) {
        expect(() => checkOutput(answer), throwsA(isA<AiInvalidOutput>()),
            reason: '$answer');
      }
    });

    test('an answer over 256 KiB is invalid; 100 KiB passes', () {
      final big = {
        'items': [for (var i = 0; i < 700; i++) 'z' * 400],
      };
      expect(utf8.encode(jsonEncode(big)).length, greaterThan(maxOutputBytes));
      expect(() => checkOutput(big), throwsA(isA<AiInvalidOutput>()));
      final long = {
        'items': [for (var i = 0; i < 256; i++) 'z' * 400],
      };
      expect(utf8.encode(jsonEncode(long)).length, greaterThan(100 * 1024));
      expect(checkOutput(long), long);
    });

    test('control characters go, newlines stay, also in nested values', () {
      final checked = checkOutput({
        'name': 'Dra\u0000gon\u0007\tking\r\nline two\u009b',
        'figures': [
          {'label': 'Kni\u001bght', 'facing': 'left', 'score': 0.5},
          true,
          null,
        ],
      });
      expect(checked['name'], 'Dragonking\nline two');
      expect(checked['figures'], [
        {'label': 'Knight', 'facing': 'left', 'score': 0.5},
        true,
        null,
      ]);
    });

    test(
        'a string over its field\'s stored limit fails the whole answer, '
        'nothing is cut (architecture review A3)', () {
      const limits = {'name': 1000};
      final ok = {
        'figures': [
          {'name': 'n' * 900},
        ],
      };
      expect(checkOutput(ok, fieldLimits: limits), ok);
      expect(checkOutput({'name': 'n' * 1000}, fieldLimits: limits),
          {'name': 'n' * 1000});
      expect(
          () => checkOutput({
                'figures': [
                  {'name': 'n' * 1001},
                ],
              }, fieldLimits: limits),
          throwsA(isA<AiInvalidOutput>()));
      // A field without a limit of its own may hold the default.
      expect(
          checkOutput({'summary': 's' * defaultFieldLimit},
              fieldLimits: limits),
          {'summary': 's' * defaultFieldLimit});
      expect(
          () => checkOutput({'summary': 's' * (defaultFieldLimit + 1)},
              fieldLimits: limits),
          throwsA(isA<AiInvalidOutput>()));
      // A list's strings count for the list's field.
      expect(
          () => checkOutput({
                'tags': {
                  'kind': ['k' * 31],
                },
              }, fieldLimits: {
                'kind': 30
              }),
          throwsA(isA<AiInvalidOutput>()));
      // Control characters are removed before counting.
      expect(cleanOutputString('${'a' * 10}\u0007\u0007', limit: 10), 'a' * 10);
    });

    test(
        'texts are counted in code points, as the stores cut them: an accent '
        'or a joined emoji counts per code point', () {
      // A family emoji: four people joined by zero-width joiners, 7 code points.
      const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}';
      expect(cleanOutputString(family, limit: 7), family);
      expect(() => cleanOutputString(family, limit: 6),
          throwsA(isA<AiInvalidOutput>()));
      const eAcute = 'e\u0301';
      expect(cleanOutputString(eAcute * 5, limit: 10), eAcute * 5);
      expect(() => cleanOutputString(eAcute * 5, limit: 9),
          throwsA(isA<AiInvalidOutput>()));
    });

    test('the kid-safe preamble keeps its rules', () {
      for (final rule in [
        'describe only what is drawn',
        'Write for a child and the grown-up beside them',
        'What stays out: gore, cruelty shown in detail, danger that is not '
            'resolved by the end, lasting terror, and a character humiliated '
            'for what they are',
        'Never include personal data',
        'Never guess or say who a real person is',
        'answer only in the requested format',
      ]) {
        expect(kidSafePreamble, contains(rule));
      }
    });

    test('the gateway cleans the answer and refuses a broken one', () async {
      SharedPreferences.setMockInitialValues({});
      final store = ConsentStore(provider: openRouter);
      await store.give();
      answer = jsonEncode({'title': 'The \u0007owl'});
      final result = await gatewayWith(store).complete(visionRequest());
      expect(result.json['title'], 'The owl');

      // A long text within the default passes whole (it used to fail over 500).
      answer = jsonEncode({'title': 'The owl ${'o' * 600}'});
      expect((await gatewayWith(store).complete(visionRequest())).json['title'],
          'The owl ${'o' * 600}');
      answer = jsonEncode({'title': 'o' * (defaultFieldLimit + 1)});
      await expectLater(gatewayWith(store).complete(visionRequest()),
          throwsA(isA<AiInvalidOutput>()));
      // The request's own limit for a field applies.
      answer = jsonEncode({'title': 'o' * 61});
      await expectLater(
          gatewayWith(store)
              .complete(visionRequest(fieldLimits: {'title': 60})),
          throwsA(isA<AiInvalidOutput>()));

      answer = jsonEncode({'big': 'b' * (maxOutputBytes + 1)});
      await expectLater(gatewayWith(store).complete(visionRequest()),
          throwsA(isA<AiInvalidOutput>()));
    });
  });

  test('the gateway passes the consumer request on with the preamble only',
      () async {
    final provider = FakeProvider();
    final gateway = PolicyGateway(
      consent: const FixedConsent(true),
      keys: MemoryKeyStore('sk'),
      models: const FixedModels('m'),
      provider: provider,
    );
    final request = visionRequest(maxOutputTokens: 321);
    await gateway.complete(request);
    final passed = provider.lastRequest!;
    expect(passed.instructions,
        AudienceRules.child.systemMessage(request.instructions));
    expect(passed.parts, same(request.parts));
    expect(passed.schemaName, request.schemaName);
    expect(passed.jsonSchema, same(request.jsonSchema));
    expect(passed.maxOutputTokens, 321);
    expect(passed.fieldLimits, same(request.fieldLimits));
    expect(passed.slot, AiModelSlot.vision);
  });
}
