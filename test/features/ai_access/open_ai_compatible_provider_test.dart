// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_provider_definition.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';

import 'support.dart';

/// Contract tests of the hand-written OpenRouter client against recorded responses
/// (`test/fixtures/openrouter/`, ADR-0005, ADR-0016); no network.
void main() {
  late List<http.Request> sent;

  OpenAiCompatibleProvider clientAnswering(int status, String body,
      {Uri? baseUrl}) {
    sent = [];
    return OpenAiCompatibleProvider(
      definition: baseUrl == null ? null : _plainEndpoint(baseUrl),
      http: MockClient((request) async {
        sent.add(request);
        return http.Response(body, status,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    );
  }

  Future<Object?> completeError(OpenAiCompatibleProvider client) async {
    try {
      await client.send(
          apiKey: 'sk-test', model: 'm', request: visionRequest());
    } on Object catch (error) {
      return error;
    }
    return null;
  }

  group('chat completion', () {
    test('sends the request with the strict schema and data_collection deny',
        () async {
      final client = clientAnswering(200, fixture('chat_completion.json'));
      await client.send(
          apiKey: 'sk-test',
          model: 'google/gemini-3.1-flash-lite',
          request: visionRequest(maxOutputTokens: 321));

      expect(sent, hasLength(1));
      final request = sent.single;
      expect(request.method, 'POST');
      expect(request.url.toString(),
          'https://openrouter.ai/api/v1/chat/completions');
      expect(request.headers['Authorization'], 'Bearer sk-test');
      final body = jsonDecode(request.body) as Map<String, Object?>;
      expect(body['model'], 'google/gemini-3.1-flash-lite');
      expect(body['max_tokens'], 321);
      expect(body['provider'],
          {'data_collection': 'deny', 'require_parameters': true});
      expect(body['response_format'], {
        'type': 'json_schema',
        'json_schema': {
          'name': 'figure_names',
          'strict': true,
          'schema': visionRequest().jsonSchema,
        },
      });
      expect(body['messages'], [
        {'role': 'system', 'content': 'Name the figures.'},
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': 'Boxes 1 and 2.'},
            {
              'type': 'image_url',
              'image_url': {'url': 'data:image/jpeg;base64,AQIDBA=='},
            },
          ],
        },
      ]);
      expect(body.keys.toSet(), {
        'model',
        'messages',
        'response_format',
        'max_tokens',
        'provider',
      });
    });

    test('sends the reasoning effort set for the model and slot, else none',
        () async {
      final asked = <(AiModelSlot, String)>[];
      sent = [];
      final client = OpenAiCompatibleProvider(
        http: MockClient((request) async {
          sent.add(request);
          return http.Response(fixture('chat_completion.json'), 200,
              headers: {'content-type': 'application/json; charset=utf-8'});
        }),
        reasoningEffort: (slot, model) async {
          asked.add((slot, model));
          return model == 'tuned/model' ? 'low' : null;
        },
      );
      for (final model in ['tuned/model', 'other/model']) {
        await client.send(
            apiKey: 'sk-test', model: model, request: visionRequest());
      }
      expect(asked, [
        (AiModelSlot.vision, 'tuned/model'),
        (AiModelSlot.vision, 'other/model'),
      ]);
      final bodies = [
        for (final request in sent)
          jsonDecode(request.body) as Map<String, Object?>
      ];
      expect(bodies.first['reasoning'], {'effort': 'low'});
      expect(bodies.last.containsKey('reasoning'), isFalse);
      // Another OpenAI-compatible endpoint gets no OpenRouter-only field.
      final other = OpenAiCompatibleProvider(
          http: MockClient((_) async => http.Response('', 500)),
          definition: _plainEndpoint(Uri.parse('https://example.org/v1')));
      expect(
          other
              .chatBody('m', visionRequest(), effort: 'low')
              .containsKey('reasoning'),
          isFalse);
    });

    test('a text request: no response format, data_collection deny, the text',
        () async {
      final client = clientAnswering(200, fixture('chat_completion_text.json'));
      final result = await client.send(
          apiKey: 'sk-test',
          model: 'google/gemini-3.8-flash',
          request: AiRequest.text(
            slot: AiModelSlot.writer,
            instructions: 'Write the play.',
            parts: const [AiText('A dragon.')],
            maxOutputTokens: 4000,
            maxAnswerCharacters: 12000,
          ));
      final body = jsonDecode(sent.single.body) as Map<String, Object?>;
      expect(
          body.keys.toSet(), {'model', 'messages', 'max_tokens', 'provider'});
      expect(body['provider'],
          {'data_collection': 'deny', 'require_parameters': true});
      expect(body['max_tokens'], 4000);
      expect(result.kind, AiAnswerKind.text);
      expect(
          result.text,
          'TITLE: The Dragon Who Lost His Roar\n\n'
          'NARRATOR: The dragon opened his mouth.\n'
          'DRAGON: (whispers) Squeak.');
      expect(result.json, {'text': result.text});
      expect(result.usage.inputTokens, 1926);
      expect(result.usage.outputTokens, 960);
      expect(result.usage.costUsd, closeTo(0.0055, 1e-12));
    });

    test('a text cut off at the token cap is invalid output, the text kept',
        () async {
      final cut = jsonEncode({
        'model': 'm',
        'choices': [
          {
            'finish_reason': 'length',
            'message': {'role': 'assistant', 'content': 'TITLE: Half a pl'},
          },
        ],
      });
      final client = clientAnswering(200, cut);
      await expectLater(
          client.send(
              apiKey: 'sk-test',
              model: 'm',
              request: AiRequest.text(
                  slot: AiModelSlot.writer,
                  instructions: 'x',
                  parts: const [],
                  maxOutputTokens: 10,
                  maxAnswerCharacters: 100)),
          throwsA(isA<AiInvalidOutput>().having((f) => f.answer, 'answer', {
            'text': 'TITLE: Half a pl'
          }).having((f) => f.problems.single, 'problem', contains('cut off'))));
    });

    test('parses the answer, the model and the usage with its cost', () async {
      final client = clientAnswering(200, fixture('chat_completion.json'));
      final result = await client.send(
          apiKey: 'sk-test', model: 'asked/model', request: visionRequest());
      expect(result.json, {
        'figures': [
          {'box': 1, 'name': 'Dragon'},
          {'box': 2, 'name': 'Tree'},
        ],
      });
      expect(result.model, 'google/gemini-3.1-flash-lite');
      expect(result.usage.inputTokens, 1312);
      expect(result.usage.outputTokens, 41);
      expect(result.usage.costUsd, closeTo(0.0003895, 1e-12));
    });

    test('another base URL gets no OpenRouter-only provider field', () async {
      final client = clientAnswering(200, fixture('chat_completion.json'),
          baseUrl: Uri.parse('http://192.168.1.5:8080/v1/'));
      final result = await client.send(
          apiKey: 'local', model: 'llava', request: visionRequest());
      expect(sent.single.url.toString(),
          'http://192.168.1.5:8080/v1/chat/completions');
      final body = jsonDecode(sent.single.body) as Map<String, Object?>;
      expect(body.containsKey('provider'), isFalse);
      expect(body['response_format'], isNotNull);
      expect(result.json, isNotEmpty);
    });

    test('maps every HTTP error to a typed failure', () async {
      final cases = {
        'error_401.json': 401,
        'error_402.json': 402,
        'error_403.json': 403,
        'error_429.json': 429,
        'error_503.json': 503,
        'error_400_unsupported.json': 400,
        'error_404_no_endpoints.json': 404,
      };
      // A withdrawn free variant (meta/muse-ember-1.1:free, 2026-12-16): another model is needed.
      expect(
          await completeError(
              clientAnswering(404, fixture('error_404_free_withdrawn.json'))),
          isA<AiModelUnsupported>());
      final expected = {
        401: isA<AiInvalidKey>(),
        402: isA<AiNoCredit>(),
        403: isA<AiNoCredit>(),
        429: isA<AiRateLimited>(),
        503: isA<AiProviderUnavailable>(),
        400: isA<AiModelUnsupported>(),
        404: isA<AiModelUnsupported>(),
      };
      for (final MapEntry(key: file, value: status) in cases.entries) {
        final error =
            await completeError(clientAnswering(status, fixture(file)));
        expect(error, expected[status], reason: file);
      }
      // A 403 is a key problem unless it names the limit or a moderation flag.
      expect(
          await completeError(clientAnswering(
              403, '{"error":{"code":403,"message":"Key is disabled"}}')),
          isA<AiInvalidKey>());
      expect(
          await completeError(clientAnswering(403,
              '{"error":{"code":403,"message":"Input was flagged by moderation"}}')),
          isA<AiProviderUnavailable>());
      // A provider's own content filter inside a 200 answer (Alibaba, 2026-12-15).
      expect(
          await completeError(clientAnswering(
              200,
              jsonEncode({
                'choices': [
                  {
                    'finish_reason': 'error',
                    'error': {
                      'code': 403,
                      'message':
                          'Output data may contain inappropriate content.'
                    },
                  }
                ],
              }))),
          isA<AiProviderUnavailable>());
      // Other errors without a hint at the model, and a 5xx with an HTML body.
      expect(
          await completeError(clientAnswering(
              400, '{"error":{"code":400,"message":"Bad JSON"}}')),
          isA<AiProviderUnavailable>());
      expect(
          await completeError(clientAnswering(502, '<html>Bad gateway</html>')),
          isA<AiProviderUnavailable>());
      expect(await completeError(clientAnswering(408, '')),
          isA<AiProviderUnavailable>());
    });

    test('an error inside a 200 answer is a failure, not a result', () async {
      expect(
          await completeError(
              clientAnswering(200, fixture('chat_completion_error_200.json'))),
          isA<AiProviderUnavailable>());
    });

    test('content that is not a JSON object is invalid output', () async {
      String answer(Object? content) => jsonEncode({
            'model': 'm',
            'choices': [
              {
                'finish_reason': 'stop',
                'message': {'role': 'assistant', 'content': content},
              },
            ],
          });
      for (final content in ['{"figures": [', '[1, 2]', '', null]) {
        expect(await completeError(clientAnswering(200, answer(content))),
            isA<AiInvalidOutput>(),
            reason: '$content');
      }
      expect(await completeError(clientAnswering(200, '{"choices": []}')),
          isA<AiInvalidOutput>());
    });

    test('an answer cut off at the token cap is invalid output, even as JSON',
        () async {
      final cut = jsonEncode({
        'model': 'm',
        'choices': [
          {
            'finish_reason': 'length',
            'message': {'role': 'assistant', 'content': '{"figures": []}'},
          },
        ],
      });
      expect(await completeError(clientAnswering(200, cut)),
          isA<AiInvalidOutput>());
    });

    test('network trouble is offline, a timeout is the provider', () async {
      Future<Object?> failing(Object error) => completeError(
          OpenAiCompatibleProvider(http: MockClient((_) async => throw error)));
      expect(
          await failing(const SocketException('no route')), isA<AiOffline>());
      expect(await failing(http.ClientException('closed')), isA<AiOffline>());
      final slow = OpenAiCompatibleProvider(
        completionTimeout: const Duration(milliseconds: 10),
        http: MockClient((_) => Completer<http.Response>().future),
      );
      expect(await completeError(slow), isA<AiProviderUnavailable>());
    });
  });

  group('key, models and code exchange', () {
    test('the key check reads label, limit and usage', () async {
      final client = clientAnswering(200, fixture('key.json'));
      final info = await client.keyStatus('sk-test');
      expect(sent.single.method, 'GET');
      expect(sent.single.url.toString(), 'https://openrouter.ai/api/v1/key');
      expect(sent.single.headers['Authorization'], 'Bearer sk-test');
      expect(info.label, 'Kritzel-Theater');
      expect(info.limitUsd, 5);
      expect(info.usageUsd, 0.75);
      expect(info.remainingUsd, 4.25);
      expect(
          await (() async {
            try {
              await clientAnswering(401, fixture('error_401.json'))
                  .keyStatus('x');
            } on Object catch (error) {
              return error;
            }
          })(),
          isA<AiInvalidKey>());
    });

    test('the model list keeps the prices and what each model takes', () async {
      final client = clientAnswering(200, fixture('models.json'));
      final models = await client.models();
      expect(sent.single.url.toString(), 'https://openrouter.ai/api/v1/models');
      expect(sent.single.headers.containsKey('Authorization'), isFalse);
      // The router with variable prices (-1) is left out.
      expect(models.map((model) => model.id), [
        'google/gemini-3.1-flash-lite',
        'qwen/qwen3-vl-8b-instruct',
        'amazon/ergo-1.0',
        'google/gemini-nano-banana-3',
      ]);
      final vision =
          models.where((model) => model.fits(AiModelSlot.vision)).toList();
      expect(vision.map((model) => model.id),
          ['google/gemini-3.1-flash-lite', 'qwen/qwen3-vl-8b-instruct']);
      expect(vision.first.promptUsdPerToken, 0.00000025);
      expect(vision.first.completionUsdPerToken, 0.0000015);
      expect(vision.first.imageUsdPerImage, 0.00000025);
      expect(vision.last.imageUsdPerImage, isNull);
    });

    test('the code exchange posts code and verifier and returns the key',
        () async {
      final client = clientAnswering(200, fixture('auth_keys.json'));
      final key = await client.exchangeCode('the-code', 'the-verifier');
      expect(key, 'sk-or-v1-placeholder-from-exchange');
      expect(
          sent.single.url.toString(), 'https://openrouter.ai/api/v1/auth/keys');
      expect(sent.single.headers.containsKey('Authorization'), isFalse);
      expect(jsonDecode(sent.single.body), {
        'code': 'the-code',
        'code_verifier': 'the-verifier',
        'code_challenge_method': 'S256',
      });
    });

    test('a refused exchange (400, 403, 405) is a rejected login', () async {
      for (final status in [400, 403, 405]) {
        Object? error;
        try {
          await clientAnswering(status,
                  '{"error":{"code":$status,"message":"Invalid code or code_verifier"}}')
              .exchangeCode('c', 'v');
        } on Object catch (caught) {
          error = caught;
        }
        expect(error, isA<AiInvalidKey>(), reason: '$status');
      }
    });
  });

  group('rate limits', () {
    final now = DateTime.utc(2026, 12, 16, 15, 30);

    /// A client whose chat request answers 429 with [body] and [headers]; `GET /key` answers
    /// [key] (or 500); records the paths asked.
    OpenAiCompatibleProvider limited(String body,
        {Map<String, String> headers = const {}, Object? key}) {
      sent = [];
      return OpenAiCompatibleProvider(
        clock: () => now,
        http: MockClient((request) async {
          sent.add(request);
          if (request.url.path.endsWith('/key')) {
            return key == null
                ? http.Response('', 500)
                : http.Response(jsonEncode(key), 200);
          }
          return http.Response(body, 429, headers: headers);
        }),
      );
    }

    Future<AiRateLimited> rateLimit(OpenAiCompatibleProvider client,
        {String model = 'meta/muse-ember-1.1:free'}) async {
      try {
        await client.send(
            apiKey: 'sk-test', model: model, request: visionRequest());
      } on AiRateLimited catch (failure) {
        return failure;
      }
      fail('no rate limit');
    }

    test('the per-minute limit is a short wait', () async {
      final failure =
          await rateLimit(limited(fixture('error_429.json'), headers: {
        'X-RateLimit-Limit': '20',
        'X-RateLimit-Remaining': '0',
        'X-RateLimit-Reset':
            '${now.add(const Duration(seconds: 40)).millisecondsSinceEpoch}',
      }, key: {
        'data': {
          'free_model_daily_requests': {
            'used': 3,
            'limit': 50,
            'remaining': 47
          },
        },
      }));
      expect(failure.dailyLimitResetsAt, isNull);
      // OpenRouter's own per-minute limit, not the model's provider.
      expect(failure.freeModelBusy, isFalse);
    });

    test('the daily limit from the headers, with its reset time', () async {
      final reset = DateTime.utc(2026, 12, 17);
      final failure =
          await rateLimit(limited(fixture('error_429.json'), headers: {
        'x-ratelimit-limit': '50',
        'x-ratelimit-remaining': '0',
        'x-ratelimit-reset': '${reset.millisecondsSinceEpoch}',
      }));
      expect(failure.dailyLimitResetsAt, reset);
      expect(sent.where((r) => r.url.path.endsWith('/key')), isEmpty);
    });

    test('the daily limit from the headers in the error metadata', () async {
      final reset = DateTime.utc(2026, 12, 17);
      final failure = await rateLimit(limited(jsonEncode({
        'error': {
          'code': 429,
          'message': 'Rate limit exceeded',
          'metadata': {
            'headers': {
              'X-RateLimit-Limit': '1000',
              'X-RateLimit-Remaining': '0',
              'X-RateLimit-Reset': '${reset.millisecondsSinceEpoch}',
            },
          },
        },
      })));
      expect(failure.dailyLimitResetsAt, reset);
    });

    test('the daily limit named in the message resets at 00:00 UTC', () async {
      final failure = await rateLimit(limited(jsonEncode({
        'error': {
          'code': 429,
          'message': 'Rate limit exceeded: free-models-per-day',
        },
      })));
      expect(failure.dailyLimitResetsAt, DateTime.utc(2026, 12, 17));
    });

    test(
        'a free model\'s bare 429 asks the key for its free requests of the '
        'day', () async {
      final used = await rateLimit(limited(fixture('error_429.json'), key: {
        'data': {
          'free_model_daily_requests': {
            'used': 50,
            'limit': 50,
            'remaining': 0
          },
        },
      }));
      expect(used.dailyLimitResetsAt, DateTime.utc(2026, 12, 17));
      expect(sent.last.url.path, '/api/v1/key');

      final left = await rateLimit(limited(fixture('error_429.json'), key: {
        'data': {
          'free_model_daily_requests': {
            'used': 10,
            'limit': 50,
            'remaining': 40
          },
        },
      }));
      // Free requests left: the free model's provider is busy (plan provider-port, Decision 5).
      expect(left.dailyLimitResetsAt, isNull);
      expect(left.freeModelBusy, isTrue);

      // The key can't be read: busy, too.
      final unknown = await rateLimit(limited(fixture('error_429.json')));
      expect(unknown.dailyLimitResetsAt, isNull);
      expect(unknown.freeModelBusy, isTrue);
    });

    test('a free model\'s 429 inside a 200 answer is the busy provider',
        () async {
      sent = [];
      final client = OpenAiCompatibleProvider(
        http: MockClient((request) async {
          sent.add(request);
          if (request.url.path.endsWith('/key')) {
            return http.Response('', 500);
          }
          return http.Response(
              jsonEncode({
                'error': {'code': 429, 'message': 'Provider returned error'},
              }),
              200);
        }),
      );
      final failure = await rateLimit(client);
      expect(failure.freeModelBusy, isTrue);
      expect(failure.dailyLimitResetsAt, isNull);
    });

    test(
        'a paid model\'s 429 is a short-term limit, also with daily headers or '
        'message, and never asks the key', () async {
      final failure = await rateLimit(limited(fixture('error_429.json')),
          model: 'anthropic/claude-haiku-5.5');
      expect(failure.dailyLimitResetsAt, isNull);
      expect(failure.freeModelBusy, isFalse);
      expect(sent, hasLength(1));
      // An upstream provider's own daily quota is not the free models' limit.
      final upstream = await rateLimit(
          limited(
              jsonEncode({
                'error': {'code': 429, 'message': 'Quota exceeded per day'},
              }),
              headers: {
                'X-RateLimit-Limit': '1000',
                'X-RateLimit-Remaining': '0',
                'X-RateLimit-Reset':
                    '${DateTime.utc(2026, 12, 17).millisecondsSinceEpoch}',
              }),
          model: 'google/gemini-3.8-flash');
      expect(upstream.dailyLimitResetsAt, isNull);
      expect(sent, hasLength(1));
    });
  });
}

/// An OpenAI-compatible endpoint at [baseUrl] without OpenRouter's fields.
AiProviderDefinition _plainEndpoint(Uri baseUrl) => AiProviderDefinition(
    id: 'own-endpoint',
    kind: openAiCompatibleKind,
    baseUrl: baseUrl,
    keyEntry: 'ai_access.own_key');
