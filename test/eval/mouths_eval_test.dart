// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart'
    show PartsAsking;

import '../support/real_photos.dart';
import 'ai_scan_eval.dart' show PreparedPhoto, RecordingClient;
import 'mouths_eval.dart';

/// The mouths' live check on the six real photos (plan mouths, Decisions 8 and 10). It costs
/// money (at most `KRITZEL_EVAL_BUDGET_USD`, default 0.10) and is skipped unless
/// `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets it. Run from the repository root:
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/mouths_eval_test.dart
/// ```
///
/// Optional: `KRITZEL_EVAL_ROUNDS` (default 2), `KRITZEL_EVAL_CHAIN=0` (no chain step),
/// `KRITZEL_EVAL_CHAIN_ASKING` (`perFigure` or `perDrawing` instead of the chosen one),
/// `KRITZEL_EVAL_PHOTOS` (comma-separated photo names), `KRITZEL_EVAL_OUT` (folder of the
/// report and raw answers instead of `build/eval/mouths`). The numbers go by hand into
/// `docs/evaluations/ai-scan.md`, section "Parts: the mouth".
///
/// Without a key, `KRITZEL_EVAL_DUMP_CUTOUTS=<folder>` writes the cut-outs the check sends
/// (to build the truth file `test/fixtures/drawings/real/mouths.json` by looking at them;
/// nothing leaves the machine).
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];
  final dump = env['KRITZEL_EVAL_DUMP_CUTOUTS'];
  final only = env['KRITZEL_EVAL_PHOTOS']
      ?.split(',')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toSet();
  List<TruthPhoto> photos() => [
        for (final photo in loadTruth())
          if (only == null || only.isEmpty || only.contains(photo.name)) photo,
      ];

  test('the cut-outs the mouths check sends, written for a look', () async {
    for (final truth in photos()) {
      for (final c in await askedCutouts(PreparedPhoto(truth), 'de',
          say: stdout.writeln)) {
        File('$dump/${truth.name}-${c.actor}.jpg')
          ..createSync(recursive: true)
          ..writeAsBytesSync(c.sent);
      }
    }
  },
      skip: dump == null || dump.isEmpty
          ? 'Needs KRITZEL_EVAL_DUMP_CUTOUTS (a folder)'
          : false,
      timeout: Timeout.none);

  test('the mouths on the real photos', () async {
    HttpOverrides.global = null; // real network for this run only
    final out = env['KRITZEL_EVAL_OUT'] ?? 'build/eval/mouths';
    final asking = env['KRITZEL_EVAL_CHAIN_ASKING'];
    final config = MouthsEvalConfig(
      apiKey: key!,
      photos: photos(),
      budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.10'),
      rounds: int.parse(env['KRITZEL_EVAL_ROUNDS'] ?? '2'),
      chain: env['KRITZEL_EVAL_CHAIN'] != '0',
      chainAsking: asking == null || asking.isEmpty
          ? null
          : PartsAsking.values.byName(asking),
      reportPath: '$out/mouths.md',
      rawDir: '$out/raw',
    );
    final result = await runMouthsEvaluation(config,
        http: () => RecordingClient(http.Client(), key),
        progress: stdout.writeln);
    stdout
      ..writeln('Spent: \$${result.spentUsd.toStringAsFixed(4)}')
      ..writeln('Report: ${config.reportPath}');
    expect(result.perFigure.sends, greaterThan(0));
  },
      skip: key == null || key.isEmpty
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money)'
          : false,
      timeout: Timeout.none);
}
