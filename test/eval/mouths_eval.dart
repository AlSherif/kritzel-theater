// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/drawing_parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/drawing_parts_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/parts_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/imaging/opencv_ai_image.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart'
    show DefaultRole;
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';

import '../support/test_photos.dart';
import 'ai_scan_eval.dart'
    show Cutout, PreparedPhoto, RecordingClient, actorCutouts;
import 'cut_out/cut_out_paths.dart' show SheetRun;
import 'one_tap_eval.dart' show oneTapPrompts;

// The mouths' live check (plan mouths, Decisions 8 and 10): the parts request with the mouth on
// the test photos' cut-out actors (as the app sends them: the sprite on white, only those
// the app asks, long side ≥ 200 px), per figure and per drawing (the straightened picture and
// the actors' boxes as text), each [MouthsEvalConfig.rounds] times, against the truth file
// `mouths.json` of the photo set; then per photo the one-tap chain's parts step on
// host: the scan with the one-tap prompt, the cut assist with its boxes, the parts and mouths of
// every actor the scan names, with the chosen request. Through the app's own gateway and client
// (`data_collection: deny`); the key comes from the environment only and is never written.

final mouthsTruthPath = '$photosDir/mouths.json';

/// Per photo, per expected actor (its index in expected.json): whether it shows a drawn mouth
/// (null: too faint to tell, not counted).
Map<String, Map<int, bool?>> loadMouthsTruth([String? truthPath]) {
  final path = truthPath ?? mouthsTruthPath;
  final json =
      jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;
  final photos = json['photos']! as Map<String, Object?>;
  return {
    for (final MapEntry(:key, :value) in photos.entries)
      key: {
        for (final actor in value! as List)
          ((actor! as Map)['actor']! as int): (actor as Map)['mouth'] as bool?,
      },
  };
}

final class MouthsEvalConfig {
  MouthsEvalConfig({
    required this.apiKey,
    required this.photos,
    this.model = 'meta/muse-ember-1.1',
    this.effort = 'minimal',
    this.budgetUsd = 0.10,
    this.language = 'de',
    this.rounds = 2,
    this.chain = true,
    this.chainAsking,
    required this.reportPath,
    required this.rawDir,
  });

  final String apiKey;
  final List<TruthPhoto> photos;
  final String model;
  final String? effort;

  /// The run stops before a send that could pass it.
  final double budgetUsd;
  final String language;
  final int rounds;

  /// Whether the one-tap chain's parts step runs after the comparison.
  final bool chain;

  /// The request the chain step uses; null: the one the comparison chooses.
  final PartsAsking? chainAsking;
  final String reportPath;
  final String rawDir;
}

/// What a send may cost at most, so the run stops before passing the budget.
const _figureReserveUsd = 0.001;
const _drawingReserveUsd = 0.004;
const _scanReserveUsd = 0.004;

/// One answer for one actor.
final class MouthAnswer {
  MouthAnswer(this.photo, this.actor, this.round, this.parts, this.failure);

  final String photo;
  final int actor;
  final int round;
  final FigureParts? parts;
  final String? failure;

  bool get valid => parts != null;
  bool get hasMouth => parts?.mouth != null;

  /// The mouth's box lay inside the figure as written (not clamped).
  bool get mouthInside => hasMouth && !parts!.extras.containsKey('mouth');
}

/// One way of asking (per figure or per drawing): its answers, sends, cost and times.
final class AskingRun {
  AskingRun(this.asking);

  final PartsAsking asking;
  final answers = <MouthAnswer>[];
  int sends = 0;
  int failedSends = 0;
  double costUsd = 0;
  final times = <int>[];
}

/// The chain's parts step on one photo.
final class ChainPhoto {
  ChainPhoto(this.photo);

  final String photo;
  String? scanFailure;
  int actorsAsked = 0;
  int partsValid = 0;
  int mouths = 0;
  int parts = 0;
  double costUsd = 0;
  int ms = 0;
}

final class MouthsEvalResult {
  MouthsEvalResult(this.perFigure, this.perDrawing);

  final AskingRun perFigure;
  final AskingRun perDrawing;
  PartsAsking? chosen;
  String? reason;
  PartsAsking? chainAsking;
  final chain = <ChainPhoto>[];
  double spentUsd = 0;
}

/// Counts against the truth for one way of asking.
({
  int valid,
  int answers,
  int found,
  int missed,
  int extra,
  int inside,
  double partsPerFigure
}) mouthCounts(AskingRun run, Map<String, Map<int, bool?>> truth) {
  var found = 0, missed = 0, extra = 0, inside = 0, parts = 0, valid = 0;
  for (final a in run.answers) {
    if (!a.valid) continue;
    valid++;
    parts += a.parts!.parts.length;
    final drawn = truth[a.photo]?[a.actor];
    if (a.hasMouth && a.mouthInside) inside++;
    if (drawn == true && a.hasMouth) found++;
    if (drawn == true && !a.hasMouth) missed++;
    if (drawn == false && a.hasMouth) extra++;
  }
  return (
    valid: valid,
    answers: run.answers.length,
    found: found,
    missed: missed,
    extra: extra,
    inside: inside,
    partsPerFigure: valid == 0 ? 0 : parts / valid,
  );
}

/// Decision 10: per drawing only if, per round, mouths found and missed are within one actor of
/// per figure, parts per figure within about 20 % and no more invalid answers.
(PartsAsking, String) chooseAsking(
    MouthsEvalResult result, Map<String, Map<int, bool?>> truth, int rounds) {
  final f = mouthCounts(result.perFigure, truth);
  final d = mouthCounts(result.perDrawing, truth);
  final r = math.max(1, rounds);
  final foundOk = (d.found - f.found).abs() / r <= 1;
  final missedOk = (d.missed - f.missed).abs() / r <= 1;
  final partsOk = f.partsPerFigure == 0 ||
      (d.partsPerFigure - f.partsPerFigure).abs() / f.partsPerFigure <= 0.2;
  final invalidOk = d.answers - d.valid <= f.answers - f.valid;
  final ok = foundOk && missedOk && partsOk && invalidOk;
  final reason = 'mouths found ${f.found} vs ${d.found}, missed ${f.missed} vs '
      '${d.missed} ($rounds×), parts per figure '
      '${f.partsPerFigure.toStringAsFixed(1)} vs ${d.partsPerFigure.toStringAsFixed(1)}, '
      'invalid ${f.answers - f.valid} vs ${d.answers - d.valid}: '
      '${ok ? 'per drawing is as good' : 'per drawing is ${[
          if (!foundOk) 'off in mouths found',
          if (!missedOk) 'off in mouths missed',
          if (!partsOk) 'off in parts per figure',
          if (!invalidOk) 'more often invalid',
        ].join(', ')}'}';
  return (ok ? PartsAsking.perDrawing : PartsAsking.perFigure, reason);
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

/// The actors of [photo] the app asks parts for (long side ≥ 200 px), cut out as the app cuts
/// them.
Future<List<Cutout>> askedCutouts(PreparedPhoto photo, String language,
        {required void Function(String line) say}) async =>
    [
      for (final c in await actorCutouts(photo, language, say: say))
        if (c.longSide >= AnalysisLimits.minPartsLongSide) c
    ];

Future<MouthsEvalResult> runMouthsEvaluation(MouthsEvalConfig config,
    {required RecordingClient Function() http,
    Map<String, Map<int, bool?>>? truth,
    void Function(String line)? progress}) async {
  final say = progress ?? (_) {};
  final known = truth ?? loadMouthsTruth();
  final client = http();
  final gateway = PolicyGateway(
    consent: const _Consent(),
    keys: _Key(config.apiKey),
    models: _Model(config.model),
    provider: OpenAiCompatibleProvider(
        http: client, reasoningEffort: (_, __) async => config.effort),
  );
  if (Directory(config.rawDir).existsSync()) {
    Directory(config.rawDir).deleteSync(recursive: true);
  }
  final result = MouthsEvalResult(
      AskingRun(PartsAsking.perFigure), AskingRun(PartsAsking.perDrawing));
  bool affords(double reserve) => result.spentUsd + reserve <= config.budgetUsd;

  /// Sends [request]; the answer's JSON, or the failure's name. Counts cost and time on [run].
  Future<(Map<String, Object?>?, String?)> send(
      AiRequest request, void Function(double cost, int ms) count) async {
    final watch = Stopwatch()..start();
    try {
      final answer = await gateway.complete(request);
      count(client.last.costUsd ?? answer.usage.costUsd ?? 0,
          watch.elapsedMilliseconds);
      return (answer.json, null);
    } on AiFailure catch (failure) {
      count(client.last.costUsd ?? 0, watch.elapsedMilliseconds);
      return (null, failure.runtimeType.toString());
    }
  }

  void counted(AskingRun run, double cost, int ms) {
    run
      ..sends += 1
      ..costUsd += cost
      ..times.add(ms);
    result.spentUsd += cost;
  }

  try {
    final photos = [for (final p in config.photos) PreparedPhoto(p)];
    final cutouts = {
      for (final p in photos)
        p.truth.name: await askedCutouts(p, config.language, say: say),
    };
    for (var round = 1; round <= config.rounds; round++) {
      for (final photo in photos) {
        final name = photo.truth.name;
        final actors = cutouts[name]!;
        // Per figure.
        for (final c in actors) {
          if (!affords(_figureReserveUsd)) {
            say('budget: per figure stops at $name #${c.actor}');
            break;
          }
          final (json, failure) = await send(
              partsRequest(c.sent, config.language, name: c.name, what: c.what),
              (cost, ms) => counted(result.perFigure, cost, ms));
          FigureParts? parts;
          var why = failure;
          if (json != null) {
            _writeRaw(
                config.rawDir, 'per-figure/$round/$name-${c.actor}.json', json);
            try {
              parts = parseParts(json,
                  model: client.last.answeredBy ?? config.model,
                  costUsd: client.last.costUsd,
                  language: config.language);
            } on AnalysisFailure catch (f) {
              why = f.runtimeType.toString();
            }
          }
          if (parts == null) result.perFigure.failedSends++;
          result.perFigure.answers
              .add(MouthAnswer(name, c.actor, round, parts, why));
          say('per figure $round · $name #${c.actor}: '
              '${why ?? 'mouth ${parts!.mouth != null}, ${parts.parts.length} parts'}');
        }
        // Per drawing.
        if (actors.isEmpty) continue;
        if (!affords(_drawingReserveUsd)) {
          say('budget: per drawing stops at $name');
          continue;
        }
        final asked = [
          for (final c in actors)
            PartsActor(box: c.box, name: c.name, what: c.what)
        ];
        final (json, failure) = await send(
            drawingPartsRequest(photo.sent, config.language, asked),
            (cost, ms) => counted(result.perDrawing, cost, ms));
        List<FigureParts?>? answers;
        var why = failure;
        if (json != null) {
          _writeRaw(config.rawDir, 'per-drawing/$round/$name.json', json);
          try {
            answers = parseDrawingParts(json,
                model: client.last.answeredBy ?? config.model,
                costUsd: client.last.costUsd,
                language: config.language,
                actors: asked);
          } on AnalysisFailure catch (f) {
            why = f.runtimeType.toString();
          }
        }
        if (answers == null) result.perDrawing.failedSends++;
        for (final (i, c) in actors.indexed) {
          final parts = answers?[i];
          result.perDrawing.answers.add(MouthAnswer(name, c.actor, round, parts,
              parts == null ? (why ?? 'left out') : null));
        }
        say('per drawing $round · $name: ${why ?? '${answers!.nonNulls.length}/'
            '${actors.length} answered, mouths ${answers.where((a) => a?.mouth != null).length}'}');
      }
    }
    final (chosen, reason) = chooseAsking(result, known, config.rounds);
    result
      ..chosen = chosen
      ..reason = reason
      ..chainAsking = config.chainAsking ?? chosen;
    say('chosen: ${chosen.name} ($reason)');

    if (config.chain) {
      for (final truth in config.photos) {
        final run = ChainPhoto(truth.name);
        result.chain.add(run);
        if (!affords(_scanReserveUsd)) {
          run.scanFailure = 'skipped: budget';
          continue;
        }
        final photo = PreparedPhoto(truth);
        final watch = Stopwatch()..start();
        DrawingAnalysis? scan;
        final (json, failure) = await send(
            scanRequest(photo.sent, config.language,
                hint: oneTapPrompts[truth.name]?.prompt),
            (cost, ms) => run.costUsd += cost);
        run.scanFailure = failure;
        if (json != null) {
          try {
            scan = parseScan(json,
                model: client.last.answeredBy ?? config.model,
                costUsd: client.last.costUsd,
                language: config.language);
          } on AnalysisFailure catch (f) {
            run.scanFailure = f.runtimeType.toString();
          }
        }
        if (scan == null) {
          result.spentUsd += run.costUsd;
          say('chain · ${truth.name}: scan ${run.scanFailure}');
          continue;
        }
        // The cut assist with the scan's boxes; the actors the scan names that the app asks.
        final sheet = SheetRun.of(truth);
        final cut = await sheet.assisted(scan);
        final actors =
            <({Uint8List sent, NormRect box, FigureFinding finding})>[];
        for (final figure in cut) {
          final j = figure.ai?.finding;
          if (j == null || scan.figures[j].role != DefaultRole.actor) continue;
          final sprite = cutOutSync(sheet.drawing, [figure.mask]).single;
          if (sprite == null ||
              math.max(sprite.box.width, sprite.box.height) <
                  AnalysisLimits.minPartsLongSide) {
            continue;
          }
          final b = sprite.box;
          actors.add((
            sent: aiImageSync(sprite.spritePng,
                maxLongSide: partsMaxLongSide, onWhite: true),
            box: NormRect(
                b.x / sheet.drawingWidth,
                b.y / sheet.drawingHeight,
                (b.x + b.width) / sheet.drawingWidth,
                (b.y + b.height) / sheet.drawingHeight),
            finding: scan.figures[j],
          ));
        }
        run.actorsAsked = actors.length;
        final answers = <FigureParts?>[];
        void tally(FigureParts? p) {
          if (p == null) return;
          run
            ..partsValid += 1
            ..parts += p.parts.length
            ..mouths += p.mouth == null ? 0 : 1;
        }

        if (result.chainAsking == PartsAsking.perDrawing && actors.isNotEmpty) {
          if (affords(run.costUsd + _drawingReserveUsd)) {
            final asked = [
              for (final a in actors)
                PartsActor(
                    box: a.box, name: a.finding.name, what: a.finding.what)
            ];
            final (json, _) = await send(
                drawingPartsRequest(photo.sent, config.language, asked),
                (cost, ms) => run.costUsd += cost);
            if (json != null) {
              try {
                answers.addAll(parseDrawingParts(json,
                    model: client.last.answeredBy ?? config.model,
                    costUsd: client.last.costUsd,
                    language: config.language,
                    actors: asked));
              } on AnalysisFailure {
                // Counted as no valid answer.
              }
            }
          }
        } else {
          for (final a in actors) {
            if (!affords(run.costUsd + _figureReserveUsd)) break;
            final (json, _) = await send(
                partsRequest(a.sent, config.language,
                    name: a.finding.name, what: a.finding.what),
                (cost, ms) => run.costUsd += cost);
            if (json == null) continue;
            try {
              answers.add(parseParts(json,
                  model: client.last.answeredBy ?? config.model,
                  costUsd: client.last.costUsd,
                  language: config.language));
            } on AnalysisFailure {
              // Counted as no valid answer.
            }
          }
        }
        answers.forEach(tally);
        run.ms = watch.elapsedMilliseconds;
        result.spentUsd += run.costUsd;
        say('chain · ${truth.name}: ${run.actorsAsked} actors, '
            '${run.partsValid} valid, ${run.mouths} mouths '
            '(spent \$${result.spentUsd.toStringAsFixed(4)})');
      }
    }
  } finally {
    client.close();
  }
  if (client.privacyViolations > 0) {
    throw StateError('a request went without data_collection: deny');
  }
  File(config.reportPath)
    ..createSync(recursive: true)
    ..writeAsStringSync(mouthsReport(config, result, known));
  return result;
}

void _writeRaw(String dir, String name, Object? json) => File('$dir/$name')
  ..createSync(recursive: true)
  ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(json)}\n');

String _usd(double usd) => '\$${usd.toStringAsFixed(4)}';

/// The report: per way of asking the counts against the truth, then the chain step per photo.
String mouthsReport(MouthsEvalConfig config, MouthsEvalResult result,
    Map<String, Map<int, bool?>> truth) {
  final drawn = [
    for (final photo in config.photos)
      for (final MapEntry(:value) in (truth[photo.name] ?? const {}).entries)
        if (value != null) value
  ];
  final b = StringBuffer()
    ..writeln('# Parts: the mouth (live check)')
    ..writeln()
    ..writeln(
        '${config.model} (${config.effort}), language ${config.language}, '
        '${config.rounds} rounds; truth: ${drawn.where((d) => d).length} actors '
        'with a drawn mouth, ${drawn.where((d) => !d).length} without.')
    ..writeln()
    ..writeln(
        '| Request | Sends | Valid answers | Mouths found (drawn) | Missed | '
        'Found where none | Box inside the figure | Parts per figure | Time mean | Cost |')
    ..writeln('|---|---|---|---|---|---|---|---|---|---|');
  for (final run in [result.perFigure, result.perDrawing]) {
    final c = mouthCounts(run, truth);
    final mean = run.times.isEmpty
        ? 0
        : run.times.reduce((a, b) => a + b) / run.times.length / 1000;
    b.writeln('| ${run.asking.name} | ${run.sends} | ${c.valid}/${c.answers} | '
        '${c.found} | ${c.missed} | ${c.extra} | ${c.inside} | '
        '${c.partsPerFigure.toStringAsFixed(1)} | ${mean.toStringAsFixed(1)} s | '
        '${_usd(run.costUsd)} |');
  }
  b
    ..writeln()
    ..writeln('Chosen for the one-tap chain: **${result.chosen?.name}** '
        '(${result.reason}).');
  if (result.chain.isNotEmpty) {
    b
      ..writeln()
      ..writeln(
          '## The one-tap chain\'s parts step (${result.chainAsking?.name})')
      ..writeln()
      ..writeln(
          '| Photo | Actors asked | Valid | Mouths | Parts per figure | Time | Cost |')
      ..writeln('|---|---|---|---|---|---|---|');
    for (final r in result.chain) {
      b.writeln('| ${r.photo} | ${r.scanFailure ?? r.actorsAsked} | '
          '${r.partsValid} | ${r.mouths} | '
          '${r.partsValid == 0 ? '–' : (r.parts / r.partsValid).toStringAsFixed(1)} | '
          '${(r.ms / 1000).toStringAsFixed(1)} s | ${_usd(r.costUsd)} |');
    }
  }
  b
    ..writeln()
    ..writeln(
        'Spent: ${_usd(result.spentUsd)} (budget ${_usd(config.budgetUsd)}).');
  return b.toString();
}
