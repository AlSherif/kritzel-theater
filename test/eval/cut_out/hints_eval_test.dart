// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/imaging/opencv_ai_image.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';

import '../../support/test_photos.dart';
import '../ai_scan_eval.dart' show CallRecord, RecordingClient;
import 'hints.dart';

/// The scan hints' paid run (plan cut-out-quality-spike, Decision 5): the scan request with a
/// head point and a lowest point per figure (`hintsRequest`), on the test photos, through the
/// app's gateway and client (`data_collection: deny`, only the straightened paper), for the
/// default model and Haiku. Skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets
/// it. `KRITZEL_EVAL_BUDGET_USD` caps the run (default 0.30); `KRITZEL_EVAL_PHOTOS` and
/// `KRITZEL_EVAL_MODELS` (folder names of [hintModels]) narrow it. Writes the answers to
/// [hintsRawDir] (no key, no image).
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('scan hints on the test photos', () async {
    HttpOverrides.global = null; // real network for this run only
    final budget = double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.30');
    final photos = env['KRITZEL_EVAL_PHOTOS']?.split(',').toSet();
    final models = env['KRITZEL_EVAL_MODELS']?.split(',').toSet();
    var spent = 0.0;
    var violations = 0;
    for (final model in hintModels) {
      if (models != null && !models.contains(model.dir)) continue;
      final (id, effort) = switch (model.dir) {
        'meta-muse-ember-1.1-minimal' => ('meta/muse-ember-1.1', 'minimal'),
        'anthropic-claude-haiku-5.5-medium' => (
            'anthropic/claude-haiku-5.5',
            'medium'
          ),
        _ => throw StateError('unknown model ${model.dir}'),
      };
      final client = RecordingClient(http.Client(), key!);
      final gateway = PolicyGateway(
        consent: const _Consent(),
        keys: _Key(key),
        models: _Model(id),
        provider: OpenAiCompatibleProvider(
            http: client, reasoningEffort: (_, __) async => effort),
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
        // A request the gateway refuses before sending must not keep the last photo's record.
        client.last = CallRecord();
        try {
          final answer = await gateway.complete(hintsRequest(jpeg, 'de'));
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
        final hints = raw == null ? const <int, ScanHints>{} : parseHints(raw);
        final figures = switch (raw?['figures']) {
          final List<Object?> list => list.length,
          _ => 0,
        };
        stdout.writeln('${model.dir} ${truth.name}: ${failure ?? 'ok'}, '
            '$figures figures, ${hints.length} with hints, '
            '${watch.elapsedMilliseconds} ms, '
            '\$${(record.costUsd ?? 0).toStringAsFixed(5)}; '
            'spent \$${spent.toStringAsFixed(4)}');
        File('$hintsRawDir/${model.dir}/${truth.name}.json')
          ..createSync(recursive: true)
          ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert({
                'model': '$id@$effort',
                'photo': truth.name,
                'request': 'scan with head and lowest points (hintsRequest)',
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
      // Counted per model: each model has its own client.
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
