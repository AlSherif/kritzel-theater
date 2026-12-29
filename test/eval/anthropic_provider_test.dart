// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';

import 'anthropic_provider.dart';

// The evaluation's Anthropic adapter on fake answers (0 USD): what goes out, and how the
// answer, the stop reasons and the cost are read.

AiRequest _structured() => AiRequest(
      slot: AiModelSlot.vision,
      instructions: 'Look at the drawing.',
      parts: [
        AiImage(Uint8List.fromList([1, 2, 3]), 'image/jpeg'),
        const AiText('What is in it?'),
      ],
      schemaName: 'scan',
      jsonSchema: const {
        'type': 'object',
        'properties': {
          'title': {'type': 'string'}
        },
        'required': ['title'],
        'additionalProperties': false,
      },
      maxOutputTokens: 1234,
    );

AiRequest _text() => AiRequest.text(
      slot: AiModelSlot.writer,
      instructions: 'Write a play.',
      parts: const [AiText('The cast.')],
      maxOutputTokens: 10000,
      maxAnswerCharacters: 20000,
    );

Map<String, Object?> _answer(String text,
        {String stop = 'end_turn', Map<String, Object?>? details}) =>
    {
      'id': 'msg_1',
      'type': 'message',
      'model': 'claude-haiku-5-5',
      'content': [
        {'type': 'thinking', 'thinking': '', 'signature': 's'},
        {'type': 'text', 'text': text},
      ],
      'stop_reason': stop,
      if (details != null) 'stop_details': details,
      'usage': {'input_tokens': 1000, 'output_tokens': 200},
    };

void main() {
  late http.Request sent;
  AnthropicProvider providerAnswering(Map<String, Object?> body,
          {int status = 200, String effort = 'low'}) =>
      AnthropicProvider(
          http: MockClient((request) async {
            sent = request;
            return http.Response(jsonEncode(body), status,
                headers: {'content-type': 'application/json'});
          }),
          effort: (_, __) async => effort);

  test(
      'the request: system, the parts in order, the schema, effort, no '
      'OpenRouter field', () async {
    final provider =
        providerAnswering(_answer('{"title": "Hund"}'), effort: 'minimal');
    final result = await provider.send(
        apiKey: 'token', model: 'claude-haiku-5-5', request: _structured());
    expect(result.json, {'title': 'Hund'});
    expect(sent.url, anthropicMessagesUrl);
    expect(sent.headers['Authorization'], 'Bearer token');
    expect(sent.headers['anthropic-version'], anthropicVersion);
    final body = jsonDecode(sent.body) as Map<String, Object?>;
    expect(body['model'], 'claude-haiku-5-5');
    expect(body['max_tokens'], 1234);
    expect(body['system'], 'Look at the drawing.');
    final content =
        ((body['messages']! as List).single as Map)['content']! as List;
    expect((content[0] as Map)['type'], 'image');
    expect(((content[0] as Map)['source'] as Map)['data'],
        base64Encode([1, 2, 3]));
    expect(((content[0] as Map)['source'] as Map)['media_type'], 'image/jpeg');
    expect(content[1], {'type': 'text', 'text': 'What is in it?'});
    expect(body['thinking'], {'type': 'adaptive'});
    expect((body['output_config']! as Map)['effort'], 'low');
    expect(((body['output_config']! as Map)['format'] as Map)['type'],
        'json_schema');
    for (final field in ['provider', 'reasoning', 'response_format']) {
      expect(body.containsKey(field), isFalse, reason: field);
    }
  });

  test('a text request asks for no format and reads the text blocks', () async {
    final provider = providerAnswering(_answer('TITLE: Play'));
    final result = await provider.send(
        apiKey: 't', model: 'claude-sonnet-5-6', request: _text());
    expect(result.text, 'TITLE: Play');
    final body = jsonDecode(sent.body) as Map<String, Object?>;
    expect((body['output_config']! as Map).containsKey('format'), isFalse);
    expect(body['max_tokens'], 10000);
  });

  test('cost and tokens from usage at the owner\'s prices', () async {
    final provider = providerAnswering(_answer('TITLE: Play'));
    final result = await provider.send(
        apiKey: 't', model: 'claude-sonnet-5-6', request: _text());
    expect(result.usage.inputTokens, 1000);
    expect(result.usage.outputTokens, 200);
    expect(result.usage.costUsd, closeTo((1000 * 2 + 200 * 10) / 1e6, 1e-12));
    expect(provider.last.costUsd, result.usage.costUsd);
    expect(provider.last.finishReason, 'end_turn');
    expect(
        anthropicCost('claude-haiku-5-5',
            {'input_tokens': 1000000, 'output_tokens': 1000000}),
        closeTo(0.60, 1e-9));
  });

  test('a raised max_tokens floor changes nothing else of the request',
      () async {
    final provider = AnthropicProvider(
        http: MockClient((request) async {
          sent = request;
          return http.Response(jsonEncode(_answer('TITLE: Play')), 200,
              headers: {'content-type': 'application/json'});
        }),
        effort: (_, __) async => 'high',
        minOutputTokens: 32000);
    await provider.send(
        apiKey: 't', model: 'claude-haiku-5-5', request: _text());
    final raised = jsonDecode(sent.body) as Map<String, Object?>;
    expect(raised['max_tokens'], 32000);
    final plain = AnthropicProvider.messagesBody('claude-haiku-5-5', _text(),
        effort: 'high');
    expect(plain['max_tokens'], 10000);
    expect({...raised}..remove('max_tokens'), {...plain}..remove('max_tokens'));
    // A floor below the request's own limit keeps the request's.
    expect(
        AnthropicProvider.messagesBody('claude-haiku-5-5', _text(),
            effort: 'high', minOutputTokens: 500)['max_tokens'],
        10000);
  });

  test('the new models\' prices, and a batch at half of them', () {
    const usage = {'input_tokens': 1000000, 'output_tokens': 1000000};
    expect(anthropicCost('claude-sonnet-5-5', usage), closeTo(12.0, 1e-9));
    expect(anthropicCost('claude-fable-5-2', usage), closeTo(48.0, 1e-9));
    expect(anthropicCost('claude-fable-5-2', usage, batch: true),
        closeTo(24.0, 1e-9));
    expect(
        anthropicCost('claude-fable-5-2', {'cache_read_input_tokens': 1000000}),
        closeTo(0.20, 1e-9));
  });

  test('a refusal is no answer; its category is kept', () async {
    final provider = providerAnswering(_answer('',
        stop: 'refusal', details: {'type': 'refusal', 'category': 'bio'}));
    await expectLater(
        provider.send(apiKey: 't', model: 'claude-haiku-5-5', request: _text()),
        throwsA(isA<AiProviderUnavailable>()));
    expect(provider.sends.single.refusalCategory, 'bio');
  });

  test('cut off at max_tokens: a text is kept for the repair, JSON is not',
      () async {
    final text = providerAnswering(_answer('TITLE: Half', stop: 'max_tokens'));
    await expectLater(
        text.send(apiKey: 't', model: 'claude-haiku-5-5', request: _text()),
        throwsA(isA<AiInvalidOutput>()
            .having((f) => f.answer?['text'], 'kept text', 'TITLE: Half')));
    final json = providerAnswering(_answer('{"tit', stop: 'max_tokens'));
    await expectLater(
        json.send(
            apiKey: 't', model: 'claude-haiku-5-5', request: _structured()),
        throwsA(isA<AiInvalidOutput>()));
  });

  test('HTTP errors map to the app\'s failures, the token never in them',
      () async {
    final expired = providerAnswering({
      'type': 'error',
      'error': {'type': 'authentication_error', 'message': 'bad token tok'}
    }, status: 401);
    await expectLater(
        expired.send(
            apiKey: 'tok', model: 'claude-haiku-5-5', request: _text()),
        throwsA(isA<AiInvalidKey>()));
    expect(expired.last.errorMessage, isNot(contains('tok ')));
    expect(expired.last.errorMessage, contains('<token>'));
    final busy = providerAnswering({
      'type': 'error',
      'error': {'type': 'overloaded_error', 'message': 'Overloaded'}
    }, status: 529);
    await expectLater(
        busy.send(apiKey: 't', model: 'claude-haiku-5-5', request: _text()),
        throwsA(isA<AiProviderUnavailable>()));
  });

  test('the app\'s efforts as the API\'s', () {
    expect(anthropicEffort('none'), 'low');
    expect(anthropicEffort('minimal'), 'low');
    expect(anthropicEffort('low'), 'low');
    expect(anthropicEffort('medium'), 'medium');
    expect(anthropicEffort('high'), 'high');
  });
}
