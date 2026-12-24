// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'ai_scan_eval.dart' show RecordingClient;
import 'translation_eval.dart';

/// "Translate this story"'s live check (plan versions-and-translation, T6): six sample stories
/// translated, then two English stories from German figure names. It costs money (at most
/// `KRITZEL_EVAL_BUDGET_USD`, default 0.05) and is skipped unless `KRITZEL_EVAL_OPENROUTER_KEY`
/// is set; CI never sets it. Run from the repository root:
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/translation_eval_test.dart
/// ```
///
/// Optional: `KRITZEL_EVAL_MODEL`, `KRITZEL_EVAL_EFFORT`, `KRITZEL_EVAL_ROLE_NAMES=0` (no
/// role-name stories), `KRITZEL_EVAL_SAMPLES` (sample ids, comma-separated; default all six), `KRITZEL_EVAL_OUT` (folder of the report and raw answers instead of
/// `build/eval/translation`). The numbers go by hand into `docs/evaluations/story-generation.md`,
/// section "Translation".
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('translations of the sample stories', () async {
    HttpOverrides.global = null; // real network for this run only
    final out = env['KRITZEL_EVAL_OUT'] ?? 'build/eval/translation';
    final config = TranslationEvalConfig(
      apiKey: key!,
      model: env['KRITZEL_EVAL_MODEL'] ?? 'meta/muse-ember-1.1',
      effort: env['KRITZEL_EVAL_EFFORT'] ?? 'low',
      roleNames: env['KRITZEL_EVAL_ROLE_NAMES'] != '0',
      samples: [
        for (final id in (env['KRITZEL_EVAL_SAMPLES'] ?? '').split(','))
          if (id.trim().isNotEmpty) id.trim(),
      ].nonEmptyOr(translationSamples),
      budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.05'),
      reportPath: '$out/translation.md',
      rawDir: '$out/raw',
    );
    final runs = await runTranslationEvaluation(config,
        http: () => RecordingClient(http.Client(), key),
        progress: stdout.writeln);
    final spent = runs.translations.fold(0.0, (a, r) => a + r.costUsd) +
        runs.roleNames.fold(0.0, (a, r) => a + r.costUsd);
    stdout
      ..writeln('Spent: \$${spent.toStringAsFixed(4)}')
      ..writeln('Report: ${config.reportPath}');
    expect(runs.translations, isNotEmpty);
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money)'
          : false,
      timeout: Timeout.none);
}

extension on List<String> {
  /// This list, or [fallback] when it is empty.
  List<String> nonEmptyOr(List<String> fallback) =>
      this.isEmpty ? fallback : this;
}
