// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support/test_photos.dart';
import 'ai_scan_eval.dart';

/// The AI scan's evaluation run on the test photos (plan ai-scan-contract, Decision 7). It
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
/// KRITZEL_EVAL_PHOTOS=dog-on-a-rug-sideways KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/ai_scan_eval_test.dart
/// ```
///
/// Each run replaces the previous run's report, raw answers and overlays.
///
/// Optional: `KRITZEL_EVAL_MODELS` (comma-separated ids instead of `ai_scan_models.json`),
/// `KRITZEL_EVAL_BUDGET_USD` (default 2.00), `KRITZEL_EVAL_LANGUAGE` (`de` or `en`, default
/// `de`), `KRITZEL_EVAL_PHOTOS` (comma-separated photo names, default all),
/// `KRITZEL_EVAL_PARTS=0` (no parts requests), `KRITZEL_EVAL_PARTS=cutout` (parts only, no
/// scans: each expected actor cut out as the app cuts it and sent on white exactly as the app's
/// `PartsInput` is prepared; plan figure-parts; writes `<out>/ai-scan-parts-cutout.md`; use it
/// with `KRITZEL_EVAL_OUT=build/eval/parts-cutout` so the scan report stays),
/// `KRITZEL_EVAL_CONCURRENCY` (models side by side,
/// default 4), `KRITZEL_EVAL_OUT` (folder of the report and raw answers instead of
/// `docs/evaluations`, e.g. `build/eval/sweep` for a reasoning-effort sweep). A model entry
/// `<model>@<effort>` runs it with that reasoning effort (see `evalModels`).
///
/// Writes `docs/evaluations/ai-scan.md`, `docs/evaluations/ai-scan/<model>/<photo>.json` and the
/// local overlays in `build/eval/` (never committed).
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('AI scan evaluation on the test photos', () async {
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
    // A sweep writes elsewhere (e.g. build/eval/sweep) so it doesn't replace the report.
    // A run on another photo folder (KRITZEL_PHOTOS_DIR, e.g. the local real drawings) never
    // writes into the repository's docs.
    final out = env['KRITZEL_EVAL_OUT'] ??
        (onCommittedPhotos ? 'docs/evaluations' : 'build/eval/photos-dir');
    final local = out == 'docs/evaluations' ? 'build/eval' : out;
    final cutouts = env['KRITZEL_EVAL_PARTS'] == 'cutout';
    final config = EvalConfig(
      apiKey: key!,
      models: evalModels(override: env['KRITZEL_EVAL_MODELS']),
      photos: photos,
      budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '2.00'),
      language: language,
      withParts: env['KRITZEL_EVAL_PARTS'] != '0',
      partsOnCutouts: cutouts,
      minValidForParts: (photos.length * 2 / 3).ceil(),
      reportPath: cutouts ? '$out/ai-scan-parts-cutout.md' : '$out/ai-scan.md',
      rawDir: '$out/ai-scan',
      overlayDir: '$local/ai-scan-parts',
      concurrency: int.parse(env['KRITZEL_EVAL_CONCURRENCY'] ?? '4'),
    );
    final clients = <RecordingClient>[];
    final runs = await runEvaluation(config, http: () {
      final client = RecordingClient(http.Client(), key);
      clients.add(client);
      return client;
    }, progress: stdout.writeln);
    final violations = clients.fold(0, (s, c) => s + c.privacyViolations);
    stdout
      ..writeln(
          'Spent: \$${runs.fold(0.0, (a, r) => a + r.costUsd).toStringAsFixed(4)}')
      ..writeln('Requests without data_collection deny: $violations')
      ..writeln('Report: ${config.reportPath}; overlays: $local/');
    expect(runs, isNotEmpty);
    expect(violations, 0);
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money; run by the owner)'
          : false,
      timeout: Timeout.none);
}
