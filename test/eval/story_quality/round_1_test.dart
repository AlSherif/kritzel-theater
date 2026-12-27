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
import 'cards/draft_cards.dart';
import 'judges.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'round_0.dart' show todaysWriter;
import 'round_1.dart';

/// Round 1 of the story-quality rounds, live (plan round-1-variants; costs money, run by the
/// owner or with the owner's eval key):
///
///     KRITZEL_EVAL_OPENROUTER_KEY=… KRITZEL_REAL_SCAN_RECORDS=… \
///       flutter test test/eval/story_quality/round_1_test.dart
///
/// - `KRITZEL_ROUND1_PHASES`: the phases this run may ask in (`pipelines`, `screen`, `pairs`,
///   `variants`, `variantPairs`, `staging`, `safety`; default all). Every answer is kept, so a
///   later run asks only what is missing, and the report is written from what is there.
/// - `KRITZEL_ROUND1_COUNTS`: `leadPairs:16,modelJobs:12` … (see `Round1Counts`).
/// - `KRITZEL_ROUND1_MODELS`: the candidate writer models to run, by short name
///   (`haiku,flash,sonnet`; default all).
/// - `KRITZEL_ROUND1_PASSES`: how many passes on the weakest cards are run
///   (`cards/passes/pass-<n>.json`; default 0).
/// - `KRITZEL_ROUND1_SMOKE`: write only this many stories per pipeline in this run (a first
///   look that the rig works).
/// - `KRITZEL_REAL_SCAN_RECORDS`: set R's scan records; unset, the round runs set M only.
///
/// The run's cap is what the plan has left of its cap in `budget.json` by the ledger; the run
/// appends its row to `docs/evaluations/story-quality.md`. Set M's stories and answers go to
/// `build/eval/story-quality/round-1/`, everything of set R to
/// `../kritzel-theater-evaldata/story-quality/real/round-1/`.
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('round 1: the pipelines, the winner\'s variants, the writer models',
      () async {
    HttpOverrides.global = null; // real network for this run only
    RecordingClient client() => RecordingClient(http.Client(), key!);
    final provider = OpenAiCompatibleProvider(http: client());
    final writer = todaysWriter();
    final judges = JudgeSet.load();
    final live = await provider.models();
    final listed = {for (final m in live) m.id: m};
    final names = {
      for (final n
          in (env['KRITZEL_ROUND1_MODELS'] ?? candidateModels.keys.join(','))
              .split(','))
        if (n.trim().isNotEmpty) n.trim(),
    };
    expect(candidateModels.keys, containsAll(names));
    final models = {
      for (final e in candidateModels.entries)
        if (names.contains(e.key)) e.key: e.value,
    };
    // Before anything is spent: every judge, substitute, the writer and every candidate
    // writer model is on the live list, with its price.
    expect(judges.missingJudges(listed.keys), isEmpty,
        reason: 'judges.json names a model OpenRouter does not list');
    for (final model in [writer, ...models.values]) {
      final info = listed[modelIdOf(model)];
      expect(info, isNotNull, reason: '$model is not on the live list');
      stdout.writeln('$model: '
          '${(info!.promptUsdPerToken * 1e6).toStringAsFixed(3)} / '
          '${(info.completionUsdPerToken * 1e6).toStringAsFixed(3)} USD per '
          'million tokens');
    }
    int count(String name, int fallback) {
      for (final part in (env['KRITZEL_ROUND1_COUNTS'] ?? '').split(',')) {
        final [id, ...value] = part.split(':');
        if (id.trim() == name && value.isNotEmpty) return int.parse(value[0]);
      }
      return fallback;
    }

    const d = Round1Counts();
    final phases = {
      for (final p in (env['KRITZEL_ROUND1_PHASES'] ?? round1Phases.join(','))
          .split(','))
        if (p.trim().isNotEmpty) p.trim(),
    };
    expect(round1Phases, containsAll(phases));
    final budget = await startPlanRun(
        plan: round1Plan,
        round: round1Name,
        keyStatus: () => provider.keyStatus(key!));
    final round = Round1(
      apiKey: key!,
      http: client,
      budget: budget,
      judges: judges,
      matrix: Matrix.load(),
      cards: DraftCards.load(),
      words: WordCheck(bundledWordLists()),
      writer: writer,
      realSet: loadRealSet(),
      prices: {
        for (final m in live)
          m.id: (
            promptUsdPerToken: m.promptUsdPerToken,
            completionUsdPerToken: m.completionUsdPerToken
          ),
      },
      counts: Round1Counts(
        leadPairs: count('leadPairs', d.leadPairs),
        otherPairs: count('otherPairs', d.otherPairs),
        editPairs: count('editPairs', d.editPairs),
        exemplarPairs: count('exemplarPairs', d.exemplarPairs),
        exemplarBasePairs: count('exemplarBasePairs', d.exemplarBasePairs),
        spiceJobs: count('spiceJobs', d.spiceJobs),
        spicePairs: count('spicePairs', d.spicePairs),
        preamblePairs: count('preamblePairs', d.preamblePairs),
        lengthPairs: count('lengthPairs', d.lengthPairs),
        modelJobs: count('modelJobs', d.modelJobs),
        dearModelJobs: count('dearModelJobs', d.dearModelJobs),
        flashSetMJobs: count('flashSetMJobs', d.flashSetMJobs),
        modelPairs: count('modelPairs', d.modelPairs),
        sarcasticPairs: count('sarcasticPairs', d.sarcasticPairs),
        passPairs: count('passPairs', d.passPairs),
        staging: count('staging', d.staging),
      ),
      phases: phases,
      models: models,
      passes: int.parse(env['KRITZEL_ROUND1_PASSES'] ?? '0'),
      smoke: int.tryParse(env['KRITZEL_ROUND1_SMOKE'] ?? ''),
      say: stdout.writeln,
    );
    try {
      final report = await round.run();
      stdout
        ..writeln('Decision: ${report['decision']}')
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
