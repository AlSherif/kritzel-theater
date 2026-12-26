// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';

import '../ai_scan_eval.dart' show RecordingClient, modelIdOf;
import '../story_inputs.dart' show storyInputsSkip;
import 'judges.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'round_0.dart';

/// Round 0 of the story-quality rounds, live (plan round-0-baseline): real, paid text requests
/// through the app's writer and gateway. Skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set;
/// CI never sets it. Run from the repository root (the key never enters a file or a log):
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" \
///   KRITZEL_REAL_SCAN_RECORDS=<the owner's checkout>/samples/eval-records/ai-scan/<model> \
///   KRITZEL_ROUND0_PHASES=baseline,screen flutter test test/eval/story_quality/round_0_test.dart
/// ```
///
/// - `KRITZEL_ROUND0_PHASES`: the phases this run may ask in (`baseline`, `screen`, `known`,
///   `pairs`, `staging`, `safety`; default all). Every answer is kept, so a later run asks
///   only what is missing, and the report is written from what is there.
/// - `KRITZEL_ROUND0_COUNTS`: `referenceStory:32,staging:40` … (see `Round0Counts`).
/// - `KRITZEL_REAL_SCAN_RECORDS`: set R's scan records; unset, the round runs set M only.
///
/// The run's cap is what the plan has left of its cap in `budget.json` by the ledger; the run
/// appends its row to `docs/evaluations/story-quality.md`. Set M's stories and answers go to
/// `build/eval/story-quality/round-0/`, everything of set R to
/// `../kritzel-theater-evaldata/story-quality/real/round-0/`.
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('round 0: today\'s writer, the references and the controls', () async {
    HttpOverrides.global = null; // real network for this run only
    RecordingClient client() => RecordingClient(http.Client(), key!);
    final provider = OpenAiCompatibleProvider(http: client());
    final writer = todaysWriter();
    final judges = JudgeSet.load();
    final live = await provider.models();
    // Before anything is spent: every judge, substitute and the writer is on the live list.
    expect(judges.missingJudges(live.map((m) => m.id)), isEmpty,
        reason: 'judges.json names a model OpenRouter does not list');
    expect(live.map((m) => m.id), contains(modelIdOf(writer)));
    int count(String name, int fallback) {
      for (final part in (env['KRITZEL_ROUND0_COUNTS'] ?? '').split(',')) {
        final [id, ...value] = part.split(':');
        if (id.trim() == name && value.isNotEmpty) return int.parse(value[0]);
      }
      return fallback;
    }

    const defaults = Round0Counts();
    final phases = {
      for (final p in (env['KRITZEL_ROUND0_PHASES'] ?? round0Phases.join(','))
          .split(','))
        if (p.trim().isNotEmpty) p.trim(),
    };
    expect(round0Phases, containsAll(phases));
    final budget = await startPlanRun(
        plan: round0Plan,
        round: round0Name,
        keyStatus: () => provider.keyStatus(key!));
    final round = Round0(
      apiKey: key!,
      http: client,
      budget: budget,
      judges: judges,
      matrix: Matrix.load(),
      writer: writer,
      realSet: loadRealSet(),
      prices: {
        for (final m in live)
          m.id: (
            promptUsdPerToken: m.promptUsdPerToken,
            completionUsdPerToken: m.completionUsdPerToken
          ),
      },
      counts: Round0Counts(
        referenceControl: count('referenceControl', defaults.referenceControl),
        referenceStoryKnown:
            count('referenceStoryKnown', defaults.referenceStoryKnown),
        referenceStory: count('referenceStory', defaults.referenceStory),
        controlStory: count('controlStory', defaults.controlStory),
        again: count('again', defaults.again),
        staging: count('staging', defaults.staging),
      ),
      phases: phases,
      say: stdout.writeln,
    );
    try {
      final report = await round.run();
      stdout
        ..writeln('Spent in this run: ${report['spentThisRun']}')
        ..writeln('Notes: ${report['notes']}')
        ..writeln('Failures: ${report['failures']}');
    } finally {
      // The key's own count lags behind the last sends (the first run's row was read after
      // eight seconds and came out 0.09 USD short): wait until two reads agree.
      var last = -1.0;
      for (var i = 0; i < 18 && budget.spentUsd > 0; i++) {
        await Future<void>.delayed(const Duration(seconds: 10));
        // A read that fails must not cost the run its ledger row: `finish` copes without.
        final double now;
        try {
          now = (await provider.keyStatus(key)).usageUsd;
        } on Object {
          break;
        }
        if (now == last) break;
        last = now;
      }
      final row = await budget.finish(
          note: 'phases ${phases.where((p) => p != 'report').join(', ')}'
              '${round.capReached ? '; stopped at the cap' : ''}');
      if (row.spentUsd > 0 || budget.spentUsd > 0) appendLedgerRow(row);
      stdout.writeln('Ledger: ${row.markdown}');
      provider.close();
    }
  },
      skip: storyInputsSkip ??
          (key == null || key.isEmpty
              ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money; run by the owner)'
              : false),
      timeout: Timeout.none);
}
