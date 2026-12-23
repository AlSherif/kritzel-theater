// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support/test_photos.dart';
import 'ai_scan_eval.dart' show RecordingClient;
import 'assessment_eval.dart';

/// The live check of "Ask the AI again" on the six real photos (plan ask-the-ai-again,
/// Decision 6). It costs money (at most `KRITZEL_EVAL_BUDGET_USD`, default 0.05) and is
/// skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets it. Run from the
/// repository root:
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/assessment_eval_test.dart
/// ```
///
/// Optional: `KRITZEL_EVAL_LANGUAGE` (default `de`), `KRITZEL_EVAL_PHOTOS` (comma-separated
/// photo names), `KRITZEL_EVAL_OUT` (folder of the report and raw answers instead of
/// `build/eval/assessment`). The numbers go by hand into `docs/evaluations/ai-scan.md`,
/// section "Asking again for one figure".
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];
  final only = env['KRITZEL_EVAL_PHOTOS']
      ?.split(',')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toSet();

  test('asking again for the real photos\' actors', () async {
    HttpOverrides.global = null; // real network for this run only
    final out = env['KRITZEL_EVAL_OUT'] ?? 'build/eval/assessment';
    final config = AssessmentEvalConfig(
      apiKey: key!,
      photos: [
        for (final photo in loadTruth())
          if (only == null || only.isEmpty || only.contains(photo.name)) photo,
      ],
      budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.05'),
      language: env['KRITZEL_EVAL_LANGUAGE'] ?? 'de',
      reportPath: '$out/assessment.md',
      rawDir: '$out/raw',
    );
    final result = await runAssessmentEvaluation(config,
        http: () => RecordingClient(http.Client(), key),
        progress: stdout.writeln);
    stdout
      ..writeln('Spent: \$${result.spentUsd.toStringAsFixed(4)}')
      ..writeln('Report: ${config.reportPath}');
    expect(result.passes.values.first.sends, greaterThan(0));
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money)'
          : false,
      timeout: Timeout.none);
}
