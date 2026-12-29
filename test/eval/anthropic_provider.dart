// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_provider_definition.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';

import 'ai_scan_eval.dart' show CallRecord, RecordingProvider;

// The Anthropic Messages API behind the app's provider port, for the evaluations only (never
// shipped; the app sends through `ai_access` to OpenRouter or Kritzel AI). It sends the request
// the app's gateway hands on (its preamble, its limits, its checks) as Anthropic's Messages API
// takes it: the instructions as `system`, the parts in their order as one user turn (an image
// as a base64 image block), the answer's schema as `output_config.format` and the request's
// own `max_tokens`. No OpenRouter field goes out. The token is a short-lived OAuth access token
// (`ant auth print-credentials --access-token`), handed in by the caller and never written to a
// file, a report or a log.

/// The Messages API's endpoint.
final anthropicMessagesUrl = Uri.parse('https://api.anthropic.com/v1/messages');

/// The token counter (free), for the image tokens of a scan.
final anthropicCountUrl =
    Uri.parse('https://api.anthropic.com/v1/messages/count_tokens');

/// The API version the requests name.
const anthropicVersion = '2026-10-21';

/// One model's prices in USD per million tokens (the owner's numbers of 2026-12-29; cache
/// reads and writes at the usual 0.1 and 1.25 times the input price, used only if a response
/// reports them).
typedef AnthropicPrice = ({
  double input,
  double output,
  double cacheRead,
  double cacheWrite
});

/// The models the evaluation may send to, with their prices. Haiku's prices hold for prompts up
/// to 100K tokens, which every request here stays far below.
const anthropicPrices = <String, AnthropicPrice>{
  'claude-haiku-5-5': (
    input: 0.10,
    output: 0.50,
    cacheRead: 0.01,
    cacheWrite: 0.125
  ),
  'claude-sonnet-5-6': (
    input: 2.0,
    output: 10.0,
    cacheRead: 0.20,
    cacheWrite: 2.5
  ),
  // Sonnet 5.5: the same prices as 5.6, its cache reads at 0.10.
  'claude-sonnet-5-5': (
    input: 2.0,
    output: 10.0,
    cacheRead: 0.10,
    cacheWrite: 2.5
  ),
  // Fable 5.2, the judge (plan claude-judges): cache reads at 0.025 times the input price.
  'claude-fable-5-2': (
    input: 8.0,
    output: 40.0,
    cacheRead: 0.20,
    cacheWrite: 10.0
  ),
};

/// The share of the list price a Message Batches request is billed at (50 % off every
/// token, cache reads and writes included).
const anthropicBatchShare = 0.5;

/// What [usage] (a response's `usage`) cost on [model]; null for a model without a price. A
/// [batch] request is billed at [anthropicBatchShare] of it.
double? anthropicCost(String model, Map<String, Object?> usage,
    {bool batch = false}) {
  final price = anthropicPrices[model];
  if (price == null) return null;
  int n(String key) => (usage[key] as num?)?.toInt() ?? 0;
  return (n('input_tokens') * price.input +
          n('output_tokens') * price.output +
          n('cache_read_input_tokens') * price.cacheRead +
          n('cache_creation_input_tokens') * price.cacheWrite) /
      1e6 *
      (batch ? anthropicBatchShare : 1);
}

/// The app's reasoning effort (OpenRouter's words) as the Messages API's `output_config.effort`:
/// these models always think (adaptive), so "none" and "minimal" become the lowest effort.
String anthropicEffort(String effort) => switch (effort) {
      'none' || 'minimal' || 'low' => 'low',
      'medium' => 'medium',
      'high' => 'high',
      'xhigh' => 'xhigh',
      'max' => 'max',
      _ => 'low',
    };

/// The definition the gateway is told of: no free models, reasoning effort taken.
final anthropicEvalDefinition = AiProviderDefinition(
  id: 'anthropic-eval',
  kind: 'anthropic-messages',
  baseUrl: Uri.parse('https://api.anthropic.com/v1'),
  keyEntry: 'eval.anthropic_access_token',
  allowsFreeModels: false,
  reasoning: true,
);

/// What one send reported beyond the [CallRecord]: the response's whole `usage` (numbers
/// only), its `stop_reason` and, for a refusal, its category.
final class AnthropicSend {
  AnthropicSend(this.model, this.slot);

  final String model;
  final AiModelSlot slot;
  int? status;
  String? stopReason;
  String? refusalCategory;
  Map<String, Object?> usage = const {};
  int ms = 0;
  double? costUsd;
}

/// The Messages API as an [AiProvider]: one HTTP send per call, no retries, the record of
/// the last send in [last] and every send in [sends].
final class AnthropicProvider implements RecordingProvider {
  AnthropicProvider({
    required http.Client http,
    this.effort,
    this.onSend,
    this.completionTimeout = const Duration(seconds: 300),
    this.minOutputTokens,
  }) : _http = http;

  /// The least `max_tokens` a send asks for (null: the request's own). A variant of the
  /// app's request for a model whose thinking fills the app's limit (plan claude-judges,
  /// `writers-H2`); nothing else of the request changes.
  final int? minOutputTokens;

  /// Called with every request just before it goes out (the caller's check of what is sent).
  final void Function(String model, AiRequest request)? onSend;

  final http.Client _http;

  /// The app's reasoning effort for a model in a slot (`assets/ai_access/models.json`'s words);
  /// null or no answer: low.
  final Future<String?> Function(AiModelSlot slot, String model)? effort;
  final Duration completionTimeout;

  @override
  CallRecord last = CallRecord();

  /// Every send of this provider, in order.
  final sends = <AnthropicSend>[];

  @override
  Future<AiProviderDefinition> definition() async => anthropicEvalDefinition;

  @override
  void close() => _http.close();

  /// The Messages API body for [request] on [model] in [mode] with [effort].
  static Map<String, Object?> messagesBody(String model, AiRequest request,
          {required String effort,
          AiOutputMode mode = AiOutputMode.strictSchema,
          int? minOutputTokens}) =>
      {
        'model': model,
        'max_tokens':
            minOutputTokens != null && minOutputTokens > request.maxOutputTokens
                ? minOutputTokens
                : request.maxOutputTokens,
        'system': request.instructions,
        'messages': [
          {
            'role': 'user',
            'content': [
              for (final part in request.parts)
                switch (part) {
                  AiText(:final text) => {'type': 'text', 'text': text},
                  AiImage(:final bytes, :final mimeType) => {
                      'type': 'image',
                      'source': {
                        'type': 'base64',
                        'media_type': mimeType,
                        'data': base64Encode(bytes),
                      },
                    },
                },
            ],
          },
        ],
        'thinking': {'type': 'adaptive'},
        'output_config': {
          'effort': effort,
          // A text request asks for no format; JSON mode (the schema in the instructions,
          // added by the gateway) has no format of its own here either.
          if (!request.isText && mode == AiOutputMode.strictSchema)
            'format': {'type': 'json_schema', 'schema': request.jsonSchema},
        },
      };

  static Map<String, String> _headers(String token) => {
        'Authorization': 'Bearer $token',
        'anthropic-version': anthropicVersion,
        'content-type': 'application/json',
      };

  @override
  Future<AiResult> send(
      {required String apiKey,
      required String model,
      required AiRequest request,
      AiOutputMode mode = AiOutputMode.strictSchema}) async {
    final asked =
        anthropicEffort(await effort?.call(request.slot, model) ?? 'low');
    onSend?.call(model, request);
    final record = last = CallRecord()..provider = 'Anthropic';
    final send = AnthropicSend(model, request.slot);
    sends.add(send);
    final watch = Stopwatch()..start();
    final http.Response response;
    try {
      response = await _http
          .post(anthropicMessagesUrl,
              headers: _headers(apiKey),
              body: jsonEncode(messagesBody(model, request,
                  effort: asked, mode: mode, minOutputTokens: minOutputTokens)))
          .timeout(completionTimeout);
    } on TimeoutException {
      throw const AiProviderUnavailable();
    } on SocketException {
      throw const AiOffline();
    } on http.ClientException {
      throw const AiOffline();
    } finally {
      watch.stop();
      send.ms = watch.elapsedMilliseconds;
    }
    record.status = send.status = response.statusCode;
    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      decoded = null;
    }
    final body = decoded is Map<String, Object?> ? decoded : null;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = body?['error'];
      final message = error is Map && error['message'] is String
          ? (error['message'] as String).replaceAll(apiKey, '<token>')
          : '';
      record.errorMessage = message;
      throw switch (response.statusCode) {
        401 || 403 => const AiInvalidKey(),
        402 => const AiNoCredit(),
        400
            when RegExp('credit balance', caseSensitive: false)
                .hasMatch(message) =>
          const AiNoCredit(),
        400
            when RegExp(r'not supported|unsupported|schema|format',
                    caseSensitive: false)
                .hasMatch(message) =>
          const AiModelUnsupported(),
        404 => const AiModelUnsupported(),
        429 => const AiRateLimited(),
        _ => const AiProviderUnavailable(),
      };
    }
    if (body == null) throw const AiInvalidOutput();
    final usage = body['usage'];
    send.usage = {
      if (usage is Map)
        for (final MapEntry(:key, :value) in usage.entries)
          if (value is num) '$key': value,
    };
    final cost = anthropicCost(model, send.usage);
    send.costUsd = cost;
    int n(String key) => (send.usage[key] as num?)?.toInt() ?? 0;
    record
      ..answeredBy = body['model'] is String ? body['model'] as String : model
      ..inputTokens = n('input_tokens') +
          n('cache_read_input_tokens') +
          n('cache_creation_input_tokens')
      ..outputTokens = n('output_tokens')
      ..costUsd = cost;
    final stop = body['stop_reason'];
    record.finishReason = send.stopReason = stop is String ? stop : null;
    final content = body['content'];
    final text = content is List
        ? [
            for (final block in content)
              if (block is Map &&
                  block['type'] == 'text' &&
                  block['text'] is String)
                block['text'] as String,
          ].join()
        : '';
    switch (stop) {
      case 'refusal':
        final details = body['stop_details'];
        send.refusalCategory = details is Map && details['category'] is String
            ? details['category'] as String
            : null;
        record.errorMessage =
            'refusal (${send.refusalCategory ?? 'no category'})';
        // As a provider's moderation answers in the app (OpenAiCompatibleProvider: 403 with
        // "flagged"): the provider can't give this answer.
        throw AiProviderUnavailable(costUsd: cost);
      case 'max_tokens':
        // Cut off at the token cap: never read as an answer; a cut-off text is kept with the
        // failure so the gateway's repair can ask for a shorter one (as the app's adapter).
        if (request.isText && text.trim().isNotEmpty) {
          throw AiInvalidOutput(answer: {
            textAnswerField: text
          }, problems: const [
            'the answer was cut off at the length limit: write it shorter, '
                'the whole text in one answer'
          ]);
        }
        throw const AiInvalidOutput();
    }
    if (text.trim().isEmpty) throw const AiInvalidOutput();
    final Object? json;
    if (request.isText) {
      json = {textAnswerField: text};
    } else {
      try {
        json = jsonDecode(text);
      } on FormatException {
        throw const AiInvalidOutput();
      }
    }
    if (json is! Map<String, Object?>) throw const AiInvalidOutput();
    return AiResult(
      kind: request.isText ? AiAnswerKind.text : AiAnswerKind.structured,
      json: json,
      model: record.answeredBy ?? model,
      usage: AiUsage(
          inputTokens: record.inputTokens,
          outputTokens: record.outputTokens,
          costUsd: cost),
    );
  }

  /// The input tokens of [request]'s system and user turn on [model] (the free token counter;
  /// it takes no thinking or output settings), with its images left out when [withImages] is
  /// false: the difference is what the images take.
  Future<int> countTokens(String token, String model, AiRequest request,
      {bool withImages = true}) async {
    final body = messagesBody(model, request, effort: 'low');
    final messages = body['messages']! as List;
    final user = messages.first as Map<String, Object?>;
    final response = await _http
        .post(anthropicCountUrl,
            headers: _headers(token),
            body: jsonEncode({
              'model': model,
              'system': body['system'],
              'messages': [
                {
                  'role': 'user',
                  'content': [
                    for (final block in user['content']! as List)
                      if (withImages || (block as Map)['type'] != 'image')
                        block,
                    // A turn of only an image keeps one character without it (the counter
                    // takes no empty turn): the difference is short by a token or two.
                    if (!withImages &&
                        (user['content']! as List)
                            .every((b) => (b as Map)['type'] == 'image'))
                      {'type': 'text', 'text': '.'},
                  ],
                },
              ],
            }))
        .timeout(const Duration(seconds: 60));
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200 || decoded is! Map) {
      final error = decoded is Map ? decoded['error'] : null;
      throw StateError('count_tokens answered ${response.statusCode}'
          '${error is Map ? ': ${error['message']}' : ''}');
    }
    return (decoded['input_tokens'] as num).toInt();
  }

  @override
  Future<KeyInfo> keyStatus(String apiKey) async =>
      // The Messages API reports no balance to this token; the caller tracks what was sent.
      const KeyInfo(usageUsd: 0);

  @override
  Future<List<AiModelInfo>> models() async => [
        for (final MapEntry(key: id, value: price) in anthropicPrices.entries)
          AiModelInfo(
            id: id,
            name: id,
            takesImages: true,
            structuredOutputs: true,
            jsonMode: false,
            contextTokens: 1000000,
            promptUsdPerToken: price.input / 1e6,
            completionUsdPerToken: price.output / 1e6,
          ),
      ];

  @override
  Future<String> exchangeCode(String code, String verifier) =>
      throw const AiModelUnsupported();
}
