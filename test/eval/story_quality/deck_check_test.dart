// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show WordCheck;

import '../ai_scan_eval.dart' show RecordingClient, modelIdOf;
import '../language_check_measure.dart' show bundledWordLists;
import '../story_inputs.dart' show storyInputsSkip;
import 'deck_check.dart';
import 'judges.dart';
import 'ledger.dart';
import 'round_0.dart' show todaysWriter;
import 'third_judge.dart';

/// The deck check of plan new-cards, live (costs money, run with the owner's eval key):
///
///     KRITZEL_EVAL_OPENROUTER_KEY=… flutter test test/eval/story_quality/deck_check_test.dart
///
/// - `KRITZEL_DECK_PHASES`: the phases this run may ask in (`stories`, `screen`, `pairs`,
///   `safety`; default all). Every answer is kept, so a later run asks only what is missing.
/// - `KRITZEL_DECK_SMOKE`: only this many cells in this run (a first look that the rig works).
///
/// The run's cap is what the plan has left of its 1.00 USD in `budget.json` by the ledger; the
/// run appends its row to `docs/evaluations/story-quality.md`. Set M only: stories and answers
/// go to `build/eval/story-quality/round-1b/`.
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  // `KRITZEL_DECK_THIRD_JUDGE=1`: a third judge for the pairs the two seated judges split
  // (Decision 16), after the known-groups check; with what the plan has left of its cap.
  test('a third judge for the split pairs', () async {
    HttpOverrides.global = null;
    RecordingClient client() => RecordingClient(http.Client(), key!);
    final provider = OpenAiCompatibleProvider(http: client());
    final live = await provider.models();
    final prices = {
      for (final m in live)
        m.id: (
          promptUsdPerToken: m.promptUsdPerToken,
          completionUsdPerToken: m.completionUsdPerToken
        ),
    };
    final judges = JudgeSet.load();
    final budget = await startPlanRun(
        plan: deckCheckPlan,
        round: deckCheckRound,
        keyStatus: () => provider.keyStatus(key!));
    stdout.writeln('The run\'s cap: ${budget.capUsd.toStringAsFixed(4)} USD');
    final check = DeckCheck(
        apiKey: key!,
        http: client,
        budget: budget,
        judges: judges,
        words: WordCheck(bundledWordLists()),
        writer: todaysWriter(),
        prices: prices,
        phases: const {});
    try {
      final split = await check.splitPairs();
      stdout.writeln('${split.length} split pairs');
      final result = await thirdJudge(
          apiKey: key,
          http: client,
          budget: budget,
          judges: judges,
          split: split,
          prices: prices,
          say: stdout.writeln);
      stdout
        ..writeln('Tried: ${result.tried}')
        ..writeln('Judge: ${result.judge} ${result.note}')
        ..writeln('Picks: ${result.picks}');
    } finally {
      var last = -1.0;
      for (var i = 0; i < 18 && budget.spentUsd > 0; i++) {
        await Future<void>.delayed(const Duration(seconds: 10));
        final double now;
        try {
          now = (await provider.keyStatus(key)).usageUsd;
        } on Object {
          break;
        }
        if (now == last) break;
        last = now;
      }
      final row =
          await budget.finish(note: 'a third judge for the split pairs');
      if (row.spentUsd > 0 || budget.spentUsd > 0) appendLedgerRow(row);
      stdout.writeln('Ledger: ${row.markdown}');
      provider.close();
    }
  },
      skip: storyInputsSkip ??
          (key == null || key.isEmpty || env['KRITZEL_DECK_THIRD_JUDGE'] != '1'
              ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY and KRITZEL_DECK_THIRD_JUDGE=1'
              : false),
      timeout: Timeout.none);

  test('the deck check: round 1\'s deck against the study\'s', () async {
    HttpOverrides.global = null; // real network for this run only
    RecordingClient client() => RecordingClient(http.Client(), key!);
    final provider = OpenAiCompatibleProvider(http: client());
    final writer = todaysWriter();
    final judges = JudgeSet.load();
    final live = await provider.models();
    final listed = {for (final m in live) m.id: m};
    expect(judges.missingJudges(listed.keys), isEmpty,
        reason: 'judges.json names a model OpenRouter does not list');
    for (final model in [writer, deckCheckWriter]) {
      final info = listed[modelIdOf(model)];
      expect(info, isNotNull, reason: '$model is not on the live list');
      stdout.writeln('$model: '
          '${(info!.promptUsdPerToken * 1e6).toStringAsFixed(3)} / '
          '${(info.completionUsdPerToken * 1e6).toStringAsFixed(3)} USD per '
          'million tokens');
    }
    final phases = {
      for (final p in (env['KRITZEL_DECK_PHASES'] ?? deckCheckPhases.join(','))
          .split(','))
        if (p.trim().isNotEmpty) p.trim(),
    };
    expect(deckCheckPhases, containsAll(phases));
    final budget = await startPlanRun(
        plan: deckCheckPlan,
        round: deckCheckRound,
        keyStatus: () => provider.keyStatus(key!));
    stdout.writeln('The run\'s cap: ${budget.capUsd.toStringAsFixed(4)} USD');
    final check = DeckCheck(
      apiKey: key!,
      http: client,
      budget: budget,
      judges: judges,
      words: WordCheck(bundledWordLists()),
      writer: writer,
      prices: {
        for (final m in live)
          m.id: (
            promptUsdPerToken: m.promptUsdPerToken,
            completionUsdPerToken: m.completionUsdPerToken
          ),
      },
      phases: phases,
      capUsd: budget.capUsd,
      smoke: int.tryParse(env['KRITZEL_DECK_SMOKE'] ?? ''),
      say: stdout.writeln,
    );
    stdout.writeln('Estimate with 22 pairs: '
        '${check.estimateUsd(22).toStringAsFixed(4)} USD; pairs left out for '
        'cost: ${check.leftOut}; fits: ${check.fits}');
    try {
      final report = await check.run();
      stdout
        ..writeln('Stop rule: ${report['stopRule']}')
        ..writeln('Pairs: ${report['pairs']}')
        ..writeln('Spent in this run: ${report['spentThisRun']}')
        ..writeln('Notes: ${report['notes']}')
        ..writeln('Failures: ${report['failures']}');
    } finally {
      // The key's own count lags behind the last sends: wait until two reads agree.
      var last = -1.0;
      for (var i = 0; i < 18 && budget.spentUsd > 0; i++) {
        await Future<void>.delayed(const Duration(seconds: 10));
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
              '${check.capReached ? '; stopped at the cap' : ''}');
      if (row.spentUsd > 0 || budget.spentUsd > 0) appendLedgerRow(row);
      stdout.writeln('Ledger: ${row.markdown}');
      provider.close();
    }
  },
      skip: storyInputsSkip ??
          (key == null || key.isEmpty || env['KRITZEL_DECK_THIRD_JUDGE'] == '1'
              ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money; run by the owner)'
              : false),
      timeout: Timeout.none);
}
