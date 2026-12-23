// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support/test_photos.dart';
import 'background_clean_up_eval.dart';

/// The background clean-up spike's runs (plan background-clean-up-spike;
/// docs/evaluations/background-clean-up.md). Both are local and skipped in CI:
///
/// 1. The inputs (no network): every case's drawing, hole, the app's fill and Telea in
///    `build/eval/background/<case>/`:
///
///    ```sh
///    KRITZEL_EVAL_BACKGROUND=1 flutter test test/eval/background_clean_up_eval_test.dart
///    ```
///
///    Then the classical methods, the paler fades and the side-by-side sheets:
///    `python3 scripts/background_clean_up.py` (needs numpy and opencv-contrib-python).
/// 2. The AI image models (costs money; the owner's key from the environment only, never
///    printed): each case once per model, the cases of run 1 read back from the build folder:
///
///    ```sh
///    KRITZEL_EVAL_OPENROUTER_KEY=<key> KRITZEL_EVAL_MODELS=<id>,<id> \
///      flutter test test/eval/background_clean_up_eval_test.dart
///    ```
///
///    Optional: `KRITZEL_EVAL_BUDGET_USD` (default 2.00, the plan's cap; it counts every request
///    already in `build/eval/background/ai-runs.json`),
///    `KRITZEL_EVAL_CASES` (comma-separated case names), `KRITZEL_EVAL_ESTIMATE_USD` (kept free
///    before each request, default 0.25), `KRITZEL_EVAL_TAG` (a repeat run's suffix for its
///    answer files, e.g. `run2`), `KRITZEL_EVAL_INSTRUCTION` (`2`: the refined instruction that
///    names only what goes and lists what stays; default `1`).
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];
  final prepare = env['KRITZEL_EVAL_BACKGROUND'] == '1';

  test('background clean-up: write the inputs and the app\'s fills', () async {
    final lights = removableLights();
    final infos = <Map<String, Object?>>[];
    for (final c in syntheticCases()) {
      infos.add(writeInputs(c));
    }
    for (final truth in loadTruth()) {
      for (final c
          in await realCases(truth, lights: lights[truth.name] ?? const [])) {
        infos.add(writeInputs(c));
        stdout.writeln('${c.name}: ${c.maskSource.join('; ')}');
      }
    }
    File('$backgroundBuildDir/cases.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(infos));
    expect(infos.where((i) => i['group'] == 'light'), isNotEmpty);
  },
      skip: prepare ? false : 'Local only: set KRITZEL_EVAL_BACKGROUND=1',
      timeout: const Timeout(Duration(minutes: 10)));

  test('background clean-up: AI image models', () async {
    HttpOverrides.global = null; // real network for this run only
    final names =
        (jsonDecode(File('$backgroundBuildDir/cases.json').readAsStringSync())
                as List)
            .map((i) => (i as Map)['name'] as String)
            .toList();
    final only = env['KRITZEL_EVAL_CASES']
        ?.split(',')
        .map((n) => n.trim())
        .where((n) => n.isNotEmpty)
        .toSet();
    final cases = [
      for (final n in names)
        if (only == null || only.isEmpty || only.contains(n)) readCase(n),
    ];
    final models = [
      for (final m in (env['KRITZEL_EVAL_MODELS'] ?? '').split(','))
        if (m.trim().isNotEmpty) m.trim(),
    ];
    final estimate = double.parse(env['KRITZEL_EVAL_ESTIMATE_USD'] ?? '0.25');
    final runs = await runAi(
      apiKey: key!,
      models: models,
      cases: cases,
      budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '2.00'),
      estimateUsd: {for (final m in models) m: estimate},
      httpClient: http.Client(),
      tag: env['KRITZEL_EVAL_TAG'] ?? '',
      instruction: int.parse(env['KRITZEL_EVAL_INSTRUCTION'] ?? '1'),
      progress: stdout.writeln,
    );
    stdout.writeln(
        'Spent: \$${runs.fold(0.0, (a, r) => a + r.costUsd).toStringAsFixed(4)}');
    expect(models, isNotEmpty);
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money; run by the owner)'
          : false,
      timeout: Timeout.none);
}
