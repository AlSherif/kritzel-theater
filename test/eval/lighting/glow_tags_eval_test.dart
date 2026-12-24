// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/figure_assessment_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/imaging/opencv_ai_image.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../support/test_photos.dart';
import '../ai_scan_eval.dart' show CallRecord, RecordingClient;
import 'glow_tags.dart';
import 'light_tags.dart' show lightRawDir;

/// The light and glow tags' paid run (plan glow-tags, Decision 7): the app's own scan request
/// (format 3) on the test photos, two runs (`app-run-1`, `app-run-2`), and the app's
/// assessment request ("Ask the AI again", format 2) on four figures ([assessedFigures]: the
/// box cut from the straightened sheet, the paper around it left as it is), with the vision
/// slot's default model, through the app's gateway and client (`data_collection: deny`, only
/// the straightened paper). Skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets
/// it. `KRITZEL_EVAL_BUDGET_USD` caps the whole run (default 0.10); `KRITZEL_EVAL_PARTS`
/// (`scan`, `assess`, comma-separated) narrows it. Writes the answers to [lightRawDir] (no key,
/// no image); `glow_tags_test.dart` scores them.
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('the app\'s light and glow words on the test photos', () async {
    HttpOverrides.global = null; // real network for this run only
    final budget = double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.10');
    final parts = (env['KRITZEL_EVAL_PARTS'] ?? 'scan,assess').split(',');
    const reserve = 0.01; // what one send may cost at most
    var spent = 0.0;
    final client = RecordingClient(http.Client(), key!);
    final gateway = PolicyGateway(
      consent: const _Consent(),
      keys: _Key(key),
      models: _Model(appModel.id),
      provider: OpenAiCompatibleProvider(
          http: client, reasoningEffort: (_, __) async => appModel.effort),
    );

    /// Sends [request] and records its answer as [file] under [run].
    Future<void> send(String run, String file, AiRequest request,
        void Function(Map<String, Object?> raw, String model) check) async {
      if (spent + reserve > budget) {
        stdout.writeln('budget reached: $run $file skipped');
        return;
      }
      final watch = Stopwatch()..start();
      Map<String, Object?>? raw;
      String? failure;
      client.last = CallRecord();
      try {
        final answer = await gateway.complete(request);
        raw = answer.json;
        check(raw, answer.model);
      } on AiFailure catch (f) {
        failure = f.runtimeType.toString();
      } on AnalysisFailure catch (f) {
        failure = f.runtimeType.toString();
      }
      watch.stop();
      final record = client.last;
      spent += record.costUsd ?? 0;
      stdout.writeln('$run $file: ${failure ?? 'ok'}, '
          '${watch.elapsedMilliseconds} ms, '
          '\$${(record.costUsd ?? 0).toStringAsFixed(5)}; '
          'spent \$${spent.toStringAsFixed(4)}');
      File('$lightRawDir/$run/${appModel.dir}/$file.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert({
              'model': '${appModel.id}@${appModel.effort}',
              'file': file,
              'request': run == appAssessRun
                  ? 'the app\'s assessment request, format '
                      '$figureAssessmentFormatVersion'
                  : 'the app\'s scan request, format $scanFormatVersion',
              'latencyMs': watch.elapsedMilliseconds,
              'costUsd': record.costUsd,
              'answeredBy': record.answeredBy,
              'provider': record.provider,
              'finishReason': record.finishReason,
              'inputTokens': record.inputTokens,
              'outputTokens': record.outputTokens,
              'reasoningTokens': record.reasoningTokens,
              'failure': failure,
              'error': record.errorMessage,
              'raw': raw,
            })}\n');
    }

    final photos = {for (final t in loadTruth()) t.name: t};
    if (parts.contains('scan')) {
      for (final run in appRuns) {
        for (final truth in photos.values) {
          final jpeg =
              aiImageSync(truth.straightened(), maxLongSide: scanMaxLongSide);
          await send(run, truth.name, scanRequest(jpeg, 'de'),
              (raw, model) => parseScan(raw, model: model, language: 'de'));
        }
      }
    }
    if (parts.contains('assess')) {
      for (final figure in assessedFigures) {
        final truth = photos[figure.photo]!;
        final box = figure.box ?? truth.actors.first.box;
        final jpeg = aiImageSync(_crop(truth.straightened(), box),
            maxLongSide: figureAssessmentMaxLongSide);
        await send(
            appAssessRun,
            figure.id,
            figureAssessmentRequest(jpeg, 'de'),
            (raw, model) =>
                parseFigureAssessment(raw, model: model, language: 'de'));
      }
    }
    final violations = client.privacyViolations;
    client.close();
    stdout.writeln('Spent: \$${spent.toStringAsFixed(4)} (budget \$$budget)');
    expect(violations, 0, reason: 'every request with data_collection: deny');
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money)'
          : false,
      timeout: Timeout.none);
}

/// [box] (0..1) of the encoded [image], as a JPEG.
Uint8List _crop(Uint8List image, NormBox box) {
  final mat = cv.imdecode(image, cv.IMREAD_COLOR);
  final x = (box.x0 * mat.cols).floor(), y = (box.y0 * mat.rows).floor();
  final w = ((box.x1 - box.x0) * mat.cols).ceil().clamp(1, mat.cols - x);
  final h = ((box.y1 - box.y0) * mat.rows).ceil().clamp(1, mat.rows - y);
  final region = mat.region(cv.Rect(x, y, w, h));
  final (_, bytes) = cv.imencode('.jpg', region);
  region.dispose();
  mat.dispose();
  return bytes;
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
