// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/imaging/opencv_ai_image.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/cut_assist.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../support/test_photos.dart';

// The AI scan's evaluation (plan ai-scan-contract, Decision 7): the scan request and its parser
// on the test photos for several vision models, measured against expected.json, then the
// parts request on every expected actor, drawn as overlays for the owner. The requests go through
// the app's own gateway (`PolicyGateway`: kid-safe preamble, limits, output check) and client
// (`OpenAiCompatibleProvider`: `data_collection: deny`), with the key from the environment only; it is
// never written to a file, a report or a log.

/// What the run is given.
final class EvalConfig {
  EvalConfig({
    required this.apiKey,
    required this.models,
    required this.photos,
    this.budgetUsd = 2.0,
    this.language = 'de',
    this.withParts = true,
    this.partsOnCutouts = false,
    this.minValidForParts = 4,
    required this.reportPath,
    required this.rawDir,
    required this.overlayDir,
    this.concurrency = 4,
  });

  final String apiKey;
  final List<String> models;
  final List<TruthPhoto> photos;
  final double budgetUsd;
  final String language;
  final bool withParts;

  /// Parts only (no scans), on each expected actor's cut-out figure on white as the app sends
  /// it (plan figure-parts: `PartsInput` from the stored sprite, laid on white and scaled by
  /// the analyzer), instead of the box cut from the sheet.
  final bool partsOnCutouts;

  /// Valid scan answers a model needs before it gets the parts requests.
  final int minValidForParts;
  final String reportPath;
  final String rawDir;
  final String overlayDir;

  /// Models run side by side (each model's requests one after another), so the budget may be
  /// passed by at most this many requests.
  final int concurrency;
}

/// The models of `test/eval/ai_scan_models.json`, or of [override] (comma-separated). An entry
/// `<model>@<effort>` runs the model with that reasoning effort (OpenRouter's `reasoning.effort`,
/// sent by the app's client as `assets/ai_access/models.json` would set it); the same model may
/// appear with several efforts.
List<String> evalModels({String? override, String? file}) {
  if (override != null && override.trim().isNotEmpty) {
    return [
      for (final id in override.split(','))
        if (id.trim().isNotEmpty) id.trim(),
    ];
  }
  final json = jsonDecode(
          File(file ?? 'test/eval/ai_scan_models.json').readAsStringSync())
      as Map<String, Object?>;
  return [
    for (final model in json['models']! as List)
      if ((model as Map<String, Object?>)['effort'] case final String effort)
        '${model['id']}@$effort'
      else
        model['id']! as String,
  ];
}

/// The model id of an entry of [evalModels] (without its `@<effort>`).
String modelIdOf(String entry) => entry.split('@').first;

/// The reasoning effort of an entry of [evalModels], or null (the provider's default).
String? effortOf(String entry) {
  final at = entry.indexOf('@');
  return at < 0 ? null : entry.substring(at + 1);
}

/// A model id as a folder name.
String modelSlug(String model) =>
    model.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-');

/// Free models qualify only if a provider serves them with `data_collection: deny`.
bool isFree(String model) => modelIdOf(model).endsWith(':free');

// ---------------------------------------------------------------------------------------------
// Transport: the app's client on a recording HTTP client.

/// What one request reported, read from the provider's response (never the answer text).
final class CallRecord {
  int? status;
  String? errorMessage;
  String? finishReason;
  int inputTokens = 0;
  int outputTokens = 0;
  int? reasoningTokens;
  double? costUsd;
  String? answeredBy;

  /// The provider OpenRouter routed to (`provider` of an answer, `error.metadata.provider_name`
  /// of an error).
  String? provider;

  /// The provider's own error (`error.metadata.raw`), key redacted.
  String? providerError;
}

/// An HTTP client that records the metadata of the last chat completion (status, error message
/// with the key redacted, finish reason, tokens, cost) and checks the privacy field of every
/// OpenRouter request.
final class RecordingClient extends http.BaseClient {
  RecordingClient(this._inner, this._apiKey);

  final http.Client _inner;
  final String _apiKey;
  CallRecord last = CallRecord();
  int privacyViolations = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final isChat = request.url.path.endsWith('/chat/completions');
    if (isChat && request is http.Request) {
      final body = jsonDecode(request.body) as Map<String, Object?>;
      final provider = body['provider'];
      if (provider is! Map || provider['data_collection'] != 'deny') {
        privacyViolations++;
      }
      last = CallRecord();
    }
    final response = await _inner.send(request);
    if (!isChat) return response;
    final bytes = await response.stream.toBytes();
    _record(response.statusCode, bytes);
    return http.StreamedResponse(Stream.value(bytes), response.statusCode,
        headers: response.headers,
        reasonPhrase: response.reasonPhrase,
        request: response.request);
  }

  void _record(int status, List<int> bytes) {
    final record = last..status = status;
    Object? body;
    try {
      body = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      body = null;
    }
    if (body is! Map) return;
    void readError(Object? error) {
      if (error is! Map) return;
      if (error['message'] is String) {
        record.errorMessage =
            (error['message'] as String).replaceAll(_apiKey, '<key>');
      }
      final metadata = error['metadata'];
      if (metadata is! Map) return;
      if (metadata['provider_name'] is String) {
        record.provider = metadata['provider_name'] as String;
      }
      final raw = metadata['raw'];
      if (raw != null) {
        record.providerError = (raw is String ? raw : jsonEncode(raw))
            .replaceAll(_apiKey, '<key>');
      }
    }

    readError(body['error']);
    if (body['model'] is String) record.answeredBy = body['model'] as String;
    if (body['provider'] is String) {
      record.provider = body['provider'] as String;
    }
    final choices = body['choices'];
    if (choices is List && choices.isNotEmpty && choices.first is Map) {
      final choice = choices.first as Map;
      final reason = choice['finish_reason'];
      if (reason is String) record.finishReason = reason;
      readError(choice['error']);
    }
    final usage = body['usage'];
    if (usage is Map) {
      record.inputTokens = (usage['prompt_tokens'] as num?)?.toInt() ?? 0;
      record.outputTokens = (usage['completion_tokens'] as num?)?.toInt() ?? 0;
      record.costUsd = (usage['cost'] as num?)?.toDouble();
      final details = usage['completion_tokens_details'];
      if (details is Map && details['reasoning_tokens'] is num) {
        record.reasoningTokens = (details['reasoning_tokens'] as num).toInt();
      }
    }
  }

  @override
  void close() => _inner.close();
}

/// A provider that keeps the record of its last send itself: an evaluation's adapter for
/// another API than OpenRouter (`AnthropicProvider`), where [RecordingClient] can't read the
/// answers.
abstract interface class RecordingProvider implements AiProvider {
  CallRecord get last;
  void close();
}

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

// ---------------------------------------------------------------------------------------------
// Results.

/// One request's outcome.
final class Call {
  Call({
    required this.model,
    required this.photo,
    this.actor,
    required this.latencyMs,
    required this.record,
    this.failure,
    this.raw,
  });

  final String model;
  final String photo;

  /// For a parts request: the actor's index in the photo's ground truth.
  final int? actor;
  final int latencyMs;
  final CallRecord record;

  /// The failure's type name (`AnalysisInvalidOutput`, …), or `skipped: budget`.
  final String? failure;

  /// The answer as the gateway returned it (checked JSON), when there was one.
  final Map<String, Object?>? raw;
  DrawingAnalysis? scan;
  FigureParts? parts;

  /// For a parts request on a cut-out ([EvalConfig.partsOnCutouts]): the image sent, its
  /// figure's long side in pixels of the straightened sheet and how it was cut.
  Uint8List? sent;
  int? longSide;
  String? cutFrom;

  bool get valid => failure == null && (scan != null || parts != null);
  double? costUsd;
}

/// One model's run.
final class ModelRun {
  ModelRun(this.model, this.price);

  final String model;
  final AiModelInfo? price;

  /// For free models: null until checked; then whether a provider serves it with
  /// `data_collection: deny`, with the provider's message.
  bool? qualifies;
  String? qualification;
  final scans = <Call>[];
  final parts = <Call>[];

  double get costUsd =>
      [...scans, ...parts].fold(0.0, (sum, call) => sum + (call.costUsd ?? 0));
}

/// The scan's ground truth expectation for a figure's role.
Set<DefaultRole> expectedRoles(String photo, TruthActor target) {
  if (target is! TruthItem) return {DefaultRole.actor};
  final judgement = roleJudgementCalls['$photo/${target.name}'];
  if (judgement != null) return judgement;
  return target.kind == 'prop' ? {DefaultRole.movable} : {DefaultRole.fixed};
}

/// The judgement calls of test/fixtures/drawings/photos/README.md: either role counts.
final roleJudgementCalls = <String, Set<DefaultRole>>{
  // "props or decoration: three balloons (red, yellow, blue) with strings, the black bird"
  for (final item in ['red balloon', 'yellow balloon', 'blue balloon', 'bird'])
    'painted-elephant-with-balloons/$item': {
      DefaultRole.movable,
      DefaultRole.fixed
    },
  // "Props or background elements: the rocket, the planet with a ring, three stars, the small
  // flag"
  for (final item in [
    'rocket',
    'planet with a ring',
    'star left',
    'star middle',
    'star right',
    'flag'
  ])
    'pencil-robots-sideways/$item': {DefaultRole.movable, DefaultRole.fixed},
  // "the rock the starfish looks over (or background element)"
  'sea-animals-in-tanks/rock': {DefaultRole.movable, DefaultRole.fixed},
  // "props or decoration: five yellow stars"
  for (var i = 1; i <= 5; i++)
    'night-camp-with-moon/star $i': {DefaultRole.movable, DefaultRole.fixed},
  // "props or decoration: the orange scribble knot"
  'tadpole-family/scribble knot': {DefaultRole.movable, DefaultRole.fixed},
};

NormBox toNormBox(NormRect r) => (x0: r.x0, y0: r.y0, x1: r.x1, y1: r.y1);

/// Greedy one-to-one matching: all pairs with IoU ≥ [threshold], best first, each truth box and
/// each answer box used once. Returns (truth index, answer index, IoU).
List<(int, int, double)> greedyMatch(
    List<NormBox> truth, List<NormBox> answers, double threshold) {
  final pairs = <(int, int, double)>[
    for (final (t, a) in truth.indexed)
      for (final (b, box) in answers.indexed)
        if (boxIou(a, box) case final iou when iou >= threshold && iou > 0)
          (t, b, iou),
  ]..sort((x, y) => y.$3.compareTo(x.$3));
  final usedTruth = <int>{}, usedAnswer = <int>{};
  final matches = <(int, int, double)>[];
  for (final pair in pairs) {
    if (usedTruth.contains(pair.$1) || usedAnswer.contains(pair.$2)) continue;
    usedTruth.add(pair.$1);
    usedAnswer.add(pair.$2);
    matches.add(pair);
  }
  return matches;
}

/// The box metrics of one scan answer on one photo.
final class PhotoScore {
  PhotoScore(this.photo, this.analysis) {
    final targets = [...photo.actors, ...photo.items];
    // Figures without a usable box are kept by the parser; they match nothing.
    final figures = analysis?.figures ?? const <FigureFinding>[];
    final withBox = [
      for (final (i, f) in figures.indexed)
        if (f.box != null) i
    ];
    final answers = [for (final i in withBox) toNormBox(figures[i].box!)];
    final truth = [for (final t in targets) t.box];
    final at05 = greedyMatch(truth, answers, 0.5);
    final at03 = greedyMatch(truth, answers, 0.3);
    bool isActor(int t) => t < photo.actors.length;
    actors = photo.actors.length;
    items = photo.items.length;
    actors05 = at05.where((m) => isActor(m.$1)).length;
    actors03 = at03.where((m) => isActor(m.$1)).length;
    items05 = at05.where((m) => !isActor(m.$1)).length;
    items03 = at03.where((m) => !isActor(m.$1)).length;
    ious = [for (final m in at03) m.$3];
    unmatched = figures.length - at03.length;
    answered = figures.length;
    withoutBox = figures.length - answers.length;
    for (final (t, a, _) in at03) {
      final role = figures[withBox[a]].role;
      roleChecks++;
      if (role != null &&
          expectedRoles(photo.name, targets[t]).contains(role)) {
        roleAgreements++;
      }
    }
    matchOf = {for (final (t, a, iou) in at03) t: (withBox[a], iou)};
  }

  final TruthPhoto photo;
  final DrawingAnalysis? analysis;
  late final int actors, items, actors05, actors03, items05, items03;
  late final List<double> ious;
  late final int unmatched, answered, withoutBox;
  int roleChecks = 0, roleAgreements = 0;

  /// Truth index (actors, then items) → matched answer index and IoU at ≥ 0.3.
  late final Map<int, (int, double)> matchOf;
}

// ---------------------------------------------------------------------------------------------
// The run.

/// A photo prepared once: the straightened sheet as the app stores it and the image the scan
/// sends.
final class PreparedPhoto {
  PreparedPhoto(this.truth) : straightened = truth.straightened() {
    sent = aiImageSync(straightened, maxLongSide: scanMaxLongSide);
  }

  final TruthPhoto truth;
  final Uint8List straightened;
  late final Uint8List sent;
}

/// Runs the evaluation on [provider] (the app's client on a recording HTTP client, or a fake in
/// the dry run) and writes the report, the raw answers and the overlays. Returns the runs.
Future<List<ModelRun>> runEvaluation(EvalConfig config,
    {required RecordingClient Function() http,
    void Function(String line)? progress}) async {
  final say = progress ?? (_) {};
  final prices = <String, AiModelInfo>{};
  final listing = OpenAiCompatibleProvider(http: http());
  try {
    for (final model in await listing.models()) {
      prices[model.id] = model;
    }
  } on AiFailure catch (failure) {
    say('Model list unavailable (${failure.runtimeType}); costs from the usage only');
  } finally {
    listing.close();
  }

  // Each run replaces the previous run's raw answers and overlays.
  for (final dir in [
    config.rawDir,
    config.overlayDir,
    '${Directory(config.overlayDir).parent.path}/ai-scan-boxes',
  ]) {
    if (Directory(dir).existsSync()) Directory(dir).deleteSync(recursive: true);
  }
  final photos = [for (final p in config.photos) PreparedPhoto(p)];
  final cutouts = {
    if (config.partsOnCutouts)
      for (final p in photos)
        p.truth.name: await actorCutouts(p, config.language, say: say),
  };
  var spent = 0.0;
  bool overBudget() => spent >= config.budgetUsd;

  final runs = [
    for (final model in config.models)
      ModelRun(model, prices[modelIdOf(model)]),
  ];

  Future<Call> call(ModelRun run, RecordingClient client, PolicyGateway gateway,
      AiRequest request,
      {required String photo,
      int? actor,
      required void Function(Call call, Map<String, Object?> json)
          parse}) async {
    if (overBudget()) {
      return Call(
          model: run.model,
          photo: photo,
          actor: actor,
          latencyMs: 0,
          record: CallRecord(),
          failure: 'skipped: budget');
    }
    final watch = Stopwatch()..start();
    Call result;
    try {
      final answer = await gateway.complete(request);
      watch.stop();
      result = Call(
          model: run.model,
          photo: photo,
          actor: actor,
          latencyMs: watch.elapsedMilliseconds,
          record: client.last,
          raw: answer.json);
      try {
        parse(result, answer.json);
      } on AnalysisFailure catch (failure) {
        result = Call(
            model: run.model,
            photo: photo,
            actor: actor,
            latencyMs: result.latencyMs,
            record: result.record,
            raw: answer.json,
            failure: failure.runtimeType.toString());
      }
    } on AiFailure catch (failure) {
      watch.stop();
      result = Call(
          model: run.model,
          photo: photo,
          actor: actor,
          latencyMs: watch.elapsedMilliseconds,
          record: client.last,
          failure: failure.runtimeType.toString());
    }
    final record = result.record;
    result.costUsd = record.costUsd ??
        (run.price == null
            ? null
            : record.inputTokens * run.price!.promptUsdPerToken +
                record.outputTokens * run.price!.completionUsdPerToken);
    spent += result.costUsd ?? 0;
    return result;
  }

  Future<void> runModel(ModelRun run) async {
    final client = http();
    final gateway = PolicyGateway(
      consent: const _Consent(),
      keys: _Key(config.apiKey),
      models: _Model(modelIdOf(run.model)),
      provider: OpenAiCompatibleProvider(
          http: client, reasoningEffort: (_, __) async => effortOf(run.model)),
    );
    try {
      if (prices.isNotEmpty && run.price == null) {
        run
          ..qualifies = false
          ..qualification = 'not in the model list (or variable prices)';
        say('${run.model}: not offered');
        return;
      }
      if (config.partsOnCutouts) {
        for (final photo in photos) {
          for (final cutout in cutouts[photo.truth.name]!) {
            final parts = await call(
                run,
                client,
                gateway,
                partsRequest(cutout.sent, config.language,
                    name: cutout.name, what: cutout.what),
                photo: photo.truth.name,
                actor: cutout.actor,
                parse: (call, json) => call.parts = parseParts(json,
                    model: call.record.answeredBy ?? run.model,
                    costUsd: call.record.costUsd,
                    language: config.language));
            parts
              ..sent = cutout.sent
              ..longSide = cutout.longSide
              ..cutFrom = cutout.cutFrom;
            run.parts.add(parts);
            say('${run.model} · ${photo.truth.name} #${cutout.actor} '
                '(${cutout.longSide} px) parts: '
                '${parts.failure ?? '${parts.parts!.parts.length}'}');
          }
        }
        return;
      }
      for (final (i, photo) in photos.indexed) {
        final scan = await call(
            run, client, gateway, scanRequest(photo.sent, config.language),
            photo: photo.truth.name,
            parse: (call, json) => call.scan = parseScan(json,
                model: call.record.answeredBy ?? run.model,
                costUsd: call.record.costUsd,
                language: config.language));
        run.scans.add(scan);
        say('${run.model} · ${photo.truth.name}: '
            '${scan.failure ?? '${scan.scan!.figures.length} figures'}'
            ' (${scan.latencyMs} ms)');
        if (i == 0 && isFree(run.model)) {
          final refused = scan.failure == 'AiModelUnsupported' &&
              RegExp(r'data policy|data_collection|no endpoints',
                      caseSensitive: false)
                  .hasMatch(scan.record.errorMessage ?? '');
          run
            ..qualifies = !refused
            ..qualification = refused
                ? 'refused: ${scan.record.errorMessage}'
                : scan.valid
                    ? 'answered with data_collection: deny'
                    : 'not refused for the data policy; first answer: ${scan.failure}';
          if (refused) return;
        }
      }
      final valid = run.scans.where((c) => c.valid).length;
      if (!config.withParts || valid < config.minValidForParts) return;
      for (final photo in photos) {
        for (final (n, actor) in photo.truth.actors.indexed) {
          final crop = actorCrop(photo.straightened, actor.box);
          final parts = await call(run, client, gateway,
              partsRequest(crop, config.language, what: actor.name),
              photo: photo.truth.name,
              actor: n,
              parse: (call, json) => call.parts = parseParts(json,
                  model: call.record.answeredBy ?? run.model,
                  costUsd: call.record.costUsd,
                  language: config.language));
          run.parts.add(parts);
          say('${run.model} · ${photo.truth.name} #$n parts: '
              '${parts.failure ?? '${parts.parts!.parts.length}'}');
        }
      }
    } finally {
      client.close();
    }
  }

  // Models side by side, at most [concurrency] at a time.
  final queue = [...runs];
  Future<void> worker() async {
    while (queue.isNotEmpty) {
      await runModel(queue.removeAt(0));
    }
  }

  await Future.wait([
    for (var i = 0; i < math.min(config.concurrency, runs.length); i++)
      worker(),
  ]);

  writeRaw(config, runs);
  writeOverlays(config, photos, runs);
  if (config.partsOnCutouts) {
    writeCutoutReport(config, runs, spent);
  } else {
    writeReport(config, photos, runs, spent);
  }
  return runs;
}

/// The actor's expected box cut from the straightened sheet, as the parts request sends it
/// (JPEG, long side ≤ [partsMaxLongSide]). The app sends the cut-out figure instead.
Uint8List actorCrop(Uint8List straightened, NormBox box) {
  final image = cv.imdecode(straightened, cv.IMREAD_COLOR);
  try {
    final w = image.cols, h = image.rows;
    final x0 = (box.x0 * w).floor().clamp(0, w - 1);
    final y0 = (box.y0 * h).floor().clamp(0, h - 1);
    final x1 = (box.x1 * w).ceil().clamp(x0 + 1, w);
    final y1 = (box.y1 * h).ceil().clamp(y0 + 1, h);
    final region = image.region(cv.Rect(x0, y0, x1 - x0, y1 - y0));
    try {
      final (ok, png) = cv.imencode('.png', region);
      if (!ok) throw StateError('PNG encoding failed');
      return aiImageSync(png, maxLongSide: partsMaxLongSide, onWhite: true);
    } finally {
      region.dispose();
    }
  } finally {
    image.dispose();
  }
}

// ---------------------------------------------------------------------------------------------
// Output.

Map<String, Object?> analysisJson(DrawingAnalysis a) => {
      'formatVersion': a.formatVersion,
      'model': a.model,
      'costUsd': a.costUsd,
      'language': a.language,
      'drawing': {
        'title': a.drawing.title,
        'summary': a.drawing.summary,
        'tags': a.drawing.tags.prefixed,
        'stageSetTitle': a.drawing.stageSetTitle,
        'setting': a.drawing.setting,
      },
      'figures': [
        for (final f in a.figures)
          {
            'box': f.box?.toList(),
            'what': f.what,
            'name': f.name,
            'role': f.role?.name,
            'makesSounds': f.makesSounds,
            'view': f.orientation?.view.name,
            'heading': f.orientation?.headingDeg,
            'sizeClass': f.sizeClass?.name,
            'colours': [for (final c in f.colours) c.name],
            'summary': f.summary,
            'tags': f.tags.prefixed,
            if (f.extras.isNotEmpty) 'extras': f.extras,
          },
      ],
      if (a.drawing.extras.isNotEmpty) 'drawingExtras': a.drawing.extras,
      if (a.extras.isNotEmpty) 'extras': a.extras,
    };

Map<String, Object?> partsJson(FigureParts p) => {
      'formatVersion': p.formatVersion,
      'model': p.model,
      'costUsd': p.costUsd,
      'language': p.language,
      'parts': [
        for (final part in p.parts)
          {
            'label': part.label,
            'summary': part.summary,
            'box': part.box?.toList(),
            'attach': part.attach?.toList(),
            'attachedTo': part.attachedTo,
            'link': part.link?.name,
            if (part.extras.isNotEmpty) 'extras': part.extras,
          },
      ],
      if (p.extras.isNotEmpty) 'extras': p.extras,
    };

Map<String, Object?> _callJson(Call call) => {
      'latencyMs': call.latencyMs,
      'costUsd': call.costUsd,
      'answeredBy': call.record.answeredBy,
      'finishReason': call.record.finishReason,
      'inputTokens': call.record.inputTokens,
      'outputTokens': call.record.outputTokens,
      'reasoningTokens': call.record.reasoningTokens,
      'failure': call.failure,
      'error': call.record.errorMessage,
      'provider': call.record.provider,
      'providerError': call.record.providerError,
      'raw': call.raw,
      if (call.scan != null) 'parsed': analysisJson(call.scan!),
      if (call.parts != null) 'parsed': partsJson(call.parts!),
    };

const _encoder = JsonEncoder.withIndent('  ');

/// The raw and parsed answers per model and photo (`<photo>.json`) and the parts per photo
/// (`<photo>-parts.json`, one entry per actor). Text only.
void writeRaw(EvalConfig config, List<ModelRun> runs) {
  for (final run in runs) {
    if (run.scans.isEmpty && run.parts.isEmpty) continue;
    final dir = Directory('${config.rawDir}/${modelSlug(run.model)}')
      ..createSync(recursive: true);
    for (final scan in run.scans) {
      File('${dir.path}/${scan.photo}.json').writeAsStringSync(
          '${_encoder.convert({
            'model': run.model,
            'photo': scan.photo,
            ..._callJson(scan)
          })}\n');
    }
    final byPhoto = <String, List<Call>>{};
    for (final parts in run.parts) {
      (byPhoto[parts.photo] ??= []).add(parts);
    }
    for (final MapEntry(key: photo, value: calls) in byPhoto.entries) {
      File('${dir.path}/$photo-parts.json')
          .writeAsStringSync('${_encoder.convert({
            'model': run.model,
            'photo': photo,
            'actors': [
              for (final call in calls)
                {
                  'actor': call.actor,
                  if (call.longSide != null) 'longSidePx': call.longSide,
                  if (call.cutFrom != null) 'cutFrom': call.cutFrom,
                  ..._callJson(call)
                }
            ],
          })}\n');
    }
  }
}

/// [text] in ASCII for OpenCV's Hershey font (umlauts spelled out, the rest as '?').
String ascii(String text) {
  const folds = {
    'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'Ä': 'Ae', 'Ö': 'Oe', 'Ü': 'Ue', //
    'ß': 'ss', 'é': 'e', 'è': 'e', 'à': 'a', '…': '...', '–': '-',
  };
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(folds[char] ?? (rune < 128 ? char : '?'));
  }
  return buffer.toString();
}

const _palette = [
  (230.0, 25.0, 75.0),
  (60.0, 180.0, 75.0),
  (0.0, 130.0, 200.0),
  (245.0, 130.0, 48.0),
  (145.0, 30.0, 180.0),
  (70.0, 190.0, 190.0),
  (240.0, 50.0, 230.0),
  (128.0, 128.0, 0.0),
];

cv.Scalar _colour(int i) {
  final (r, g, b) = _palette[i % _palette.length];
  return cv.Scalar(b, g, r);
}

void _label(cv.Mat image, String text, int x, int y, cv.Scalar colour) {
  final origin = cv.Point(x, math.max(12, y));
  cv.putText(image, ascii(text), origin, cv.FONT_HERSHEY_SIMPLEX, 0.45,
      cv.Scalar(255, 255, 255),
      thickness: 3, lineType: cv.LINE_AA);
  cv.putText(image, ascii(text), origin, cv.FONT_HERSHEY_SIMPLEX, 0.45, colour,
      thickness: 1, lineType: cv.LINE_AA);
}

cv.Rect _rect(NormBox box, int w, int h) {
  final x0 = (box.x0 * w).round(), y0 = (box.y0 * h).round();
  return cv.Rect(x0, y0, math.max(1, (box.x1 * w).round() - x0),
      math.max(1, (box.y1 * h).round() - y0));
}

void _writePng(String path, cv.Mat image) {
  final (ok, png) = cv.imencode('.png', image);
  if (!ok) throw StateError('PNG encoding failed');
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png);
}

/// Local overlays (never committed): per model and photo the scan's boxes (red, with "what")
/// over the expected actors (green) and items (blue), as `<overlayDir>/../ai-scan/…`; and per
/// parts answer its boxes, attach points, a line from each attach point to its parent part and
/// the labels, as `<overlayDir>/<model-slug>/<photo>-<n>.png`.
void writeOverlays(
    EvalConfig config, List<PreparedPhoto> photos, List<ModelRun> runs) {
  final scanDir = '${Directory(config.overlayDir).parent.path}/ai-scan-boxes';
  final byName = {for (final p in photos) p.truth.name: p};
  for (final run in runs) {
    for (final call in run.scans) {
      final analysis = call.scan;
      final photo = byName[call.photo];
      if (analysis == null || photo == null) continue;
      final image = cv.imdecode(photo.sent, cv.IMREAD_COLOR);
      try {
        final w = image.cols, h = image.rows;
        for (final actor in photo.truth.actors) {
          cv.rectangle(image, _rect(actor.box, w, h), cv.Scalar(0, 170, 0),
              thickness: 2);
        }
        for (final item in photo.truth.items) {
          cv.rectangle(image, _rect(item.box, w, h), cv.Scalar(200, 120, 0),
              thickness: 1);
        }
        for (final f in analysis.figures) {
          if (f.box == null) continue;
          final r = _rect(toNormBox(f.box!), w, h);
          cv.rectangle(image, r, cv.Scalar(0, 0, 220), thickness: 2);
          _label(image, f.what ?? f.name ?? '?', r.x + 3, r.y + 14,
              cv.Scalar(0, 0, 220));
        }
        _writePng('$scanDir/${modelSlug(run.model)}/${call.photo}.png', image);
      } finally {
        image.dispose();
      }
    }
    for (final call in run.parts) {
      final result = call.parts;
      final photo = byName[call.photo];
      if (result == null || photo == null || call.actor == null) continue;
      final crop = call.sent ??
          actorCrop(photo.straightened, photo.truth.actors[call.actor!].box);
      final image = cv.imdecode(crop, cv.IMREAD_COLOR);
      try {
        final w = image.cols, h = image.rows;
        for (final (i, part) in result.parts.indexed) {
          if (part.box == null) continue;
          final r = _rect(toNormBox(part.box!), w, h);
          cv.rectangle(image, r, _colour(i), thickness: 2);
          final attach = part.attach;
          if (attach != null) {
            final p = cv.Point((attach.x * w).round(), (attach.y * h).round());
            cv.circle(image, p, 5, _colour(i), thickness: -1);
            final parent = part.attachedTo;
            final pb = parent == null ? null : result.parts[parent].box;
            if (pb != null) {
              cv.line(
                  image,
                  p,
                  cv.Point(((pb.x0 + pb.x1) / 2 * w).round(),
                      ((pb.y0 + pb.y1) / 2 * h).round()),
                  _colour(i),
                  thickness: 2);
            }
          }
          final link = part.link?.name ?? '?';
          final to = part.attachedTo == null
              ? 'body'
              : result.parts[part.attachedTo!].label ?? '#${part.attachedTo}';
          _label(image, '$i ${part.label ?? '?'} ($link>$to)', r.x + 3,
              r.y + 14, _colour(i));
        }
        _writePng(
            '${config.overlayDir}/${modelSlug(run.model)}/${call.photo}-${call.actor}.png',
            image);
      } finally {
        image.dispose();
      }
    }
  }
}

String _pct(int n, int of) => of == 0 ? '–' : '${(100 * n / of).round()} %';
String _usd(double v) => '\$${v.toStringAsFixed(4)}';
String _cell(String? text) =>
    (text ?? '–').replaceAll('|', '\\|').replaceAll('\n', ' ');
double _mean(Iterable<num> values) =>
    values.isEmpty ? 0 : values.fold(0.0, (s, v) => s + v) / values.length;

/// Failure type → count.
Map<String, int> _failures(Iterable<Call> calls) {
  final counts = <String, int>{};
  for (final call in calls) {
    if (call.failure case final failure?) {
      counts[failure] = (counts[failure] ?? 0) + 1;
    }
  }
  return counts;
}

String _failureText(Map<String, int> failures) => failures.isEmpty
    ? 'none'
    : failures.entries
        .map((e) =>
            '${e.key.replaceFirst('Ai', '').replaceFirst('Analysis', '')} ${e.value}')
        .join(', ');

/// Links of a parts answer the parser couldn't use (a missing part, the part itself, a cycle),
/// attach points outside the image, and parts without a usable box: the parser keeps the values
/// as written in each part's extras.
({int brokenLinks, int attachOutside, int withoutBox}) partsDefects(Call call) {
  final parts = call.parts?.parts ?? const <PartFinding>[];
  return (
    brokenLinks: parts.where((p) => p.extras.containsKey('attachedTo')).length,
    attachOutside: parts.where((p) => p.extras.containsKey('attach')).length,
    withoutBox: parts.where((p) => p.box == null).length,
  );
}

/// Writes the Markdown report (an OKF concept of the docs bundle).
void writeReport(EvalConfig config, List<PreparedPhoto> photos,
    List<ModelRun> runs, double spent) {
  final now = DateTime.now().toUtc();
  final date = now.toIso8601String().substring(0, 10);
  final out = StringBuffer()
    ..writeln('---')
    ..writeln('type: Evaluation')
    ..writeln('title: "AI scan: vision models on the test photos"')
    ..writeln(
        'description: The AI scan request (one straightened drawing in; per figure a rough box, name, '
        'default role, orientation, size class, description and tags) and the parts request (one cut-out '
        'figure in; its movable parts with attach points and links) run on the test photos for '
        'several paid and free vision models through OpenRouter with data_collection deny; boxes measured '
        'against expected.json, roles, names and tags side by side, parts drawn as local overlays; cost '
        'and time per model.')
    ..writeln(
        'tags: [evaluation, drawings, ai, openrouter, vision, ai-scan, m3]')
    ..writeln(
        'generated: { by: test/eval/ai_scan_eval_test.dart, at: ${now.toIso8601String().split('.').first}Z }')
    ..writeln('---')
    ..writeln()
    ..writeln('# AI scan: vision models on the test photos')
    ..writeln('Status: measured $date with plan '
        '[ai-scan-contract](../plans/m3-ai-scan-2-ai-scan-contract.md) (T4 harness, run with a '
        'credit-limited key of the owner); findings and recommendation: T5.')
    ..writeln()
    ..writeln('## Findings')
    ..writeln('To be written after the run (plan ai-scan-contract, T5).')
    ..writeln()
    ..writeln('## Method')
    ..writeln(
        '- **Request:** `scanRequest` (scan format $scanFormatVersion) through the app\'s own gateway '
        '(`PolicyGateway`: kid-safe preamble, limits, output check) and client (`OpenAiCompatibleProvider`: '
        '`provider.data_collection: "deny"`, `require_parameters: true`); text in '
        '`${config.language}`; the straightened sheet as the app stores it, scaled to a long side of '
        '$scanMaxLongSide px, JPEG q$aiJpegQuality; each model × photo once; up to '
        '${config.concurrency} models side by side.')
    ..writeln(
        '- **Boxes:** greedy one-to-one matching on box IoU against the actors and the items of '
        '`$photosDir/expected.json` (all targets together, best pairs first), at IoU ≥ 0.5 '
        'and ≥ 0.3. Recall counts every photo run, an invalid answer as nothing found. "Unmatched" are '
        'answer figures without a target at ≥ 0.3 (unlisted things, bad boxes, or no usable box: the '
        'parser keeps those figures without a box, owner 2026-12-15). Mean IoU over the matches '
        'at ≥ 0.3.')
    ..writeln(
        '- **Roles:** on the matches at ≥ 0.3: expected actor → `actor`, item `prop` → `movable`, '
        '`scenery` → `fixed`; the README\'s judgement calls (the toy, the box, hearts, leaf, spider, the '
        'princesses\' props) count either way.')
    ..writeln(
        '- **Parts:** every model with valid scan answers on at least ${config.minValidForParts} of '
        'the ${photos.length} photos gets the parts request (format $partsFormatVersion) once per expected actor, with the '
        'actor\'s expected box cut from the straightened sheet (long side ≤ $partsMaxLongSide px) and its '
        'expected name as `what`. **Difference to the app:** the app sends the cut-out figure on white, '
        'so neighbouring strokes inside the box don\'t show there. No ground truth: judged on the '
        'overlays.')
    ..writeln(
        '- **Cost:** OpenRouter\'s reported cost per request (else tokens × the listed price); a '
        'budget guard stops new requests once ${_usd(config.budgetUsd)} is spent. Spent in this run: '
        '**${_usd(spent)}**.')
    ..writeln(
        '- **Raw answers:** `docs/evaluations/ai-scan/<model>/<photo>.json` and '
        '`<photo>-parts.json` (answer as returned, parsed result, tokens, finish reason, time, cost). '
        '**Overlays** (local only, not committed): `build/eval/ai-scan-boxes/<model>/<photo>.png` (answer '
        'boxes red, expected actors green, items blue) and `build/eval/ai-scan-parts/<model>/<photo>-<n>.png`.')
    ..writeln();

  // Free models.
  final free = runs.where((r) => isFree(r.model)).toList();
  if (free.isNotEmpty) {
    out
      ..writeln('## Free models: data policy')
      ..writeln('| Model | Qualifies | Detail |')
      ..writeln('|---|---|---|');
    for (final run in free) {
      out.writeln('| `${run.model}` | ${switch (run.qualifies) {
        true => 'yes',
        false => '**no**',
        null => 'not checked',
      }} | ${_cell(run.qualification)} |');
    }
    out.writeln();
  }
  final notOffered =
      runs.where((r) => !isFree(r.model) && r.qualifies == false).toList();
  for (final run in notOffered) {
    out.writeln('- `${run.model}`: ${run.qualification}.');
  }
  if (notOffered.isNotEmpty) out.writeln();

  // Summary.
  final ran = runs.where((r) => r.scans.isNotEmpty && r.qualifies != false);
  final scores = {
    for (final run in runs)
      run.model: [
        for (final call in run.scans)
          if (photos.where((p) => p.truth.name == call.photo).firstOrNull
              case final photo?)
            PhotoScore(photo.truth, call.scan),
      ],
  };
  out
    ..writeln('## Summary: the scan')
    ..writeln(
        '| Model | Price in/out per M tokens | Valid | Actors @0.5 | Actors @0.3 | Items @0.5 | '
        'Items @0.3 | Mean IoU | Unmatched | Roles | Time mean / max | Cost (per photo) | Failures |')
    ..writeln('|---|---|---|---|---|---|---|---|---|---|---|---|---|');
  for (final run in ran) {
    final s = scores[run.model]!;
    int sum(int Function(PhotoScore) f) => s.fold(0, (a, p) => a + f(p));
    final valid = run.scans.where((c) => c.valid).length;
    final times = [
      for (final c in run.scans)
        if (c.failure != 'skipped: budget') c.latencyMs
    ];
    final scanCost = run.scans.fold(0.0, (a, c) => a + (c.costUsd ?? 0));
    final price = run.price == null
        ? '?'
        : '\$${(run.price!.promptUsdPerToken * 1e6).toStringAsFixed(3)} / '
            '\$${(run.price!.completionUsdPerToken * 1e6).toStringAsFixed(3)}';
    out.writeln('| `${run.model}` | $price | $valid/${run.scans.length} | '
        '${sum((p) => p.actors05)}/${sum((p) => p.actors)} (${_pct(sum((p) => p.actors05), sum((p) => p.actors))}) | '
        '${sum((p) => p.actors03)}/${sum((p) => p.actors)} (${_pct(sum((p) => p.actors03), sum((p) => p.actors))}) | '
        '${sum((p) => p.items05)}/${sum((p) => p.items)} | '
        '${sum((p) => p.items03)}/${sum((p) => p.items)} | '
        '${_mean(s.expand((p) => p.ious)).toStringAsFixed(2)} | '
        '${sum((p) => p.unmatched)}/${sum((p) => p.answered)}'
        '${sum((p) => p.withoutBox) == 0 ? '' : ' (${sum((p) => p.withoutBox)} without box)'} | '
        '${sum((p) => p.roleAgreements)}/${sum((p) => p.roleChecks)} | '
        '${(_mean(times) / 1000).toStringAsFixed(1)} s / ${((times.isEmpty ? 0 : times.reduce(math.max)) / 1000).toStringAsFixed(1)} s | '
        '${_usd(scanCost)} (${_usd(run.scans.isEmpty ? 0 : scanCost / run.scans.length)}) | '
        '${_failureText(_failures(run.scans))} |');
  }
  out
    ..writeln()
    ..writeln(
        'Finish reasons and tokens (mean input / output, of which reasoning):')
    ..writeln();
  for (final run in ran) {
    final calls = run.scans.where((c) => c.record.status != null);
    final reasons = <String, int>{};
    for (final c in calls) {
      final r = c.record.finishReason ?? '–';
      reasons[r] = (reasons[r] ?? 0) + 1;
    }
    out.writeln(
        '- `${run.model}`: ${reasons.entries.map((e) => '${e.key} ${e.value}').join(', ')}; '
        'tokens ${_mean(calls.map((c) => c.record.inputTokens)).round()} / '
        '${_mean(calls.map((c) => c.record.outputTokens)).round()} '
        '(${_mean(calls.map((c) => c.record.reasoningTokens ?? 0)).round()})');
  }
  out.writeln();

  // Parts.
  final withParts = ran.where((r) => r.parts.isNotEmpty).toList();
  out.writeln('## Summary: the parts');
  if (withParts.isEmpty) {
    out
      ..writeln('No model got the parts requests.')
      ..writeln();
  } else {
    out
      ..writeln(
          '| Model | Valid | Parts per figure | Without box | Attach points outside | Broken links | Time mean | Cost | Failures |')
      ..writeln('|---|---|---|---|---|---|---|---|---|');
    for (final run in withParts) {
      final valid = run.parts.where((c) => c.valid).toList();
      final defects = valid.map(partsDefects).toList();
      out.writeln('| `${run.model}` | ${valid.length}/${run.parts.length} | '
          '${_mean(valid.map((c) => c.parts!.parts.length)).toStringAsFixed(1)} | '
          '${defects.fold(0, (a, d) => a + d.withoutBox)} | '
          '${defects.fold(0, (a, d) => a + d.attachOutside)} | '
          '${defects.fold(0, (a, d) => a + d.brokenLinks)} | '
          '${(_mean(run.parts.map((c) => c.latencyMs)) / 1000).toStringAsFixed(1)} s | '
          '${_usd(run.parts.fold(0.0, (a, c) => a + (c.costUsd ?? 0)))} | '
          '${_failureText(_failures(run.parts))} |');
    }
    out
      ..writeln()
      ..writeln('### Parts per actor')
      ..writeln(
          'Label (link → what it is attached to); overlays in `build/eval/ai-scan-parts/`.')
      ..writeln();
    for (final photo in photos) {
      for (final (n, actor) in photo.truth.actors.indexed) {
        out
          ..writeln('**${photo.truth.name} #$n, ${actor.name}**')
          ..writeln()
          ..writeln('| Model | Parts |')
          ..writeln('|---|---|');
        for (final run in withParts) {
          final call = run.parts
              .where((c) => c.photo == photo.truth.name && c.actor == n)
              .firstOrNull;
          final text = switch (call) {
            null => 'not run',
            Call(:final parts?) => parts.parts.isEmpty
                ? '(none)'
                : parts.parts
                    .map((p) => '${p.label ?? '?'} (${p.link?.name ?? '?'} → '
                        '${p.attachedTo == null ? 'body' : parts.parts[p.attachedTo!].label ?? '#${p.attachedTo}'})')
                    .join('; '),
            Call(:final failure) => failure ?? '?',
          };
          out.writeln('| `${run.model}` | ${_cell(text)} |');
        }
        out.writeln();
      }
    }
  }

  // Errors, as the provider gave them.
  final errors = <String, Map<String, int>>{};
  for (final run in runs) {
    for (final call in [...run.scans, ...run.parts]) {
      if (call.failure == null || call.failure == 'skipped: budget') continue;
      final r = call.record;
      final text = [
        call.failure,
        if (r.finishReason != null) 'finish ${r.finishReason}',
        if (r.status != null && r.status != 200) 'HTTP ${r.status}',
        if (r.errorMessage != null) r.errorMessage,
        if (r.provider != null) 'provider ${r.provider}',
        if (r.providerError != null) 'provider says: ${r.providerError}',
      ].join(' · ');
      final byText = errors[run.model] ??= {};
      byText[text] = (byText[text] ?? 0) + 1;
    }
  }
  if (errors.isNotEmpty) {
    out.writeln('## Errors');
    for (final MapEntry(key: model, value: byText) in errors.entries) {
      for (final MapEntry(key: text, value: count) in byText.entries) {
        out.writeln('- `$model` ($count×): ${_cell(text)}');
      }
    }
    out.writeln();
  }

  // Per photo.
  out
    ..writeln('## Appendix: per photo')
    ..writeln();
  for (final photo in photos) {
    final name = photo.truth.name;
    out
      ..writeln('### $name')
      ..writeln(
          'Expected: actors ${photo.truth.actors.map((a) => a.name).join(', ')}; items '
          '${photo.truth.items.map((i) => '${i.name} (${i.kind})').join(', ')}.')
      ..writeln()
      ..writeln(
          '| Model | Actors @0.5 / @0.3 | Items @0.5 / @0.3 | Unmatched | Roles | Time | Cost |')
      ..writeln('|---|---|---|---|---|---|---|');
    for (final run in ran) {
      final call = run.scans.where((c) => c.photo == name).firstOrNull;
      final score =
          scores[run.model]!.where((s) => s.photo.name == name).firstOrNull;
      if (call == null || score == null) continue;
      out.writeln(
          '| `${run.model}` | ${score.actors05} / ${score.actors03} of ${score.actors} | '
          '${score.items05} / ${score.items03} of ${score.items} | ${score.unmatched} of ${score.answered} | '
          '${score.roleAgreements}/${score.roleChecks} | ${(call.latencyMs / 1000).toStringAsFixed(1)} s | '
          '${_usd(call.costUsd ?? 0)}${call.failure == null ? '' : ' · ${call.failure}'} |');
    }
    out
      ..writeln()
      ..writeln(
          '| Model | Title · stage set · setting | Summary | Drawing tags |')
      ..writeln('|---|---|---|---|');
    for (final run in ran) {
      final a = run.scans.where((c) => c.photo == name).firstOrNull?.scan;
      if (a == null) continue;
      out.writeln(
          '| `${run.model}` | ${_cell(a.drawing.title)} · ${_cell(a.drawing.stageSetTitle)} · '
          '${_cell(a.drawing.setting)} | ${_cell(a.drawing.summary)} | ${_cell(a.drawing.tags.prefixed.join(', '))} |');
    }
    out
      ..writeln()
      ..writeln(
          'Figures per model: what · name · role · size · view · matched target (IoU) · tags · extras (what the parser could not map, as written)')
      ..writeln();
    for (final run in ran) {
      final call = run.scans.where((c) => c.photo == name).firstOrNull;
      final a = call?.scan;
      if (a == null) continue;
      final score = scores[run.model]!.where((s) => s.photo.name == name).first;
      final targets = [...photo.truth.actors, ...photo.truth.items];
      final matched = {
        for (final MapEntry(key: t, value: (a, iou)) in score.matchOf.entries)
          a: '${targets[t].name} (${iou.toStringAsFixed(2)})'
      };
      out.writeln('- `${run.model}`:');
      for (final (i, f) in a.figures.indexed) {
        out.writeln(
            '  - ${_cell(f.what)} · ${_cell(f.name)} · ${f.role?.name ?? '–'} · '
            '${f.sizeClass?.name ?? '–'} · ${f.orientation?.view.name ?? '–'}'
            '${f.orientation?.headingDeg == null ? '' : ' ${f.orientation!.headingDeg}°'} · '
            '${matched[i] ?? (f.box == null ? 'no box' : 'no match')} · ${f.tags.prefixed.join(', ')}'
            '${f.extras.isEmpty ? '' : ' · extras: `${_cell(jsonEncode(f.extras))}`'}');
      }
    }
    out.writeln();
  }

  File(config.reportPath)
    ..createSync(recursive: true)
    ..writeAsStringSync(out.toString().replaceAll(RegExp(r'\n{3,}'), '\n\n'));
}

// ---------------------------------------------------------------------------------------------
// Parts on the cut-out figures (plan figure-parts: the owner's condition "re-measure on the
// cut-out on white").

/// The recorded scan whose findings the cut assist uses and whose name and "what" go along
/// with each figure, as the app would have them after a scan with the default model.
String get cutoutScanDir => scanAnswersDir;

/// One expected actor as the app would send it: [sent] is the stored sprite laid on white and
/// scaled exactly as `OpenRouterDrawingAnalyzer` prepares a `PartsInput`; [longSide] the
/// figure's long side in pixels of the straightened sheet; [cutFrom] how the figure was cut.
typedef Cutout = ({
  int actor,
  Uint8List sent,
  int longSide,
  String cutFrom,
  String? name,
  String? what,

  /// The cut's box as fractions of the straightened sheet (plan mouths: the per-drawing request).
  NormRect box,
});

/// [OpenCvFigureCutter] on this isolate (the same code, without the isolate hop).
final class _SyncCutter implements FigureCutter {
  @override
  Future<ReviewImage> prepare(Uint8List drawing,
          {int maxLongSide = reviewLongSide}) async =>
      prepareSync(drawing, maxLongSide: maxLongSide);

  @override
  Future<Mask> refineEdge(ReviewImage image, Mask mask) async =>
      refineEdgeSync(image, mask);

  @override
  Future<List<Mask>> separate(
          ReviewImage image, Mask figure, List<MaskPoint> seeds,
          {List<int>? groups}) async =>
      separateSync(image, figure, seeds, groups: groups);

  @override
  Future<Mask?> cutInBox(ReviewImage image, NormRect box) async =>
      cutInBoxSync(image, box);

  @override
  Future<List<FigureCut?>> cutOut(
          Uint8List drawing, List<Mask> workMasks) async =>
      cutOutSync(drawing, workMasks);

  @override
  Future<Mask> readMask(Uint8List png) async => readMaskSync(png);

  @override
  Future<List<Mask?>> growWithInk(
          ReviewImage image, List<Mask?> masks, List<NormRect> boxes) async =>
      growWithInkSync(image, masks, boxes);

  @override
  Future<List<Mask>> trimToInk(ReviewImage image, List<Mask> masks) async =>
      trimToInkSync(image, masks);

  @override
  Future<List<Mask>> fillHoles(List<Mask> masks) async =>
      [for (final m in masks) fillHolesSync(m)];
}

DrawingAnalysis? _recordedScan(String photo) {
  final file = File('$cutoutScanDir/$photo.json');
  if (!file.existsSync()) return null;
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final raw = json['raw'];
  if (raw is! Map<String, dynamic>) return null;
  return parseScan(raw,
      model: (json['answeredBy'] ?? json['model']) as String, language: 'de');
}

/// The expected actors of [photo] cut out the way the app cuts them: the local segmentation
/// with the cut assist on the default model's recorded scan; per actor the figure holding its
/// seed and no other actor's, best box IoU first (at least 0.5), else a cut in the actor's
/// expected box (`cutInBox`, the cut assist's own cut). The sprite is cut at full size
/// (`cutOut`) and prepared as the analyzer prepares a `PartsInput`.
Future<List<Cutout>> actorCutouts(PreparedPhoto photo, String language,
    {required void Function(String line) say}) async {
  final drawing = photo.straightened;
  final decoded = cv.imdecode(drawing, cv.IMREAD_COLOR);
  final (w, h) = (decoded.cols, decoded.rows);
  decoded.dispose();
  final image = prepareSync(drawing);
  final local = figuresFromCandidates(segmentSync(drawing),
      drawingWidth: w,
      drawingHeight: h,
      width: image.width,
      height: image.height);
  final recorded = _recordedScan(photo.truth.name);
  final figures = recorded == null
      ? local
      : await assistCut(local, recorded.figures,
          List.generate(recorded.figures.length, (i) => i),
          image: image, cutter: _SyncCutter());
  final actors = photo.truth.actors;
  final cutouts = <Cutout>[];
  for (final (n, actor) in actors.indexed) {
    Mask? best;
    var bestIou = 0.0;
    for (final f in figures) {
      final mask = f.mask;
      final bounds = mask.bounds;
      if (bounds == null ||
          !holdsSeed(mask, 0, 0, actor.seed, mask.width, mask.height) ||
          actors.any((o) =>
              o != actor &&
              holdsSeed(mask, 0, 0, o.seed, mask.width, mask.height))) {
        continue;
      }
      final iou =
          boxIou(normalized(bounds, mask.width, mask.height), actor.box);
      if (iou > bestIou) (best, bestIou) = (mask, iou);
    }
    String cutFrom;
    Mask? mask;
    if (best != null && bestIou >= 0.5) {
      mask = best;
      cutFrom = 'app cut, IoU ${bestIou.toStringAsFixed(2)}';
    } else {
      mask = cutInBoxSync(image,
          NormRect(actor.box.x0, actor.box.y0, actor.box.x1, actor.box.y1));
      cutFrom = 'cut in the expected box';
    }
    if (mask == null) {
      say('${photo.truth.name} #$n: no cut');
      continue;
    }
    final cut = cutOutSync(drawing, [mask]).single;
    if (cut == null) {
      say('${photo.truth.name} #$n: empty cut');
      continue;
    }
    String? name, what;
    var findingIou = 0.0;
    for (final finding in recorded?.figures ?? const <FigureFinding>[]) {
      if (finding.box == null) continue;
      final iou = boxIou(toNormBox(finding.box!), actor.box);
      if (iou >= 0.3 && iou > findingIou) {
        (findingIou, name, what) = (iou, finding.name, finding.what);
      }
    }
    cutouts.add((
      actor: n,
      sent: aiImageSync(cut.spritePng,
          maxLongSide: partsMaxLongSide, onWhite: true),
      longSide: math.max(cut.box.width, cut.box.height),
      cutFrom: cutFrom,
      name: name,
      what: what ?? actor.name,
      box: NormRect(cut.box.x / w, cut.box.y / h,
          (cut.box.x + cut.box.width) / w, (cut.box.y + cut.box.height) / h),
    ));
    say('${photo.truth.name} #$n: ${cut.box.width} × ${cut.box.height} '
        '($cutFrom)');
  }
  return cutouts;
}

/// The report of a parts-only run on the cut-outs ([EvalConfig.partsOnCutouts]).
void writeCutoutReport(EvalConfig config, List<ModelRun> runs, double spent) {
  final out = StringBuffer()
    ..writeln('# Parts on the cut-out figures (plan figure-parts)')
    ..writeln()
    ..writeln(
        'Each expected actor of the ${config.photos.length} photos cut out as the app '
        'cuts it (local segmentation plus the cut assist on `$cutoutScanDir`, else a cut in '
        'the expected box), its sprite laid on white and scaled to a long side of at most '
        '$partsMaxLongSide px exactly as the app prepares a `PartsInput`, with the recorded '
        'scan\'s name and "what"; language `${config.language}`; parts format '
        '$partsFormatVersion; through the app\'s gateway and client (`data_collection: deny`). '
        'Spent: **${_usd(spent)}**.')
    ..writeln()
    ..writeln(
        '| Model | Valid | Parts per figure | Without box | Attach points outside | '
        'Broken links | Time mean | Time max | Cost | Failures |')
    ..writeln('|---|---|---|---|---|---|---|---|---|---|');
  for (final run in runs) {
    final valid = run.parts.where((c) => c.valid).toList();
    final defects = valid.map(partsDefects).toList();
    final times = [for (final c in run.parts) c.latencyMs];
    out.writeln('| `${run.model}` | ${valid.length}/${run.parts.length} | '
        '${_mean(valid.map((c) => c.parts!.parts.length)).toStringAsFixed(1)} | '
        '${defects.fold(0, (a, d) => a + d.withoutBox)} | '
        '${defects.fold(0, (a, d) => a + d.attachOutside)} | '
        '${defects.fold(0, (a, d) => a + d.brokenLinks)} | '
        '${(_mean(times) / 1000).toStringAsFixed(1)} s | '
        '${((times.isEmpty ? 0 : times.reduce(math.max)) / 1000).toStringAsFixed(1)} s | '
        '${_usd(run.parts.fold(0.0, (a, c) => a + (c.costUsd ?? 0)))} | '
        '${_failureText(_failures(run.parts))} |');
  }
  out
    ..writeln()
    ..writeln(
        '### By size (long side of the cut-out on the straightened sheet)')
    ..writeln()
    ..writeln(
        '| Model | Figures < 200 px: valid, parts per figure | ≥ 200 px: valid, parts per figure |')
    ..writeln('|---|---|---|');
  for (final run in runs) {
    String cell(bool small) {
      final calls = [
        for (final c in run.parts)
          if (((c.longSide ?? 0) < AnalysisLimits.minPartsLongSide) == small) c
      ];
      final valid = calls.where((c) => c.valid);
      return '${valid.length}/${calls.length}, '
          '${_mean(valid.map((c) => c.parts!.parts.length)).toStringAsFixed(1)}';
    }

    out.writeln('| `${run.model}` | ${cell(true)} | ${cell(false)} |');
  }
  out
    ..writeln()
    ..writeln('### Parts per actor')
    ..writeln()
    ..writeln('Label (link → what it is attached to); overlays (local) in '
        '`${config.overlayDir}/<model>/<photo>-<n>.png`.')
    ..writeln();
  final first = runs.isEmpty ? <Call>[] : runs.first.parts;
  for (final c in first) {
    out
      ..writeln('**${c.photo} #${c.actor}** (${c.longSide} px, ${c.cutFrom})')
      ..writeln()
      ..writeln('| Model | Parts |')
      ..writeln('|---|---|');
    for (final run in runs) {
      final call = run.parts
          .where((x) => x.photo == c.photo && x.actor == c.actor)
          .firstOrNull;
      final text = switch (call) {
        null => '–',
        Call(:final parts?) => parts.parts.isEmpty
            ? '(none)'
            : parts.parts
                .map((p) => '${p.label ?? '?'} (${p.link?.name ?? '?'} → '
                    '${p.attachedTo == null ? 'body' : parts.parts[p.attachedTo!].label ?? '#${p.attachedTo}'})')
                .join('; '),
        Call(:final failure) => 'failed: $failure',
      };
      out.writeln('| `${run.model}` | ${_cell(text)} |');
    }
    out.writeln();
  }
  File(config.reportPath)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(out.toString());
}
