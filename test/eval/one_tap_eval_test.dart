// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support/real_photos.dart';
import 'ai_scan_eval.dart' show RecordingClient;
import 'one_tap_eval.dart';

/// The one-tap chain's live check on the six real photos (plan one-tap-story, T6). It costs
/// money (at most `KRITZEL_EVAL_BUDGET_USD`, default 0.10) and is skipped unless
/// `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets it. Run from the repository root:
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/one_tap_eval_test.dart
/// ```
///
/// Optional: `KRITZEL_EVAL_PROMPT=0` (no prompt: the scan without a hint, the story without a
/// wish), `KRITZEL_EVAL_PHOTOS` (comma-separated photo names), `KRITZEL_EVAL_OUT` (folder
/// of the report and raw answers instead of `build/eval/one-tap`). The numbers go by hand into
/// `docs/evaluations/ai-scan.md`, section "The one-tap chain".
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('the one-tap chain on the real photos', () async {
    HttpOverrides.global = null; // real network for this run only
    final only = env['KRITZEL_EVAL_PHOTOS']
        ?.split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toSet();
    final out = env['KRITZEL_EVAL_OUT'] ?? 'build/eval/one-tap';
    final config = OneTapEvalConfig(
      apiKey: key!,
      photos: [
        for (final photo in loadTruth())
          if (only == null || only.isEmpty || only.contains(photo.name)) photo,
      ],
      budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.10'),
      withPrompt: env['KRITZEL_EVAL_PROMPT'] != '0',
      reportPath: '$out/one-tap.md',
      rawDir: '$out/raw',
    );
    final runs = await runOneTapEvaluation(config,
        http: () => RecordingClient(http.Client(), key),
        progress: stdout.writeln);
    stdout
      ..writeln('Spent: '
          '\$${runs.fold(0.0, (a, r) => a + r.costUsd).toStringAsFixed(4)}')
      ..writeln('Report: ${config.reportPath}');
    expect(runs, isNotEmpty);
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money)'
          : false,
      timeout: Timeout.none);
}
