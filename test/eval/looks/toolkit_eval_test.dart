// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../ai_scan_eval.dart' show RecordingClient;
import 'toolkit_eval.dart';

/// The toolkit with the AI, live (plan looks-spike, T5). It costs money (at most
/// `KRITZEL_EVAL_BUDGET_USD`, default 0.25 a round) and is skipped unless
/// `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets it. Run from the repository root:
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/looks/toolkit_eval_test.dart
/// ```
///
/// Optional: `KRITZEL_EVAL_ROUND=2` (the tightened instructions), `KRITZEL_EVAL_MODELS`
/// (comma-separated model ids), `KRITZEL_EVAL_OUT` (instead of `build/eval/looks`). The
/// answers (`<model>-r<round>.answers.json`) and the lab's answer files (`….lab.json`, for
/// `LOOKS_ANSWER`) go there; the numbers go by hand into `docs/evaluations/looks.md`.
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('the looks and the toolkit from the writer models', () async {
    HttpOverrides.global = null; // real network for this run only
    final only = env['KRITZEL_EVAL_MODELS']
        ?.split(',')
        .map((m) => m.trim())
        .where((m) => m.isNotEmpty)
        .toSet();
    final config = ToolkitEvalConfig(
      apiKey: key!,
      outDir: env['KRITZEL_EVAL_OUT'] ?? 'build/eval/looks',
      budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.25'),
      round: int.parse(env['KRITZEL_EVAL_ROUND'] ?? '1'),
      models: [
        for (final m in toolkitModels)
          if (only == null || only.isEmpty || only.contains(m.id)) m,
      ],
    );
    final runs = await runToolkitEvaluation(config,
        http: () => RecordingClient(http.Client(), key),
        progress: stdout.writeln);
    stdout
      ..writeln(toolkitReport(runs))
      ..writeln('Spent: '
          '\$${runs.fold(0.0, (a, r) => a + r.costUsd).toStringAsFixed(4)}');
    expect(runs, isNotEmpty);
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money)'
          : false,
      timeout: Timeout.none);
}
