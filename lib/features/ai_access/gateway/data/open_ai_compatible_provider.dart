// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../domain/ai_failure.dart';
import '../domain/ai_model.dart';
import '../domain/ai_ports.dart';
import '../domain/ai_provider_definition.dart';
import '../domain/ai_request.dart';
import '../domain/ai_result.dart';

/// OpenRouter's API, the base URL of the built-in definition.
final openRouterBaseUrl = AiProviderDefinition.openRouterOwn.baseUrl;

/// The hand-written adapter for OpenAI-compatible providers (ADR-0005, ADR-0016 item 2,
/// ADR-0027 decision 1), built from an [AiProviderDefinition] (today OpenRouter with the
/// family's own key): chat completions with a strict JSON Schema, in JSON mode or as plain text
/// (plan writer-slot), the key check,
/// the model list and OpenRouter's PKCE code exchange. A definition's `providerFields` go out as
/// the request's `provider` object (OpenRouter's `{data_collection: "deny",
/// require_parameters: true}`); a definition without them sends no `provider` field. No
/// retries; nothing about a request is logged or kept.
final class OpenAiCompatibleProvider implements AiProvider {
  OpenAiCompatibleProvider({
    required http.Client http,
    AiProviderDefinition? definition,
    this.completionTimeout = const Duration(seconds: 120),
    this.shortTimeout = const Duration(seconds: 20),
    this.reasoningEffort,
    DateTime Function()? clock,
  })  : _http = http,
        _clock = clock ?? DateTime.now,
        defined = definition ?? AiProviderDefinition.openRouterOwn;

  /// The adapter for [definition] on this device (its own `http` client).
  factory OpenAiCompatibleProvider.onDevice(AiProviderDefinition definition,
          {Future<String?> Function(AiModelSlot slot, String model)?
              reasoningEffort}) =>
      OpenAiCompatibleProvider(
          http: http.Client(),
          definition: definition,
          reasoningEffort: reasoningEffort);

  final http.Client _http;
  final DateTime Function() _clock;

  /// The definition it speaks to.
  final AiProviderDefinition defined;
  final Duration completionTimeout;
  final Duration shortTimeout;

  /// The reasoning effort for a model in a slot (from `assets/ai_access/models.json`), sent as
  /// OpenRouter's `reasoning: {effort: …}` when the definition takes it; null or no answer sends
  /// none.
  final Future<String?> Function(AiModelSlot slot, String model)?
      reasoningEffort;

  /// The provider's base URL.
  Uri get baseUrl => defined.baseUrl;

  @override
  Future<AiProviderDefinition> definition() async => defined;

  /// Closes the underlying HTTP client.
  void close() => _http.close();

  Uri _endpoint(String path) => baseUrl.replace(
      path: '${baseUrl.path.replaceAll(RegExp(r'/+$'), '')}/$path');

  /// The `provider` object every request carries: the definition's fields, and on OpenRouter's
  /// host always `data_collection: deny` and `require_parameters: true`, whatever the
  /// definition says (the kids' privacy rule is code, not data; review of plan provider-port).
  Map<String, Object?> get _providerFields => baseUrl.host == _openRouterHost
      ? {
          ...defined.providerFields,
          'data_collection': 'deny',
          'require_parameters': true,
        }
      : defined.providerFields;

  static const _openRouterHost = 'openrouter.ai';

  /// The chat-completions body for [request] on [model] in [mode], with [effort] as
  /// OpenRouter's reasoning effort when given and the definition takes it.
  Map<String, Object?> chatBody(String model, AiRequest request,
          {String? effort, AiOutputMode mode = AiOutputMode.strictSchema}) =>
      {
        'model': model,
        'messages': [
          {'role': 'system', 'content': request.instructions},
          {
            'role': 'user',
            'content': [
              for (final part in request.parts)
                switch (part) {
                  AiText(:final text) => {'type': 'text', 'text': text},
                  AiImage(:final bytes, :final mimeType) => {
                      'type': 'image_url',
                      'image_url': {
                        'url': 'data:$mimeType;base64,${base64Encode(bytes)}'
                      },
                    },
                },
            ],
          },
        ],
        // A text request (plan writer-slot) asks for no format: the answer is the message text.
        if (!request.isText)
          'response_format': switch (mode) {
            AiOutputMode.strictSchema => {
                'type': 'json_schema',
                'json_schema': {
                  'name': request.schemaName,
                  'strict': true,
                  'schema': request.jsonSchema,
                },
              },
            AiOutputMode.jsonObject => {'type': 'json_object'},
          },
        'max_tokens': request.maxOutputTokens,
        if (defined.reasoning && effort != null)
          'reasoning': {'effort': effort},
        if (_providerFields case final fields when fields.isNotEmpty)
          'provider': fields,
      };

  @override
  Future<AiResult> send(
      {required String apiKey,
      required String model,
      required AiRequest request,
      AiOutputMode mode = AiOutputMode.strictSchema}) async {
    final effort = await reasoningEffort?.call(request.slot, model);
    final free = model.endsWith(':free');
    try {
      final body = await _send(
        () => _http.post(_endpoint('chat/completions'),
            headers: _headers(apiKey),
            body: jsonEncode(
                chatBody(model, request, effort: effort, mode: mode))),
        completionTimeout,
        freeModel: free,
      );
      return _answerOf(body, model, freeModel: free, text: request.isText);
    } on AiRateLimited catch (failure) {
      if (!free || !failure.freeModelBusy) rethrow;
      // A free model's 429 from upstream (no daily limit, no rate-limit headers): the key's free
      // requests of the day tell the daily limit; otherwise the model's upstream provider is
      // busy (Decision 5).
      throw await _freeDailyLimit(apiKey) ?? failure;
    }
  }

  /// The answer of [body]: a JSON object, or for a [text] request the message text as
  /// `{"text": …}` (the gateway's output check reads it).
  AiResult _answerOf(Map<String, Object?> body, String model,
      {required bool freeModel, bool text = false}) {
    _throwIfError(body, freeModel: freeModel);
    final choices = body['choices'];
    if (choices is! List || choices.isEmpty) throw const AiInvalidOutput();
    final choice = choices.first;
    if (choice is! Map) throw const AiInvalidOutput();
    if (choice['error'] is Map) {
      _throwIfError({'error': choice['error']}, freeModel: freeModel);
    }
    final message = choice['message'];
    final content = message is Map ? message['content'] : null;
    // An answer cut off at the token cap is never read as an answer, even if what came is
    // valid JSON (plan ai-scan-contract, 2026-12-15). A cut-off text is kept with the failure
    // (paid for, never dropped; plan writer-slot), so the gateway's repair can ask for a
    // shorter one instead of the same request again.
    if (choice['finish_reason'] == 'length') {
      if (text && content is String && content.trim().isNotEmpty) {
        throw AiInvalidOutput(answer: {
          textAnswerField: content
        }, problems: const [
          'the answer was cut off at the length limit: write it shorter, '
              'the whole text in one answer'
        ]);
      }
      throw const AiInvalidOutput();
    }
    if (content is! String) throw const AiInvalidOutput();
    final Object? json;
    if (text) {
      json = {textAnswerField: content};
    } else {
      try {
        json = jsonDecode(content);
      } on FormatException {
        throw const AiInvalidOutput();
      }
    }
    if (json is! Map<String, Object?>) throw const AiInvalidOutput();
    final usage = body['usage'];
    return AiResult(
      kind: text ? AiAnswerKind.text : AiAnswerKind.structured,
      json: json,
      model: body['model'] is String ? body['model'] as String : model,
      usage: AiUsage(
        inputTokens: usage is Map ? _int(usage['prompt_tokens']) : 0,
        outputTokens: usage is Map ? _int(usage['completion_tokens']) : 0,
        costUsd: usage is Map ? _double(usage['cost']) : null,
      ),
    );
  }

  @override
  Future<KeyInfo> keyStatus(String apiKey) async {
    final body = await _send(
        () => _http.get(_endpoint('key'), headers: _headers(apiKey)),
        shortTimeout);
    _throwIfError(body);
    final data = body['data'];
    if (data is! Map) throw const AiProviderUnavailable();
    return KeyInfo(
      label: data['label'] is String ? data['label'] as String : null,
      limitUsd: _double(data['limit']),
      usageUsd: _double(data['usage']) ?? 0,
      remainingUsd: _double(data['limit_remaining']),
    );
  }

  @override
  Future<List<AiModelInfo>> models() async {
    final body = await _send(
        () => _http.get(_endpoint('models'),
            headers: const {'Accept': 'application/json'}),
        shortTimeout);
    _throwIfError(body);
    final data = body['data'];
    if (data is! List) throw const AiProviderUnavailable();
    return [
      for (final entry in data)
        if (_modelOf(entry) case final model?) model,
    ];
  }

  /// Exchanges an OpenRouter login [code] with its PKCE [verifier] for a new key. Throws
  /// [AiInvalidKey] when OpenRouter refuses the code (400, 403, 405), [AiModelUnsupported] for a
  /// definition without that login, or another [AiFailure].
  @override
  Future<String> exchangeCode(String code, String verifier) async {
    if (defined.login != openRouterPkceLogin) throw const AiModelUnsupported();
    final body = await _send(
      () => _http.post(_endpoint('auth/keys'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'code': code,
            'code_verifier': verifier,
            'code_challenge_method': 'S256',
          })),
      shortTimeout,
      exchange: true,
    );
    _throwIfError(body);
    final key = body['key'];
    if (key is! String || key.isEmpty) throw const AiProviderUnavailable();
    return key;
  }

  Map<String, String> _headers(String apiKey) => {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      };

  /// Sends a request and decodes its JSON object, mapping transport and HTTP errors. Only a
  /// [freeModel]'s 429 can be the free models' daily limit; any other is a short-term limit.
  Future<Map<String, Object?>> _send(
      Future<http.Response> Function() send, Duration timeout,
      {bool exchange = false, bool freeModel = false}) async {
    final http.Response response;
    try {
      response = await send().timeout(timeout);
    } on TimeoutException {
      throw const AiProviderUnavailable();
    } on SocketException {
      throw const AiOffline();
    } on HandshakeException {
      throw const AiOffline();
    } on http.ClientException {
      throw const AiOffline();
    }
    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      decoded = null;
    }
    final body = decoded is Map<String, Object?> ? decoded : null;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (body == null) throw const AiInvalidOutput();
      return body;
    }
    final error = body?['error'];
    final message = error is Map && error['message'] is String
        ? error['message'] as String
        : '';
    if (response.statusCode == 429) {
      throw freeModel
          ? _rateLimit(message, response.headers, error)
          : const AiRateLimited();
    }
    throw _failureFor(response.statusCode, message, exchange: exchange);
  }

  /// A 429: the free models' daily limit when OpenRouter says so (the message names the day, or
  /// the `X-RateLimit-*` headers, sent as headers or in `error.metadata.headers`, show a used-up
  /// limit of at least 50 requests or a reset more than ten minutes away; the per-minute limit
  /// is 20), a short-term limit when the headers show another limit, and otherwise, without any
  /// rate-limit header, the model's upstream provider (`freeModelBusy`, plan provider-port). OpenRouter's limits page (2026-12-16): the reset in
  /// milliseconds since the epoch; the daily count resets at 00:00 UTC.
  AiRateLimited _rateLimit(
      String message, Map<String, String> headers, Object? error) {
    final metadata = error is Map ? error['metadata'] : null;
    final inBody = metadata is Map ? metadata['headers'] : null;
    String? header(String name) {
      final lower = name.toLowerCase();
      for (final MapEntry(:key, :value) in headers.entries) {
        if (key.toLowerCase() == lower) return value;
      }
      if (inBody is Map) {
        for (final MapEntry(:key, :value) in inBody.entries) {
          if (key is String && key.toLowerCase() == lower) return '$value';
        }
      }
      return null;
    }

    final now = _clock().toUtc();
    final limit = int.tryParse(header('X-RateLimit-Limit') ?? '');
    final remaining = int.tryParse(header('X-RateLimit-Remaining') ?? '');
    final resetRaw = num.tryParse(header('X-RateLimit-Reset') ?? '');
    final reset = resetRaw == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            (resetRaw < 1e11 ? resetRaw * 1000 : resetRaw).round(),
            isUtc: true);
    final daily = RegExp(r'per[- _]?day|daily|requests? a day',
                caseSensitive: false)
            .hasMatch(message) ||
        (remaining == 0 && limit != null && limit >= 50) ||
        (reset != null && reset.isAfter(now.add(const Duration(minutes: 10))));
    if (!daily) {
      return AiRateLimited(
          freeModelBusy:
              limit == null && remaining == null && resetRaw == null);
    }
    return AiRateLimited(
        dailyLimitResetsAt: reset != null && reset.isAfter(now)
            ? reset
            : _nextUtcMidnight(now));
  }

  DateTime _nextUtcMidnight(DateTime now) =>
      DateTime.utc(now.year, now.month, now.day + 1);

  /// For a 429 on a free model that didn't say which limit: the key's free requests of the day
  /// (`GET /key`, `free_model_daily_requests`); none left means the daily limit, reset at the next
  /// 00:00 UTC. Null when that can't be told.
  Future<AiRateLimited?> _freeDailyLimit(String apiKey) async {
    try {
      final body = await _send(
          () => _http.get(_endpoint('key'), headers: _headers(apiKey)),
          shortTimeout);
      final data = body['data'];
      final free = data is Map ? data['free_model_daily_requests'] : null;
      if (free is! Map || _double(free['remaining']) != 0) return null;
      return AiRateLimited(
          dailyLimitResetsAt: _nextUtcMidnight(_clock().toUtc()));
    } on AiFailure {
      return null;
    }
  }

  /// OpenRouter reports errors during generation with status 200 and an `error` object; a 429
  /// there comes from the model's upstream provider (for a [freeModel]: `freeModelBusy`).
  void _throwIfError(Map<String, Object?> body, {bool freeModel = false}) {
    final error = body['error'];
    if (error is! Map) return;
    final code = _int(error['code']);
    final message =
        error['message'] is String ? error['message'] as String : '';
    if (code == 429 && freeModel) {
      throw const AiRateLimited(freeModelBusy: true);
    }
    throw _failureFor(code == 0 ? 502 : code, message);
  }

  static AiFailure _failureFor(int status, String message,
      {bool exchange = false}) {
    if (exchange && (status == 400 || status == 403 || status == 405)) {
      return const AiInvalidKey();
    }
    final unsupported = RegExp(
            r'support|parameter|endpoints? found|modalit|image input|response_format|structured',
            caseSensitive: false)
        .hasMatch(message);
    bool says(String pattern) =>
        RegExp(pattern, caseSensitive: false).hasMatch(message);
    return switch (status) {
      // OpenRouter answers 403 for a used-up key limit and for moderation flags, too (a
      // provider's own filter: "Output data may contain inappropriate content", Alibaba).
      403 when says(r'limit|credit') => const AiNoCredit(),
      403 when says(r'moderat|flagged|guardrail|inappropriate') =>
        const AiProviderUnavailable(),
      401 || 403 => const AiInvalidKey(),
      402 => const AiNoCredit(),
      429 => const AiRateLimited(),
      // 404: no endpoint for the model and the request, or the model is gone (a free variant
      // withdrawn: "This model is unavailable for free", 2026-12-16); the parent chooses another.
      404 => const AiModelUnsupported(),
      400 when unsupported => const AiModelUnsupported(),
      _ => const AiProviderUnavailable(),
    };
  }

  static AiModelInfo? _modelOf(Object? entry) {
    if (entry is! Map) return null;
    final id = entry['id'];
    final pricing = entry['pricing'];
    if (id is! String || pricing is! Map) return null;
    final prompt = _price(pricing['prompt']);
    final completion = _price(pricing['completion']);
    // Router entries with variable prices (-1) can't be estimated: left out.
    if (prompt == null || completion == null) return null;
    final architecture = entry['architecture'];
    final inputs =
        architecture is Map ? architecture['input_modalities'] : null;
    final parameters = entry['supported_parameters'];
    return AiModelInfo(
      id: id,
      name: entry['name'] is String ? entry['name'] as String : id,
      takesImages: inputs is List && inputs.contains('image'),
      structuredOutputs: parameters is List &&
          parameters.contains('structured_outputs') &&
          parameters.contains('response_format'),
      jsonMode: parameters is List && parameters.contains('response_format'),
      contextTokens: entry['context_length'] is num
          ? (entry['context_length'] as num).toInt()
          : null,
      promptUsdPerToken: prompt,
      completionUsdPerToken: completion,
      imageUsdPerImage: _price(pricing['image']),
      requestUsd: _price(pricing['request']),
    );
  }

  /// A price string ("0.0000003"); null when missing or negative (variable).
  static double? _price(Object? value) {
    final price = value is String ? double.tryParse(value) : _double(value);
    return price == null || price < 0 ? null : price;
  }

  static int _int(Object? value) => value is num ? value.toInt() : 0;

  static double? _double(Object? value) =>
      value is num ? value.toDouble() : null;
}
