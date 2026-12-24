// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/imaging/opencv_ai_image.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';

import '../../support/test_photos.dart';
import '../ai_scan_eval.dart' show CallRecord, RecordingClient;
import 'light_tags.dart';

/// The light-source tags' paid run (plan lighting-spike, Decision 2): the scan request with a
/// light kind and "shining" per figure (`lightRequest`), on the test photos, through the
/// app's gateway and client (`data_collection: deny`, only the straightened paper), for the
/// default model and Haiku. Skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets
/// it. `KRITZEL_EVAL_BUDGET_USD` caps the run (default 0.10); `KRITZEL_EVAL_RUN` names the run
/// folder (default `run-1`); `KRITZEL_EVAL_PHOTOS` and `KRITZEL_EVAL_MODELS` (folder names of
/// [lightModels]) narrow it. Writes the answers to [lightRawDir] (no key, no image).
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('light-source tags on the test photos', () async {
    HttpOverrides.global = null; // real network for this run only
    final budget = double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.10');
    final run = env['KRITZEL_EVAL_RUN'] ?? 'run-1';
    final photos = env['KRITZEL_EVAL_PHOTOS']?.split(',').toSet();
    final models = env['KRITZEL_EVAL_MODELS']?.split(',').toSet();
    var spent = 0.0;
    var violations = 0;
    for (final model in lightModels) {
      if (models != null && !models.contains(model.dir)) continue;
      final client = RecordingClient(http.Client(), key!);
      final gateway = PolicyGateway(
        consent: const _Consent(),
        keys: _Key(key),
        models: _Model(model.id),
        provider: OpenAiCompatibleProvider(
            http: client, reasoningEffort: (_, __) async => model.effort),
      );
      for (final truth in loadTruth()) {
        if (photos != null && !photos.contains(truth.name)) continue;
        if (spent >= budget) {
          stdout.writeln('budget reached: ${model.dir} ${truth.name} skipped');
          continue;
        }
        final jpeg =
            aiImageSync(truth.straightened(), maxLongSide: scanMaxLongSide);
        final watch = Stopwatch()..start();
        Map<String, Object?>? raw;
        String? failure;
        client.last = CallRecord();
        try {
          final answer = await gateway.complete(lightRequest(jpeg, 'de'));
          raw = answer.json;
          parseScan(raw, model: answer.model, language: 'de');
        } on AiFailure catch (f) {
          failure = f.runtimeType.toString();
        } on AnalysisFailure catch (f) {
          failure = f.runtimeType.toString();
        }
        watch.stop();
        final record = client.last;
        spent += record.costUsd ?? 0;
        final marks = raw == null ? const <MarkedLight>[] : parseLights(raw);
        stdout.writeln('${model.dir} ${truth.name}: ${failure ?? 'ok'}, '
            '${marks.length} lights '
            '(${marks.map((m) => m.kind).join(', ')}), '
            '${watch.elapsedMilliseconds} ms, '
            '\$${(record.costUsd ?? 0).toStringAsFixed(5)}; '
            'spent \$${spent.toStringAsFixed(4)}');
        File('$lightRawDir/$run/${model.dir}/${truth.name}.json')
          ..createSync(recursive: true)
          ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert({
                'model': '${model.id}@${model.effort}',
                'photo': truth.name,
                'request': 'scan with light and shining (lightRequest)',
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
      violations += client.privacyViolations;
      client.close();
    }
    stdout.writeln('Spent: \$${spent.toStringAsFixed(4)} (budget \$$budget)');
    expect(violations, 0, reason: 'every request with data_collection: deny');
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money)'
          : false,
      timeout: Timeout.none);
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
