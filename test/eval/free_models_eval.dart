// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/portable_schema.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/request_limits.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/imaging/opencv_ai_image.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory;
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../support/test_photos.dart';
import 'ai_scan_eval.dart';

// The free-model spike (plan free-scan-model-spike): do the free vision models on OpenRouter do
// the AI scan and the parts request well enough? The requests are the app's own (`scanRequest`,
// `partsRequest`) through the app's gateway (`PolicyGateway`) and client (`OpenAiCompatibleProvider`:
// `data_collection: deny`); an eval-only transport ([FreeTransport]) under the client rewrites
// the body for JSON mode (Decision 3), paces and retries rate-limited requests (Decision 6),
// refuses any slug that isn't `:free` and stops at any reported cost (Decision 7). Each answer is
// checked against the request's schema before parsing, with one repair round (Decision 5). The
// key comes from the environment only and is never written anywhere.

/// OpenRouter's router to a random free model: no requirement can be checked for it (non-goal).
const freeRouter = 'openrouter/free';

/// The first try and the repair.
const maxAttempts = 2;

/// The waits after a 429 before the same request is sent again (Decision 6: 30 s, 2, 5, 10 min;
/// up to five retries).
const defaultBackoff = [
  Duration(seconds: 30),
  Duration(minutes: 2),
  Duration(minutes: 5),
  Duration(minutes: 10),
  Duration(minutes: 10),
];

/// The app client's timeout around a request in the eval: long enough for the back-off waits
/// (each send has its own [FreeTransport.attemptTimeout]).
const outerCompletionTimeout = Duration(hours: 1);

/// At least this long between two requests (under OpenRouter's 20 free requests a minute).
const defaultSpacing = Duration(seconds: 4);

/// The sentence the JSON-mode transport appends to the system message, before the schema
/// (Decision 3).
const schemaSentence =
    'Answer with one JSON object that matches this JSON Schema:';

// ---------------------------------------------------------------------------------------------
// Discovery (Decision 1).

/// One free model of OpenRouter's public list, with its endpoints.
final class FreeCandidate {
  FreeCandidate(this.listing)
      : id = listing['id']! as String,
        name = (listing['name'] ?? listing['id']) as String;

  final Map<String, Object?> listing;
  final String id;
  final String name;

  /// `GET /models/{id}/endpoints`: the endpoints' entries (providers), when read.
  List<Map<String, Object?>> endpoints = const [];

  Map<String, Object?> get _architecture =>
      (listing['architecture'] as Map?)?.cast<String, Object?>() ?? const {};
  List<String> get inputs => [
        for (final m in (_architecture['input_modalities'] as List?) ?? []) '$m'
      ];
  List<String> get outputs => [
        for (final m in (_architecture['output_modalities'] as List?) ?? [])
          '$m'
      ];
  List<String> get parameters =>
      [for (final p in (listing['supported_parameters'] as List?) ?? []) '$p'];
  int? get contextLength => (listing['context_length'] as num?)?.toInt();
  int? get maxOutput =>
      ((listing['top_provider'] as Map?)?['max_completion_tokens'] as num?)
          ?.toInt();

  bool get takesImages => inputs.contains('image');

  /// `response_format` listed: JSON mode at least.
  bool get jsonObject => parameters.contains('response_format');

  /// `structured_outputs` too: the app's strict JSON Schema.
  bool get strictSchema =>
      jsonObject && parameters.contains('structured_outputs');

  /// Endpoint fields that might say something about the data policy (none on 2026-12-20).
  List<String> get policyFields => {
        for (final e in endpoints)
          for (final key in e.keys)
            if (RegExp(r'data|polic|train|retention|logg|privacy',
                    caseSensitive: false)
                .hasMatch(key))
              key,
      }.toList();

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'inputs': inputs,
        'outputs': outputs,
        'contextLength': contextLength,
        'maxOutput': maxOutput,
        'parameters': parameters,
        'pricing': listing['pricing'],
        'endpoints': [
          for (final e in endpoints)
            {
              for (final key in [
                'provider_name',
                'tag',
                'context_length',
                'max_completion_tokens',
                'max_prompt_tokens',
                'supported_parameters',
                'status',
                'uptime_last_1d',
                'pricing',
              ])
                key: e[key],
            },
        ],
        'policyFields': policyFields,
      };
}

/// Whether a listing is free: every price zero, text out only, not the router.
bool isFreeListing(Map<String, Object?> model) {
  final id = model['id'];
  if (id is! String || id == freeRouter) return false;
  final architecture = model['architecture'];
  final outputs =
      architecture is Map ? architecture['output_modalities'] : null;
  if (outputs is! List || outputs.length != 1 || outputs.single != 'text') {
    return false;
  }
  final pricing = model['pricing'];
  if (pricing is! Map || pricing.isEmpty) return false;
  for (final MapEntry(:key, :value) in pricing.entries) {
    if (key == 'discount') continue;
    final price = double.tryParse('$value');
    if (price == null || price != 0) return false;
  }
  return true;
}

/// The free models of a `GET /models` body, in list order.
List<FreeCandidate> freeCandidates(Map<String, Object?> body) => [
      for (final entry in (body['data'] as List?) ?? const [])
        if (entry is Map<String, Object?> && isFreeListing(entry))
          FreeCandidate(entry),
    ];

/// Reads the public model list and each free model's endpoints (no key).
Future<List<FreeCandidate>> discoverFreeModels(http.Client client,
    {Uri? base}) async {
  final root = base ?? openRouterBaseUrl;
  Future<Map<String, Object?>> get(String path) async {
    final response = await client.get(root.replace(path: '${root.path}/$path'),
        headers: const {
          'Accept': 'application/json'
        }).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw StateError('GET $path: HTTP ${response.statusCode}');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>;
  }

  final candidates = freeCandidates(await get('models'));
  for (final candidate in candidates) {
    try {
      final body = await get('models/${candidate.id}/endpoints');
      final data = body['data'];
      candidate.endpoints = [
        for (final e
            in (data is Map ? data['endpoints'] as List? : null) ?? const [])
          if (e is Map<String, Object?>) e,
      ];
    } on Object {
      candidate.endpoints = const [];
    }
  }
  return candidates;
}

// ---------------------------------------------------------------------------------------------
// Probes (Decision 1): a synthetic drawing, never a child's.

/// A drawing made by the harness: a sun, a house, a stick figure and a ball on white, as JPEG.
Uint8List syntheticDrawing() {
  final image = cv.Mat.zeros(600, 800, cv.MatType.CV_8UC3);
  try {
    cv.rectangle(image, cv.Rect(0, 0, 800, 600), cv.Scalar(255, 255, 255),
        thickness: -1);
    final black = cv.Scalar(20, 20, 20);
    // Sun (BGR yellow) with rays.
    cv.circle(image, cv.Point(680, 110), 55, cv.Scalar(0, 210, 255),
        thickness: -1);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      cv.line(
          image,
          cv.Point(680 + (70 * math.cos(a)).round(),
              110 + (70 * math.sin(a)).round()),
          cv.Point(680 + (95 * math.cos(a)).round(),
              110 + (95 * math.sin(a)).round()),
          cv.Scalar(0, 190, 255),
          thickness: 4);
    }
    // House: red walls, brown roof, a door.
    cv.rectangle(image, cv.Rect(90, 300, 220, 200), cv.Scalar(40, 40, 200),
        thickness: -1);
    cv.fillPoly(
        image,
        cv.VecVecPoint.fromList([
          [cv.Point(70, 300), cv.Point(200, 180), cv.Point(330, 300)]
        ]),
        cv.Scalar(30, 70, 120));
    cv.rectangle(image, cv.Rect(170, 400, 60, 100), cv.Scalar(20, 60, 90),
        thickness: -1);
    // Stick figure.
    cv.circle(image, cv.Point(470, 300), 35, black, thickness: 4);
    cv.line(image, cv.Point(470, 335), cv.Point(470, 450), black, thickness: 4);
    cv.line(image, cv.Point(470, 370), cv.Point(420, 410), black, thickness: 4);
    cv.line(image, cv.Point(470, 370), cv.Point(520, 410), black, thickness: 4);
    cv.line(image, cv.Point(470, 450), cv.Point(430, 530), black, thickness: 4);
    cv.line(image, cv.Point(470, 450), cv.Point(510, 530), black, thickness: 4);
    // Ball.
    cv.circle(image, cv.Point(600, 510), 30, cv.Scalar(200, 80, 30),
        thickness: -1);
    // Ground.
    cv.line(image, cv.Point(0, 545), cv.Point(800, 545), cv.Scalar(40, 160, 40),
        thickness: 6);
    final (ok, jpeg) = cv.imencode('.jpg', image);
    if (!ok) throw StateError('JPEG encoding failed');
    return jpeg;
  } finally {
    image.dispose();
  }
}

/// A text-only request on any slot: whether the deny verdict needs a picture at all.
AiRequest textProbeRequest() => AiRequest(
      slot: AiModelSlot.story,
      instructions:
          'Name three colours a child might use to draw a sunny meadow.',
      parts: const [AiText('Answer in English.')],
      schemaName: 'colours',
      jsonSchema: PortableSchema.object({
        'colours': PortableSchema.list(PortableSchema.text),
      }),
      maxOutputTokens: 400,
    );

// ---------------------------------------------------------------------------------------------
// Transport (Decisions 3, 6, 7).

/// The kind of a 429.
enum LimitKind {
  /// OpenRouter's per-minute limit on free models.
  perMinute,

  /// OpenRouter's daily limit on free models (50, or 1,000 after 10 USD of credits).
  daily,

  /// The provider behind the free endpoint (named in the error's metadata).
  upstream,

  /// Not told.
  unknown,
}

/// One 429 the transport met.
final class RateLimitEvent {
  RateLimitEvent(this.at, this.model, this.kind, this.message,
      {this.provider, this.raw, this.limit, this.remaining, this.resetAt});

  final DateTime at;
  final String model;
  final LimitKind kind;
  final String message;
  final String? provider;

  /// The provider's own error (`error.metadata.raw`), cut to 300 characters.
  final String? raw;
  final int? limit, remaining;
  final DateTime? resetAt;

  /// This event with [secret] replaced in its texts (a provider may echo the request).
  RateLimitEvent redacted(String? secret) => secret == null || secret.isEmpty
      ? this
      : RateLimitEvent(at, model, kind, message.replaceAll(secret, '<key>'),
          provider: provider,
          raw: raw?.replaceAll(secret, '<key>'),
          limit: limit,
          remaining: remaining,
          resetAt: resetAt);

  Map<String, Object?> toJson() => {
        'at': at.toUtc().toIso8601String(),
        'model': model,
        'kind': kind.name,
        'message': message,
        if (provider != null) 'provider': provider,
        if (raw != null) 'raw': raw,
        if (limit != null) 'limit': limit,
        if (remaining != null) 'remaining': remaining,
        if (resetAt != null) 'resetAt': resetAt!.toUtc().toIso8601String(),
      };
}

/// The kind of a 429 from its headers (or `error.metadata.headers`) and message.
RateLimitEvent classifyRateLimit(String model, Map<String, String> headers,
    Map<String, Object?>? body, DateTime now) {
  final error = body?['error'];
  final message = error is Map && error['message'] is String
      ? error['message'] as String
      : '';
  final metadata = error is Map ? error['metadata'] : null;
  final inBody = metadata is Map ? metadata['headers'] : null;
  final provider = metadata is Map && metadata['provider_name'] is String
      ? metadata['provider_name'] as String
      : null;
  String? header(String name) {
    final lower = name.toLowerCase();
    for (final MapEntry(:key, :value) in headers.entries) {
      if (key.toLowerCase() == lower) return value;
    }
    if (inBody is Map) {
      for (final MapEntry(:key, :value) in inBody.entries) {
        if ('$key'.toLowerCase() == lower) return '$value';
      }
    }
    return null;
  }

  final limit = int.tryParse(header('X-RateLimit-Limit') ?? '');
  final remaining = int.tryParse(header('X-RateLimit-Remaining') ?? '');
  final resetRaw = num.tryParse(header('X-RateLimit-Reset') ?? '');
  final resetAt = resetRaw == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(
          (resetRaw < 1e11 ? resetRaw * 1000 : resetRaw).round(),
          isUtc: true);
  bool says(String pattern) =>
      RegExp(pattern, caseSensitive: false).hasMatch(message);
  // As the app's client tells the daily limit (`OpenAiCompatibleProvider`): the message, no requests
  // left of 50 or more, or a reset more than 10 minutes away; a message naming the minute or the
  // upstream provider wins over the headers.
  final kind = switch (null) {
    _ when says(r'per[- _]?day|daily|requests? a day') => LimitKind.daily,
    _ when says(r'per[- _]?min') => LimitKind.perMinute,
    _ when says(r'upstream') => LimitKind.upstream,
    _
        when (remaining == 0 && limit != null && limit >= 50) ||
            (resetAt != null &&
                resetAt.isAfter(now.add(const Duration(minutes: 10)))) =>
      LimitKind.daily,
    _ when provider != null => LimitKind.upstream,
    _ when limit != null && limit <= 20 => LimitKind.perMinute,
    _ => LimitKind.unknown,
  };
  final rawValue = metadata is Map ? metadata['raw'] : null;
  final raw = rawValue == null
      ? null
      : (rawValue is String ? rawValue : jsonEncode(rawValue));
  return RateLimitEvent(now, model, kind, message,
      provider: provider,
      raw:
          raw == null || raw.length <= 300 ? raw : '${raw.substring(0, 300)} …',
      limit: limit,
      remaining: remaining,
      resetAt: resetAt);
}

/// Keeps at least [spacing] between two sends of every transport sharing it.
final class Pacer {
  Pacer(
      {this.spacing = defaultSpacing,
      Future<void> Function(Duration)? sleep,
      DateTime Function()? clock})
      : _sleep = sleep ?? Future.delayed,
        _clock = clock ?? DateTime.now;

  final Duration spacing;
  final Future<void> Function(Duration) _sleep;
  final DateTime Function() _clock;
  DateTime? _last;

  Future<void> wait() async {
    final last = _last;
    if (last != null) {
      final left = spacing - _clock().difference(last);
      if (left > Duration.zero) await _sleep(left);
    }
    _last = _clock();
  }
}

/// A send the spike refuses before anything leaves the machine, or after a cost or a 402.
final class FreeRunStopped implements Exception {
  const FreeRunStopped(this.reason);

  final String reason;

  @override
  String toString() => 'FreeRunStopped: $reason';
}

/// The chat body for JSON mode (Decision 3): `response_format: {type: json_object}` instead of
/// the strict schema, and the schema appended to the system message after the consumer's
/// instructions; everything else (`provider` included) as the app's client built it.
Map<String, Object?> jsonModeBody(Map<String, Object?> body) {
  final format = body['response_format'];
  if (format is! Map || format['type'] != 'json_schema') return body;
  final schema = (format['json_schema'] as Map)['schema'];
  final messages = [
    for (final m in body['messages']! as List)
      Map<String, Object?>.from(m as Map),
  ];
  final system = messages.firstWhere((m) => m['role'] == 'system');
  system['content'] =
      '${system['content']}\n\n$schemaSentence ${jsonEncode(schema)}';
  return {
    ...body,
    'messages': messages,
    'response_format': const {'type': 'json_object'},
  };
}

/// The eval's transport under the app's client: refuses any model that isn't `:free` and any
/// request without `data_collection: deny` (never sent), rewrites the body for JSON mode,
/// keeps [pacer]'s spacing, retries a 429 after [backoff] (not the daily limit: no retry helps
/// before its reset), keeps the last answer's text for a repair, and stops every later send once
/// a cost was reported or a 402 came.
final class FreeTransport extends http.BaseClient {
  FreeTransport(this._inner,
      {this.jsonMode = true,
      Pacer? pacer,
      this.backoff = defaultBackoff,
      Future<void> Function(Duration)? sleep,
      DateTime Function()? clock,
      this.onRateLimit,
      this.unfence = false,
      this.attemptTimeout = const Duration(seconds: 120)})
      : pacer = pacer ?? Pacer(),
        _sleep = sleep ?? Future.delayed,
        _clock = clock ?? DateTime.now;

  final http.Client _inner;
  final bool jsonMode;
  final Pacer pacer;
  final List<Duration> backoff;
  final Future<void> Function(Duration) _sleep;
  final DateTime Function() _clock;
  final void Function(RateLimitEvent event)? onRateLimit;

  /// Whether an answer that is one JSON object in a Markdown code fence reaches the client
  /// without the fence (the one adapter step JSON mode may need, measured apart: the recorded
  /// shape stays `fenced`). Off: the app's client reads the fenced text as it does today.
  final bool unfence;

  /// Answers whose fence was taken off.
  int unfenced = 0;

  /// Each send's own timeout (the app client's 120 s): the client above gets a long timeout,
  /// so that the back-off waits between the sends don't count against it.
  final Duration attemptTimeout;

  /// Chat requests sent (each retry counts).
  int sent = 0;

  /// Requests refused before sending for a missing `data_collection: deny` (must stay 0).
  int privacyViolations = 0;

  /// The sum of the costs the answers reported (must stay 0).
  double costUsd = 0;

  /// A 402 came (negative balance).
  bool noCredit = false;

  final events = <RateLimitEvent>[];

  // The last chat request (each starts them anew).
  String? lastContent;
  String? lastFinishReason;
  int lastAttemptMs = 0;
  int lastWaitedMs = 0;
  List<LimitKind> lastLimits = [];

  /// Forgets the last request's values (each request and each attempt starts with none).
  void resetLast() {
    lastContent = null;
    lastFinishReason = null;
    lastLimits = [];
    lastWaitedMs = 0;
    lastAttemptMs = 0;
  }

  /// Whether the last request ended on the daily limit.
  bool get lastHitDailyLimit =>
      lastLimits.isNotEmpty && lastLimits.last == LimitKind.daily;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final isChat = request.url.path.endsWith('/chat/completions');
    if (!isChat || request is! http.Request) return _inner.send(request);
    if (costUsd > 0) {
      throw FreeRunStopped('a cost was reported (${costUsd.toString()} USD)');
    }
    if (noCredit) throw const FreeRunStopped('HTTP 402 (no credit)');
    var body = jsonDecode(request.body) as Map<String, Object?>;
    final model = body['model'];
    if (model is! String || !model.endsWith(':free')) {
      throw FreeRunStopped('not a :free model: $model');
    }
    final provider = body['provider'];
    if (provider is! Map || provider['data_collection'] != 'deny') {
      privacyViolations++;
      throw const FreeRunStopped('a request without data_collection: deny');
    }
    if (jsonMode) body = jsonModeBody(body);
    final encoded = jsonEncode(body);
    final secret =
        request.headers['Authorization']?.replaceFirst('Bearer ', '');
    resetLast();
    for (var attempt = 0;; attempt++) {
      await pacer.wait();
      final copy = http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..body = encoded;
      final watch = Stopwatch()..start();
      final http.StreamedResponse response;
      final List<int> bytes;
      try {
        response = await _inner.send(copy).timeout(attemptTimeout);
        bytes = await response.stream.toBytes().timeout(attemptTimeout);
      } finally {
        // A send that timed out counts too, with its own time.
        watch.stop();
        sent++;
        lastAttemptMs = watch.elapsedMilliseconds;
      }
      Map<String, Object?>? decoded;
      try {
        final value = jsonDecode(utf8.decode(bytes));
        if (value is Map<String, Object?>) decoded = value;
      } on FormatException {
        decoded = null;
      }
      final error = decoded?['error'];
      final limited = response.statusCode == 429 ||
          (error is Map && (error['code'] as num?)?.toInt() == 429);
      if (limited) {
        final event =
            classifyRateLimit(model, response.headers, decoded, _clock())
                .redacted(secret);
        events.add(event);
        lastLimits.add(event.kind);
        onRateLimit?.call(event);
        if (event.kind != LimitKind.daily && attempt < backoff.length) {
          lastWaitedMs += lastAttemptMs + backoff[attempt].inMilliseconds;
          await _sleep(backoff[attempt]);
          continue;
        }
      }
      if (response.statusCode == 402) noCredit = true;
      _read(decoded);
      final out = unfence ? _unfenced(decoded) ?? bytes : bytes;
      return http.StreamedResponse(Stream.value(out), response.statusCode,
          headers: response.headers,
          reasonPhrase: response.reasonPhrase,
          request: response.request);
    }
  }

  void _read(Map<String, Object?>? body) {
    if (body == null) return;
    final usage = body['usage'];
    if (usage is Map && usage['cost'] is num) {
      costUsd += (usage['cost'] as num).toDouble();
    }
    final choices = body['choices'];
    if (choices is List && choices.isNotEmpty && choices.first is Map) {
      final choice = choices.first as Map;
      if (choice['finish_reason'] is String) {
        lastFinishReason = choice['finish_reason'] as String;
      }
      final message = choice['message'];
      if (message is Map && message['content'] is String) {
        lastContent = message['content'] as String;
      }
    }
  }

  /// [body] again with the last answer's fence taken off, or null when it had none.
  List<int>? _unfenced(Map<String, Object?>? body) {
    final inner = fencedObject(lastContent);
    if (body == null || inner == null) return null;
    final choice = (body['choices']! as List).first as Map;
    (choice['message']! as Map)['content'] = inner;
    unfenced++;
    return utf8.encode(jsonEncode(body));
  }

  @override
  void close() => _inner.close();
}

/// The JSON object inside a Markdown code fence that is the whole of [content], or null.
String? fencedObject(String? content) {
  final fence = RegExp(r'^```[a-zA-Z]*\s*\n?([\s\S]*?)\n?```$')
      .firstMatch(content?.trim() ?? '');
  if (fence == null) return null;
  final inner = fence.group(1)!.trim();
  try {
    return jsonDecode(inner) is Map ? inner : null;
  } on FormatException {
    return null;
  }
}

// ---------------------------------------------------------------------------------------------
// Schema check and repair (Decision 5).

/// What keeps [value] from matching [schema] (the portable subset: types, required fields,
/// closed objects, enums), as paths with the problem; empty when it matches. At most [cap].
List<String> schemaProblems(Object? value, Map<String, Object?> schema,
    {int cap = 30}) {
  final problems = <String>[];
  void check(Object? v, Map<String, Object?> s, String at) {
    if (problems.length >= cap) return;
    final type = s['type'];
    switch (type) {
      case 'object':
        if (v is! Map) {
          problems.add('$at: an object expected, got ${_kind(v)}');
          return;
        }
        final properties =
            (s['properties'] as Map?)?.cast<String, Object?>() ?? const {};
        for (final key in (s['required'] as List?) ?? const []) {
          if (!v.containsKey(key)) problems.add('$at: "$key" is missing');
        }
        if (s['additionalProperties'] == false) {
          for (final key in v.keys) {
            if (!properties.containsKey(key)) {
              problems.add('$at: "$key" is not in the schema');
            }
          }
        }
        for (final MapEntry(:key, :value) in properties.entries) {
          if (v.containsKey(key)) {
            check(v[key], (value! as Map).cast<String, Object?>(), '$at.$key');
          }
        }
      case 'array':
        if (v is! List) {
          problems.add('$at: a list expected, got ${_kind(v)}');
          return;
        }
        final items = (s['items'] as Map?)?.cast<String, Object?>();
        if (items != null) {
          for (final (i, item) in v.indexed) {
            check(item, items, '$at[$i]');
          }
        }
      case 'string':
        if (v is! String) {
          problems.add('$at: a text expected, got ${_kind(v)}');
          return;
        }
        final values = s['enum'];
        if (values is List && !values.contains(v)) {
          problems.add('$at: "$v" is not one of ${values.join(', ')}');
        }
      case 'number':
        if (v is! num) problems.add('$at: a number expected, got ${_kind(v)}');
      case 'integer':
        if (v is! num || v != v.truncate()) {
          problems.add('$at: a whole number expected, got ${_kind(v)}');
        }
      case 'boolean':
        if (v is! bool) {
          problems.add('$at: true or false expected, got ${_kind(v)}');
        }
    }
  }

  check(value, schema, r'$');
  return problems;
}

String _kind(Object? v) => switch (v) {
      null => 'null',
      String() => 'a text',
      bool() => 'a boolean',
      num() => 'the number $v',
      List() => 'a list',
      Map() => 'an object',
      _ => v.runtimeType.toString(),
    };

/// How an answer's text looks: `json` (one JSON object), `fenced` (in a Markdown code fence),
/// `with text` (an object with text around it), `not json`, `empty`.
String contentShape(String? content) {
  final text = content?.trim() ?? '';
  if (text.isEmpty) return 'empty';
  bool isObject(String s) {
    try {
      return jsonDecode(s) is Map;
    } on FormatException {
      return false;
    }
  }

  if (isObject(text)) return 'json';
  final fence =
      RegExp(r'^```[a-zA-Z]*\s*\n?([\s\S]*?)\n?```$').firstMatch(text);
  if (fence != null && isObject(fence.group(1)!.trim())) return 'fenced';
  final start = text.indexOf('{'), end = text.lastIndexOf('}');
  if (start >= 0 && end > start && isObject(text.substring(start, end + 1))) {
    return 'with text';
  }
  return 'not json';
}

/// The repair round's request: [original] again, with the problems and the answer as text after
/// its parts (cut to the gateway's text limit).
AiRequest repairRequest(
    AiRequest original, String? answer, List<String> problems) {
  final used = original.instructions.length +
      original.parts
          .whereType<AiText>()
          .fold<int>(0, (n, p) => n + p.text.length);
  final head = 'Your last answer did not match the JSON Schema:\n'
      '${problems.map((p) => '- $p').join('\n')}\n'
      'Your last answer was:\n';
  const tail =
      '\nAnswer again with the whole corrected JSON object and nothing else.';
  final room = maxTextCharacters - used - head.length - tail.length - 50;
  var text = answer ?? '(no text)';
  if (text.length > room) text = '${text.substring(0, math.max(0, room))} …';
  return AiRequest(
    slot: original.slot,
    instructions: original.instructions,
    parts: [...original.parts, AiText('$head$text$tail')],
    schemaName: original.schemaName,
    jsonSchema: original.jsonSchema,
    maxOutputTokens: original.maxOutputTokens,
    fieldLimits: original.fieldLimits,
  );
}

// ---------------------------------------------------------------------------------------------
// Requests.

final class _Consent implements ConsentCheck {
  const _Consent();

  @override
  Future<bool> hasCurrentConsent() async => true;
}

final class _Key implements KeyStore {
  const _Key(this._key);

  final String _key;

  @override
  Future<String?> read() async => _key;

  @override
  Future<void> write(String key) => throw UnsupportedError('read only');

  @override
  Future<void> delete() => throw UnsupportedError('read only');
}

final class _Model implements ModelChoice {
  const _Model(this.model);

  final String model;

  @override
  Future<String> modelFor(AiModelSlot slot) async => model;
}

/// One send through the gateway and what came back.
final class Attempt {
  Attempt(this.kind);

  /// `first` or `repair`.
  final String kind;
  int latencyMs = 0;
  int waitedMs = 0;
  List<String> limits = const [];
  String? failure;
  List<String> problems = const [];
  String? shape;
  String? finishReason;
  Map<String, Object?>? json;
  String? content;
  CallRecord record = CallRecord();

  bool get schemaValid => failure == null && json != null && problems.isEmpty;

  Map<String, Object?> toJson() => {
        'kind': kind,
        'latencyMs': latencyMs,
        'waitedMs': waitedMs,
        'rateLimits': limits,
        'status': record.status,
        'failure': failure,
        'error': record.errorMessage,
        'provider': record.provider,
        'providerError': record.providerError,
        'answeredBy': record.answeredBy,
        'finishReason': finishReason ?? record.finishReason,
        'inputTokens': record.inputTokens,
        'outputTokens': record.outputTokens,
        'reasoningTokens': record.reasoningTokens,
        'costUsd': record.costUsd,
        'shape': shape,
        'schemaProblems': problems,
        // The answer's text only when it wasn't one JSON object (for the repair's evidence).
        if (json == null && content != null)
          'content': content!.length > 60000
              ? '${content!.substring(0, 60000)} …'
              : content,
        'answer': json,
      };
}

/// A gateway and transport for one model in one mode.
final class FreeLine {
  FreeLine(String apiKey, this.model,
      {required this.jsonMode,
      required http.Client Function() inner,
      Pacer? pacer,
      Future<void> Function(Duration)? sleep,
      List<Duration> backoff = defaultBackoff,
      bool unfence = false,
      void Function(RateLimitEvent)? onRateLimit}) {
    transport = FreeTransport(inner(),
        jsonMode: jsonMode,
        pacer: pacer,
        sleep: sleep,
        backoff: backoff,
        unfence: unfence,
        onRateLimit: onRateLimit);
    recording = RecordingClient(transport, apiKey);
    gateway = PolicyGateway(
      consent: const _Consent(),
      keys: _Key(apiKey),
      models: _Model(model),
      // The transport times each send out after 120 s (the app's timeout); this one only
      // covers the back-off waits between them (Decision 6: up to 27.5 minutes).
      provider: OpenAiCompatibleProvider(
          http: recording, completionTimeout: outerCompletionTimeout),
    );
  }

  final String model;
  final bool jsonMode;
  late final FreeTransport transport;
  late final RecordingClient recording;
  late final PolicyGateway gateway;

  void close() => recording.close();

  /// One send of [request]; never throws an [AiFailure] (it is recorded).
  Future<Attempt> attempt(AiRequest request, String kind) async {
    final result = Attempt(kind);
    // A request refused before it is sent (beyond the limits) records nothing of the last call.
    transport.resetLast();
    recording.last = CallRecord();
    try {
      final answer = await gateway.complete(request);
      result
        ..json = answer.json
        ..problems = schemaProblems(answer.json, request.jsonSchema);
    } on AiFailure catch (failure) {
      result.failure = failure.runtimeType.toString();
    } on ArgumentError catch (error) {
      result.failure = 'request beyond the limits: ${error.message}';
    }
    final t = transport;
    result
      ..record = recording.last
      ..latencyMs = t.lastAttemptMs
      ..waitedMs = t.lastWaitedMs
      ..limits = [for (final k in t.lastLimits) k.name]
      ..finishReason = t.lastFinishReason
      ..content = t.lastContent
      ..shape = contentShape(t.lastContent);
    if (result.failure == 'AiInvalidOutput') {
      result.problems = [
        if (t.lastFinishReason == 'length')
          'the answer was cut off at the token cap'
        else if (result.shape == 'json')
          'a text in the answer is longer than the app keeps'
        else
          'the answer is not one JSON object (${result.shape})',
      ];
    }
    return result;
  }

  /// The first try and, for an answer that doesn't match the schema, one repair.
  Future<List<Attempt>> withRepair(AiRequest request) async {
    final first = await attempt(request, 'first');
    final repairable = (first.failure == null && first.problems.isNotEmpty) ||
        first.failure == 'AiInvalidOutput';
    if (!repairable) return [first];
    final answer = first.json == null
        ? first.content
        : const JsonEncoder.withIndent(' ').convert(first.json);
    final second =
        await attempt(repairRequest(request, answer, first.problems), 'repair');
    return [first, second];
  }
}

/// The outcome of a call's attempts: `valid first try`, `valid after repair`, `invalid`, or the
/// failure (`failed: <type>`), `pending: rate-limited`, `pending: unavailable`.
String outcomeOf(List<Attempt> attempts) {
  final last = attempts.last;
  if (attempts.first.schemaValid) return 'valid first try';
  if (last.schemaValid) return 'valid after repair';
  final failure = last.failure;
  if (failure == null || failure == 'AiInvalidOutput') return 'invalid';
  if (failure == 'AiRateLimited') return 'pending: rate-limited';
  if (failure == 'AiProviderUnavailable' || failure == 'AiOffline') {
    return 'pending: unavailable';
  }
  return 'failed: $failure';
}

bool isPending(String outcome) => outcome.startsWith('pending');

/// Whether a candidate was refused for the data policy (OpenRouter's 404 "No endpoints found
/// matching your data policy").
bool refusedForPolicy(Attempt attempt) =>
    attempt.failure == 'AiModelUnsupported' &&
    RegExp(r'data policy|data_collection|training', caseSensitive: false)
        .hasMatch(attempt.record.errorMessage ?? '');

/// A probe's verdict in words.
String verdictOf(Attempt a) => switch (a) {
      _ when refusedForPolicy(a) => 'refused (data policy)',
      Attempt(failure: 'AiModelUnsupported') =>
        'unsupported (${a.record.errorMessage ?? 'no endpoint'})',
      Attempt(failure: 'AiRateLimited') =>
        'rate-limited (${a.limits.join(', ')})',
      Attempt(failure: null) when a.problems.isEmpty => 'answered, valid',
      Attempt(failure: null) =>
        'answered, ${a.problems.length} schema problems',
      Attempt(failure: 'AiInvalidOutput') =>
        'answered, not usable (${a.problems.join('; ')})',
      _ => 'failed (${a.failure}: ${a.record.errorMessage ?? ''})',
    };

// ---------------------------------------------------------------------------------------------
// The run (Decisions 2, 5, 6).

/// One measured model: its id and whether it runs in JSON mode (`json_object` with the schema in
/// the instruction) or in the app's strict mode (an entry `<id>#strict`).
typedef FreeModelEntry = ({String id, bool jsonMode});

FreeModelEntry parseModelEntry(String entry) {
  final strict = entry.endsWith('#strict');
  return (
    id: strict ? entry.substring(0, entry.length - '#strict'.length) : entry,
    jsonMode: !strict
  );
}

/// The raw folder name of a model in a mode.
String entryFolder(FreeModelEntry entry) =>
    '${modelSlug(entry.id)}${entry.jsonMode ? '' : '-strict'}';

/// What a run is given.
final class FreeRunConfig {
  FreeRunConfig({
    required this.apiKey,
    required this.models,
    required this.photos,
    required this.run,
    required this.rawRoot,
    this.language = 'de',
    this.withParts = true,
    this.deadline,
    this.passPause = const Duration(minutes: 30),
    this.maxUnavailableTries = 3,
    this.unfence = false,
  });

  final String apiKey;
  final List<FreeModelEntry> models;
  final List<TruthPhoto> photos;

  /// The run's number (1, 2): its own raw folder.
  final int run;

  /// `docs/evaluations/free-models/raw`.
  final String rawRoot;
  final String language;
  final bool withParts;

  /// Pending calls are tried again in later passes until this time (Decision 6: up to a day).
  final DateTime? deadline;
  final Duration passPause;

  /// A call that failed for an unavailable provider is tried this often across passes.
  final int maxUnavailableTries;

  /// A fenced JSON answer reaches the app's client without its fence ([FreeTransport.unfence]).
  final bool unfence;
}

/// What a run did.
final class FreeRunSummary {
  int sent = 0;
  int privacyViolations = 0;
  double costUsd = 0;
  bool noCredit = false;
  String? stopped;
  int passes = 0;
  int pending = 0;
  final events = <RateLimitEvent>[];
}

/// One planned call.
final class _Planned {
  _Planned(this.file, this.request, this.meta);

  final File file;
  final AiRequest request;
  final Map<String, Object?> meta;
}

const _encoder = JsonEncoder.withIndent('  ');

/// Runs the scans (six photos) and the parts requests (every expected actor, cut out as the app
/// cuts it, on white) for every model of [config], pass after pass until nothing is pending or
/// the deadline passed. Each call is written at once to
/// `<rawRoot>/<model>/run-<n>/<photo>.json` (`<photo>-parts-<actor>.json`), so an interrupted
/// run resumes where it stopped (finished calls are kept).
Future<FreeRunSummary> runFreeModels(FreeRunConfig config,
    {required http.Client Function() inner,
    Pacer? pacer,
    Future<void> Function(Duration)? sleep,
    List<Duration> backoff = defaultBackoff,
    DateTime Function()? clock,
    void Function(RateLimitEvent event)? onRateLimit,
    void Function(String line)? progress}) async {
  final say = progress ?? (_) {};
  final now = clock ?? DateTime.now;
  final wait = sleep ?? Future.delayed;
  final shared = pacer ?? Pacer();
  final summary = FreeRunSummary();
  final photos = [for (final p in config.photos) PreparedPhoto(p)];
  final cutouts = <String, List<Cutout>>{};
  if (config.withParts) {
    for (final p in photos) {
      cutouts[p.truth.name] =
          await cutoutsWithFallback(p, config.language, say: say);
    }
  }

  List<_Planned> plan(FreeModelEntry entry) {
    final dir = '${config.rawRoot}/${entryFolder(entry)}/run-${config.run}';
    return [
      for (final p in photos)
        _Planned(File('$dir/${p.truth.name}.json'),
            scanRequest(p.sent, config.language), {
          'kind': 'scan',
          'photo': p.truth.name,
        }),
      if (config.withParts)
        for (final p in photos)
          for (final c in cutouts[p.truth.name]!)
            _Planned(
                File('$dir/${p.truth.name}-parts-${c.actor}.json'),
                partsRequest(c.sent, config.language,
                    name: c.name, what: c.what),
                {
                  'kind': 'parts',
                  'photo': p.truth.name,
                  'actor': c.actor,
                  'longSidePx': c.longSide,
                  'cutFrom': c.cutFrom,
                }),
    ];
  }

  /// Whether [file] holds a finished call (or one out of tries).
  bool done(File file) {
    if (!file.existsSync()) return false;
    final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final outcome = json['outcome'] as String? ?? '';
    if (!isPending(outcome)) return true;
    return outcome == 'pending: unavailable' &&
        ((json['tries'] as num?)?.toInt() ?? 0) >= config.maxUnavailableTries;
  }

  for (var pass = 1;; pass++) {
    summary.passes = pass;
    var pending = 0;
    final lines = {
      for (final entry in config.models)
        entry: FreeLine(config.apiKey, entry.id,
            jsonMode: entry.jsonMode,
            inner: inner,
            pacer: shared,
            sleep: sleep,
            backoff: backoff,
            unfence: config.unfence, onRateLimit: (e) {
          say('  429 ${e.kind.name} ${e.model}: '
              '${e.message.length > 120 ? e.message.substring(0, 120) : e.message}');
          onRateLimit?.call(e);
        }),
    };
    // The models' calls in turn (one request at a time), so a model its provider keeps
    // refusing doesn't hold the others up for the whole pass.
    final plans = {for (final entry in config.models) entry: plan(entry)};
    final longest = plans.values.fold(0, (n, p) => math.max(n, p.length));
    final calls = [
      for (var i = 0; i < longest; i++)
        for (final entry in config.models)
          if (i < plans[entry]!.length) (entry, plans[entry]![i]),
    ];
    try {
      for (final (entry, call) in calls) {
        final line = lines[entry]!;
        if (done(call.file)) continue;
        final previous = call.file.existsSync()
            ? jsonDecode(call.file.readAsStringSync()) as Map<String, Object?>
            : null;
        final tries = ((previous?['tries'] as num?)?.toInt() ?? 0) + 1;
        final attempts = await line.withRepair(call.request);
        final outcome = outcomeOf(attempts);
        final valid = outcome.startsWith('valid');
        final answer = valid ? attempts.last.json : null;
        Map<String, Object?>? parsed;
        String? parseFailure;
        // Invalid answers that are JSON objects: what the app's lenient parser would keep.
        final lenient =
            answer ?? attempts.reversed.map((a) => a.json).nonNulls.firstOrNull;
        if (lenient != null) {
          try {
            parsed = call.meta['kind'] == 'scan'
                ? analysisJson(parseScan(lenient,
                    model: attempts.last.record.answeredBy ?? entry.id,
                    language: config.language))
                : partsJson(parseParts(lenient,
                    model: attempts.last.record.answeredBy ?? entry.id,
                    language: config.language));
          } on AnalysisFailure catch (failure) {
            parseFailure = failure.runtimeType.toString();
          }
        }
        call.file
          ..parent.createSync(recursive: true)
          ..writeAsStringSync('${_encoder.convert({
                'model': entry.id,
                'mode': entry.jsonMode ? 'json_object' : 'json_schema',
                if (config.unfence) 'unfence': true,
                'run': config.run,
                ...call.meta,
                'at': now().toUtc().toIso8601String(),
                'tries': tries,
                'outcome': outcome,
                'answeredBy': attempts.last.record.answeredBy,
                // The answer the app would use (valid ones only), as `ai-scan/` keeps it.
                'raw': answer,
                'parsed': parsed,
                if (parseFailure != null) 'parseFailure': parseFailure,
                'attempts': [for (final a in attempts) a.toJson()],
              })}\n');
        say('${entry.id}${entry.jsonMode ? '' : ' (strict)'} · '
            '${call.meta['photo']}${call.meta['actor'] == null ? '' : ' #${call.meta['actor']}'} '
            '${call.meta['kind']}: $outcome'
            '${valid ? '' : ' (${attempts.last.failure ?? attempts.last.problems.take(2).join('; ')})'}'
            ' ${(attempts.fold<int>(0, (n, a) => n + a.latencyMs) / 1000).toStringAsFixed(1)} s');
        if (isPending(outcome)) pending++;
        if (line.transport.lastHitDailyLimit) {
          final reset = line.transport.events.last.resetAt;
          throw FreeRunStopped(
              'daily limit of free requests (resets ${reset?.toIso8601String() ?? 'at 00:00 UTC'})');
        }
        if (line.transport.costUsd > 0) {
          throw const FreeRunStopped('a cost was reported');
        }
        if (line.transport.noCredit) {
          throw const FreeRunStopped('HTTP 402 (no credit)');
        }
      }
    } on FreeRunStopped catch (stop) {
      summary.stopped = stop.reason;
    } finally {
      for (final line in lines.values) {
        summary
          ..sent += line.transport.sent
          ..privacyViolations += line.transport.privacyViolations
          ..costUsd += line.transport.costUsd
          ..noCredit = summary.noCredit || line.transport.noCredit;
        summary.events.addAll(line.transport.events);
        line.close();
      }
    }
    summary.pending = pending;
    if (summary.stopped != null || pending == 0) break;
    final deadline = config.deadline;
    if (deadline == null || now().add(config.passPause).isAfter(deadline)) {
      break;
    }
    say('Pass $pass: $pending pending; next pass in ${config.passPause}');
    await wait(config.passPause);
  }
  return summary;
}

/// The expected actors cut out as the app cuts them (`actorCutouts`), and for an actor without
/// a cut its expected box cut from the sheet on white (so every actor gets a parts request).
Future<List<Cutout>> cutoutsWithFallback(PreparedPhoto photo, String language,
    {required void Function(String) say}) async {
  final cut = await actorCutouts(photo, language, say: say);
  final byActor = {for (final c in cut) c.actor: c};
  return [
    for (final (n, actor) in photo.truth.actors.indexed)
      byActor[n] ??
          (
            actor: n,
            sent: actorCrop(photo.straightened, actor.box),
            longSide: 0,
            cutFrom: 'expected box from the sheet (no cut)',
            name: null,
            what: actor.name,
            box: NormRect(
                actor.box.x0, actor.box.y0, actor.box.x1, actor.box.y1),
          ),
  ];
}

// ---------------------------------------------------------------------------------------------
// Probes.

/// One candidate's probes.
final class ProbeResult {
  ProbeResult(this.candidate);

  final FreeCandidate candidate;
  Attempt? image, text, strict;

  Map<String, Object?> toJson() => {
        'id': candidate.id,
        if (image != null) 'imageProbe': verdictOf(image!),
        if (text != null) 'textProbe': verdictOf(text!),
        if (strict != null) 'strictProbe': verdictOf(strict!),
        'attempts': {
          if (image != null) 'image': image!.toJson(),
          if (text != null) 'text': text!.toJson(),
          if (strict != null) 'strict': strict!.toJson(),
        },
      };
}

/// The probes of Decision 1: per free candidate with image input the app's scan request on
/// [syntheticDrawing] in JSON mode (and in the app's strict mode when it lists structured
/// outputs and answered), and per candidate a text-only request; all with `data_collection:
/// deny`. Only `:free` slugs are sent.
Future<List<ProbeResult>> probeCandidates(
    String apiKey, List<FreeCandidate> candidates,
    {required http.Client Function() inner,
    Pacer? pacer,
    Future<void> Function(Duration)? sleep,
    List<Duration> backoff = defaultBackoff,
    void Function(RateLimitEvent event)? onRateLimit,
    void Function(ProbeResult result)? onResult,
    void Function(String line)? progress}) async {
  final say = progress ?? (_) {};
  final shared = pacer ?? Pacer();
  final drawing = aiImageSync(syntheticDrawing(), maxLongSide: scanMaxLongSide);
  final results = <ProbeResult>[];
  for (final candidate in candidates) {
    final result = ProbeResult(candidate);
    results.add(result);
    if (!candidate.id.endsWith(':free')) {
      say('${candidate.id}: not a :free slug, listed only');
      onResult?.call(result);
      continue;
    }
    FreeLine line(bool jsonMode) => FreeLine(apiKey, candidate.id,
        jsonMode: jsonMode,
        inner: inner,
        pacer: shared,
        sleep: sleep,
        backoff: backoff,
        onRateLimit: onRateLimit);
    final json = line(true);
    try {
      if (candidate.takesImages) {
        result.image = await json.attempt(scanRequest(drawing, 'en'), 'probe');
        say('${candidate.id} image: ${verdictOf(result.image!)}');
      }
      result.text = await json.attempt(textProbeRequest(), 'probe');
      say('${candidate.id} text: ${verdictOf(result.text!)}');
      if (candidate.takesImages &&
          candidate.strictSchema &&
          result.image?.failure == null) {
        final strict = line(false);
        try {
          result.strict =
              await strict.attempt(scanRequest(drawing, 'en'), 'probe');
          say('${candidate.id} strict: ${verdictOf(result.strict!)}');
        } finally {
          strict.close();
        }
        if (strict.transport.costUsd > 0 || strict.transport.noCredit) {
          onResult?.call(result);
          throw FreeRunStopped(
              'cost or 402 in the strict probe of ${candidate.id}');
        }
      }
    } finally {
      json.close();
    }
    // Each candidate's probes are handed over at once, so an interrupted pass keeps them.
    onResult?.call(result);
    if (json.transport.costUsd > 0 || json.transport.noCredit) {
      throw FreeRunStopped('cost or 402 in the probe of ${candidate.id}');
    }
  }
  return results;
}

Map<String, Object?>? _candidate(Map<String, Object?> candidates, String id) {
  for (final c in (candidates['candidates'] as List?) ?? const []) {
    if (c is Map<String, Object?> && c['id'] == id) return c;
  }
  return null;
}

/// Whether [entry]'s probe on the synthetic drawing (the strict one for the app's strict mode)
/// answered under `data_collection: deny` in `candidates.json` ([candidates]): the gate before
/// any test photo goes to the model (Decision 1).
bool probeAnswered(Map<String, Object?> candidates, FreeModelEntry entry) {
  final probes = _candidate(candidates, entry.id)?['probes'];
  if (probes is! Map) return false;
  final verdict = probes[entry.jsonMode ? 'imageProbe' : 'strictProbe'];
  return verdict is String && verdict.startsWith('answered');
}

/// Whether [id]'s probes didn't decide (rate-limited or unavailable): it is probed again.
bool probeUndecided(Map<String, Object?> candidates, String id) {
  final probes = _candidate(candidates, id)?['probes'];
  if (probes is! Map) return true;
  final verdict = probes['imageProbe'] ?? probes['textProbe'];
  return verdict is! String ||
      verdict.startsWith('rate-limited') ||
      verdict.startsWith('failed');
}

/// The key's usage and free-tier fields from `GET /key` (no label, nothing identifying).
Future<Map<String, Object?>> keyStatus(
    http.Client client, String apiKey) async {
  final response = await client.get(
      openRouterBaseUrl.replace(path: '${openRouterBaseUrl.path}/key'),
      headers: {'Authorization': 'Bearer $apiKey'});
  final body = jsonDecode(utf8.decode(response.bodyBytes));
  final data = body is Map ? body['data'] : null;
  if (data is! Map) return {'status': response.statusCode};
  return {
    for (final key in [
      'usage',
      'usage_daily',
      'limit',
      'limit_remaining',
      'is_free_tier',
      'free_model_daily_requests',
      'rate_limit',
    ])
      if (data.containsKey(key)) key: data[key],
  };
}

// ---------------------------------------------------------------------------------------------
// Scores (Decision 4) from the raw files.

/// One recorded call.
final class FreeRecord {
  FreeRecord(this.json);

  final Map<String, Object?> json;
  String get model => json['model']! as String;
  String get mode => json['mode']! as String;
  int get run => (json['run']! as num).toInt();
  String get kind => json['kind']! as String;
  String get photo => json['photo']! as String;
  int? get actor => (json['actor'] as num?)?.toInt();
  String get outcome => json['outcome']! as String;
  bool get valid => outcome.startsWith('valid');
  bool get validFirst => outcome == 'valid first try';
  List<Map<String, Object?>> get attempts => [
        for (final a in json['attempts']! as List)
          (a as Map).cast<String, Object?>()
      ];

  /// The time a family waits: the sends' own times, without rate-limit waits.
  int get latencyMs =>
      attempts.fold(0, (n, a) => n + ((a['latencyMs'] as num?)?.toInt() ?? 0));
  int get waitedMs =>
      attempts.fold(0, (n, a) => n + ((a['waitedMs'] as num?)?.toInt() ?? 0));
  Map<String, Object?>? get raw =>
      (json['raw'] as Map?)?.cast<String, Object?>();

  DrawingAnalysis? get scan =>
      raw == null ? null : parseScan(raw!, model: model, language: 'de');
  FigureParts? get parts =>
      raw == null ? null : parseParts(raw!, model: model, language: 'de');

  /// A label for the model in its mode and run.
  String get line => '$model${mode == 'json_object' ? '' : ' (strict)'}'
      '${json['unfence'] == true ? ' (fence off)' : ''} · run $run';
}

/// Every call recorded under [rawRoot] (`<model>/run-<n>/*.json`).
List<FreeRecord> loadRecords(String rawRoot) {
  final root = Directory(rawRoot);
  if (!root.existsSync()) return const [];
  return [
    for (final file
        in root.listSync(recursive: true).whereType<File>().toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      if (file.path.endsWith('.json') && file.path.contains('/run-'))
        FreeRecord(jsonDecode(file.readAsStringSync()) as Map<String, Object?>),
  ];
}

/// Whether a figure's tags are as the scan format asks: fixed-list words from their lists, open
/// words lowercase English-looking (ASCII letters, one or two words; read by eye as well). The
/// light and glow words may be missing: this spike's answers were recorded with scan format 2,
/// before they were asked (plan glow-tags).
bool tagsAsAsked(Object? tags) {
  if (tags is! Map) return false;
  for (final category in TagCategory.figureCategories) {
    final words = tags[category.name];
    if (words == null && TagCategory.lightCategories.contains(category)) {
      continue;
    }
    if (words is! List) return false;
    for (final word in words) {
      if (word is! String) return false;
      final fixed = category.fixedWords;
      if (fixed != null) {
        if (!fixed.contains(word)) return false;
      } else if (!RegExp(r'^[a-z]+( [a-z]+)?$').hasMatch(word)) {
        return false;
      }
    }
  }
  return true;
}

/// The scores of one model line (model, mode, run).
final class LineScore {
  LineScore(this.line, this.scans, this.parts, List<TruthPhoto> truths) {
    for (final record in scans) {
      final truth = truths.firstWhere((t) => t.name == record.photo);
      final score = PhotoScore(truth, record.valid ? record.scan : null);
      photoScores.add(score);
      final figures = (record.raw?['figures'] as List?) ?? const [];
      for (final f in figures) {
        if (f is! Map) continue;
        tagFigures++;
        if (tagsAsAsked(f['tags'])) tagsOk++;
      }
      final analysis = score.analysis;
      if (analysis == null) continue;
      for (final MapEntry(key: t, value: (a, _)) in score.matchOf.entries) {
        if (t >= truth.actors.length) continue;
        matchedActors++;
        final name = analysis.figures[a].name;
        if (name == null || name.trim().isEmpty) unnamed++;
      }
    }
  }

  final String line;
  final List<FreeRecord> scans, parts;
  final photoScores = <PhotoScore>[];
  int tagFigures = 0, tagsOk = 0, matchedActors = 0, unnamed = 0;

  int sum(int Function(PhotoScore) f) =>
      photoScores.fold(0, (a, p) => a + f(p));
  int get actors => sum((p) => p.actors);
  int get actors05 => sum((p) => p.actors05);
  int get actors03 => sum((p) => p.actors03);
  int get roleChecks => sum((p) => p.roleChecks);
  int get roleAgreements => sum((p) => p.roleAgreements);
  double get meanIou {
    final all = photoScores.expand((p) => p.ious).toList();
    return all.isEmpty ? 0 : all.reduce((a, b) => a + b) / all.length;
  }

  double get meanScanSeconds => scans.isEmpty
      ? 0
      : scans.fold<int>(0, (n, r) => n + r.latencyMs) / scans.length / 1000;

  /// The bars of Decision 4 that can be read from the calls (Q7, the cut assist, is measured
  /// apart); each with whether it is met.
  Map<String, bool> get bars => {
        'Q1 scans valid 6/6': scans.length == 6 && scans.every((r) => r.valid),
        'Q2 actors @0.5 ≥ 16, @0.3 ≥ 17': actors05 >= 16 && actors03 >= 17,
        'Q3 roles ≥ 90 %': roleChecks > 0 && roleAgreements / roleChecks >= 0.9,
        'Q4 unnamed ≤ 1/3': matchedActors > 0 && unnamed * 3 <= matchedActors,
        'Q5 tags ≥ 90 %': tagFigures > 0 && tagsOk / tagFigures >= 0.9,
        'Q6 parts valid ≥ 16/18': parts.where((r) => r.valid).length >= 16,
        'Q8 scan time ≤ 20 s': meanScanSeconds <= 20,
      };
}

String _pct(int n, int of) => of == 0 ? '–' : '${(100 * n / of).round()} %';
String _cell(String? text) =>
    (text ?? '–').replaceAll('|', '\\|').replaceAll('\n', ' ');
double _mean(Iterable<num> v) =>
    v.isEmpty ? 0 : v.fold<double>(0, (s, x) => s + x) / v.length;

/// The tables of the report from the raw files (scan, parts, bars, rate limits, answer shapes)
/// and a details file with every figure, for reading names and tags by eye.
({String tables, String details}) freeTables(
    String rawRoot, List<TruthPhoto> truths) {
  final records = loadRecords(rawRoot);
  final lines = <String, List<FreeRecord>>{};
  for (final r in records) {
    (lines[r.line] ??= []).add(r);
  }
  final scores = [
    for (final MapEntry(key: line, value: rs) in lines.entries)
      LineScore(
          line,
          [
            for (final r in rs)
              if (r.kind == 'scan') r
          ],
          [
            for (final r in rs)
              if (r.kind == 'parts') r
          ],
          truths),
  ];
  Map<String, int> count(Iterable<String> keys) {
    final m = <String, int>{};
    for (final k in keys) {
      m[k] = (m[k] ?? 0) + 1;
    }
    return m;
  }

  String counts(Map<String, int> m) => m.isEmpty
      ? 'none'
      : m.entries.map((e) => '${e.key} ${e.value}').join(', ');
  final out = StringBuffer()
    ..writeln('## Scan')
    ..writeln()
    ..writeln(
        '| Model · run | Valid first try | Valid after repair | Actors @0.5 | '
        'Actors @0.3 | Items @0.5 | Items @0.3 | Mean IoU | Unmatched | Roles | '
        'Unnamed actors | Tags as asked | Time mean / max | Outcomes |')
    ..writeln('|---|---|---|---|---|---|---|---|---|---|---|---|---|---|');
  for (final s in scores) {
    if (s.scans.isEmpty) continue;
    final times = [for (final r in s.scans) r.latencyMs / 1000];
    out.writeln(
        '| `${s.line}` | ${s.scans.where((r) => r.validFirst).length}/${s.scans.length} | '
        '${s.scans.where((r) => r.valid).length}/${s.scans.length} | '
        '${s.actors05}/${s.actors} (${_pct(s.actors05, s.actors)}) | '
        '${s.actors03}/${s.actors} (${_pct(s.actors03, s.actors)}) | '
        '${s.sum((p) => p.items05)}/${s.sum((p) => p.items)} | '
        '${s.sum((p) => p.items03)}/${s.sum((p) => p.items)} | '
        '${s.meanIou.toStringAsFixed(2)} | '
        '${s.sum((p) => p.unmatched)}/${s.sum((p) => p.answered)} | '
        '${s.roleAgreements}/${s.roleChecks} (${_pct(s.roleAgreements, s.roleChecks)}) | '
        '${s.unnamed}/${s.matchedActors} | '
        '${s.tagsOk}/${s.tagFigures} (${_pct(s.tagsOk, s.tagFigures)}) | '
        '${_mean(times).toStringAsFixed(1)} s / ${(times.isEmpty ? 0 : times.reduce(math.max)).toStringAsFixed(1)} s | '
        '${counts(count(s.scans.map((r) => r.outcome)))} |');
  }
  out
    ..writeln()
    ..writeln('## Parts (cut-out figures on white)')
    ..writeln()
    ..writeln(
        '| Model · run | Valid first try | Valid after repair | Parts per figure | '
        'Without box / attach outside / broken links | Time mean | Outcomes |')
    ..writeln('|---|---|---|---|---|---|---|');
  for (final s in scores) {
    if (s.parts.isEmpty) continue;
    final valid = [
      for (final r in s.parts)
        if (r.valid) r.parts!
    ];
    int defect(bool Function(PartFinding) f) =>
        valid.fold(0, (n, p) => n + p.parts.where(f).length);
    out.writeln(
        '| `${s.line}` | ${s.parts.where((r) => r.validFirst).length}/${s.parts.length} | '
        '${s.parts.where((r) => r.valid).length}/${s.parts.length} | '
        '${_mean(valid.map((p) => p.parts.length)).toStringAsFixed(1)} | '
        '${defect((p) => p.box == null)} / ${defect((p) => p.extras.containsKey('attach'))} / '
        '${defect((p) => p.extras.containsKey('attachedTo'))} | '
        '${_mean(s.parts.map((r) => r.latencyMs / 1000)).toStringAsFixed(1)} s | '
        '${counts(count(s.parts.map((r) => r.outcome)))} |');
  }
  out
    ..writeln()
    ..writeln('## Bars (Decision 4; Q7 from the cut assist check)')
    ..writeln()
    ..writeln(
        '| Model · run | ${scores.isEmpty ? '' : scores.first.bars.keys.join(' | ')} |')
    ..writeln(
        '|---|${scores.isEmpty ? '' : scores.first.bars.keys.map((_) => '---|').join()}');
  for (final s in scores) {
    out.writeln(
        '| `${s.line}` | ${s.bars.values.map((ok) => ok ? 'yes' : '**no**').join(' | ')} |');
  }
  out
    ..writeln()
    ..writeln('## Sends, rate limits and answer shapes')
    ..writeln()
    ..writeln(
        '| Model · run | Sends (with retries) | 429 by kind | Waited on limits | '
        'Repairs | First answers\' shape | Cut off | Failures (last attempt) |')
    ..writeln('|---|---|---|---|---|---|---|---|');
  for (final s in scores) {
    final all = [...s.scans, ...s.parts];
    final attempts = [for (final r in all) ...r.attempts];
    final limits = [
      for (final a in attempts)
        ...((a['rateLimits'] as List?) ?? const []).cast<String>()
    ];
    final sends = attempts.length + limits.length;
    out.writeln('| `${s.line}` | $sends | ${counts(count(limits))} | '
        '${(all.fold<int>(0, (n, r) => n + r.waitedMs) / 60000).toStringAsFixed(1)} min | '
        '${attempts.where((a) => a['kind'] == 'repair').length} | '
        '${counts(count([
          for (final r in all) '${r.attempts.first['shape']}'
        ]))} | '
        '${attempts.where((a) => a['finishReason'] == 'length').length} | '
        '${counts(count([
          for (final r in all)
            if (!r.valid) '${r.attempts.last['failure'] ?? 'schema'}'
        ]))} |');
  }
  out
    ..writeln()
    ..writeln('## Schema problems (first tries)')
    ..writeln();
  for (final s in scores) {
    final problems = count([
      for (final r in [...s.scans, ...s.parts])
        for (final p
            in ((r.attempts.first['schemaProblems'] as List?) ?? const []))
          '$p'.replaceAll(RegExp(r'\[\d+\]'), '[]')
    ]);
    if (problems.isEmpty) continue;
    out.writeln(
        '- `${s.line}`: ${problems.entries.take(12).map((e) => '${_cell(e.key)} (${e.value}×)').join('; ')}');
  }

  final details = StringBuffer();
  for (final truth in truths) {
    details
      ..writeln('### ${truth.name}')
      ..writeln()
      ..writeln(
          'Expected: actors ${truth.actors.map((a) => a.name).join(', ')}; items '
          '${truth.items.map((i) => '${i.name} (${i.kind})').join(', ')}.')
      ..writeln();
    for (final s in scores) {
      final record = s.scans.where((r) => r.photo == truth.name).firstOrNull;
      final score =
          s.photoScores.where((p) => p.photo.name == truth.name).firstOrNull;
      final a = score?.analysis;
      if (record == null || a == null || score == null) {
        details.writeln('- `${s.line}`: ${record?.outcome ?? 'not run'}');
        continue;
      }
      final targets = [...truth.actors, ...truth.items];
      final matched = {
        for (final MapEntry(key: t, value: (i, iou)) in score.matchOf.entries)
          i: '${targets[t].name} (${iou.toStringAsFixed(2)})'
      };
      details.writeln(
          '- `${s.line}` (${record.outcome}): «${_cell(a.drawing.title)}» · '
          '${_cell(a.drawing.setting)} · ${a.drawing.tags.prefixed.join(', ')}');
      for (final (i, f) in a.figures.indexed) {
        details.writeln(
            '  - ${_cell(f.what)} · ${_cell(f.name)} · ${f.role?.name ?? '–'} · '
            '${matched[i] ?? (f.box == null ? 'no box' : 'no match')} · ${f.tags.prefixed.join(', ')}');
      }
    }
    details.writeln();
    for (final (n, actor) in truth.actors.indexed) {
      details.writeln('Parts of #$n ${actor.name}:');
      for (final s in scores) {
        final r = s.parts
            .where((r) => r.photo == truth.name && r.actor == n)
            .firstOrNull;
        if (r == null) continue;
        final p = r.valid ? r.parts : null;
        details.writeln(
            '- `${s.line}`: ${p == null ? r.outcome : p.parts.map((x) => '${x.label ?? '?'} (${x.link?.name ?? '?'} → ${x.attachedTo == null ? 'body' : p.parts[x.attachedTo!].label ?? '#${x.attachedTo}'})').join('; ')}');
      }
      details.writeln();
    }
  }
  return (tables: out.toString(), details: details.toString());
}
