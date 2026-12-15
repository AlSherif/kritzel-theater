// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support/real_photos.dart';
import 'ai_scan_eval.dart';

/// The AI scan's evaluation run on the six real photos (plan ai-scan-contract, Decision 7). It
/// costs money and is skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets it. The
/// owner runs it in a terminal from the repository root (the key never enters a session):
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/ai_scan_eval_test.dart
/// ```
///
/// A cheap probe first (one photo, its one actor's parts, all models; shows schema or provider
/// problems in a minute or two):
///
/// ```sh
/// KRITZEL_EVAL_PHOTOS=cat-by-tree-sideways KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/ai_scan_eval_test.dart
/// ```
///
/// Each run replaces the previous run's report, raw answers and overlays.
///
/// Optional: `KRITZEL_EVAL_MODELS` (comma-separated ids instead of `ai_scan_models.json`),
/// `KRITZEL_EVAL_BUDGET_USD` (default 2.00), `KRITZEL_EVAL_LANGUAGE` (`de` or `en`, default
/// `de`), `KRITZEL_EVAL_PHOTOS` (comma-separated photo names, default all six),
/// `KRITZEL_EVAL_PARTS=0` (no parts requests).
///
/// Writes `docs/evaluations/ai-scan.md`, `docs/evaluations/ai-scan/<model>/<photo>.json` and the
/// local overlays in `build/eval/` (never committed).
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('AI scan evaluation on the real photos', () async {
    HttpOverrides.global = null; // real network for this run only
    final only = env['KRITZEL_EVAL_PHOTOS']
        ?.split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toSet();
    final photos = [
      for (final photo in loadTruth())
        if (only == null || only.isEmpty || only.contains(photo.name)) photo,
    ];
    final language = env['KRITZEL_EVAL_LANGUAGE'] ?? 'de';
    final config = EvalConfig(
      apiKey: key!,
      models: evalModels(override: env['KRITZEL_EVAL_MODELS']),
      photos: photos,
      budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '2.00'),
      language: language,
      withParts: env['KRITZEL_EVAL_PARTS'] != '0',
      minValidForParts: (photos.length * 2 / 3).ceil(),
      reportPath: 'docs/evaluations/ai-scan.md',
      rawDir: 'docs/evaluations/ai-scan',
      overlayDir: 'build/eval/ai-scan-parts',
    );
    final runs = await runEvaluation(config,
        http: () => RecordingClient(http.Client(), key),
        progress: stdout.writeln);
    stdout
      ..writeln(
          'Spent: \$${runs.fold(0.0, (a, r) => a + r.costUsd).toStringAsFixed(4)}')
      ..writeln('Report: ${config.reportPath}; overlays: build/eval/');
    expect(runs, isNotEmpty);
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money; run by the owner)'
          : false,
      timeout: Timeout.none);
}
