// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import '../ai_scan_eval.dart' show RecordingClient;
import 'asking.dart';
import 'deck_check.dart';
import 'judges.dart';
import 'known_groups.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'pipeline/text_calls.dart' show Price;
import 'round_0.dart';

// A third judge for the deck check's split pairs (plan new-cards, Decision 16; the owner,
// 2026-12-28: "3. yes"). The panel's third seat stayed empty for stories a Gemini model wrote:
// Gemini's own judge sits out, and the fourth family's judge was refused under
// `data_collection: "deny"`. A candidate of a family not yet seated is first held against the
// known-groups check on round 0's material of set M (references against the dull controls and
// against round 0's stories, read from disk; nothing is written again); only a judge that
// passes reads the pairs the two seated judges split. A candidate that is refused costs
// nothing and the next one is tried.
//
// The live run of 2026-12-28: the first candidate, Mistral Large 4, answered all 22
// known-groups pairs with output the gateway could not read, repairs included; that used up
// what the plan had left (0.1444 USD), no judge passed, and the split pairs stay split.

/// The candidates, in order: strong models of families the panel does not seat.
const thirdJudgeCandidates = [
  Judge('mistralai/mistral-large-4-0', effort: 'low'),
  Judge('deepseek/deepseek-v4-pro', effort: 'low'),
  Judge('moonshotai/kimi-k3.1-pro', effort: 'low'),
  Judge('qwen/qwen3.5-397b-a17b', effort: 'low'),
];

/// What the third judge's part found: numbers only.
typedef ThirdJudgeResult = ({
  Judge? judge,
  List<Map<String, Object?>> tried,
  Map<String, String> picks,
  String note,
});

/// A judge set whose panel is [judge] alone (the screen and the safety seat are not asked).
JudgeSet _alone(Judge judge, JudgeSet from) =>
    JudgeSet(screen: from.screen, panel: [judge], safety: from.safety);

/// Tries [candidates] in order; the first that passes the known-groups check reads [split]
/// (the deck check's pairs, N as `a`). Stops before a send the plan's rest no longer covers.
Future<ThirdJudgeResult> thirdJudge({
  required String apiKey,
  required RecordingClient Function() http,
  required RunBudget budget,
  required JudgeSet judges,
  required List<StoryPair> split,
  Map<String, Price> prices = const {},
  List<Judge> candidates = thirdJudgeCandidates,
  String round0Dir = round0Out,
  String out = deckCheckOut,
  Round0Counts counts = const Round0Counts(),
  void Function(String line)? say,
}) async {
  say ??= (_) {};
  // Round 0's known-groups pairs of set M, planned by round 0's own rule from what is on disk.
  final round0 = Round0(
      apiKey: apiKey,
      http: http,
      budget: budget,
      judges: judges,
      matrix: Matrix.load(),
      out: round0Dir,
      phases: const {});
  final planned = planRound0Pairs(
      references: round0.references,
      controls: round0.controls,
      stories: round0.loadWritten(),
      types: round0.referenceTypes,
      counts: counts);
  final known = [
    for (final p in planned.all)
      if (planned.knownIds.contains(p.id) &&
          !isRealId(p.a.id) &&
          !isRealId(p.b.id))
        p,
  ];
  final tried = <Map<String, Object?>>[];
  for (final judge in candidates) {
    final seats = _alone(judge, judges);
    double estimate(int votes) {
      final price = prices[judge.id];
      return votes *
          (price == null
              ? deckCosts.vote
              : 3200 * price.promptUsdPerToken +
                  400 * price.completionUsdPerToken);
    }

    if (estimate(known.length + split.length) >
        budget.capUsd - budget.spentUsd) {
      tried
          .add({'judge': judge.id, 'outcome': 'not asked: above what is left'});
      continue;
    }
    final check = Asker(
        apiKey: apiKey,
        http: http,
        budget: budget,
        dirOf: (_) => '$out/third-judge',
        prices: prices,
        phases: const {'known'},
        say: say);
    // Two pairs first: a candidate that is refused or cannot keep to the answer's form shows it
    // there, before the rest is paid for (the first live run asked all 22 at once and lost
    // 0.14 USD to a judge whose every answer was invalid).
    final probe =
        await check.votes(showingsOf(known.take(2).toList(), seats), 'known');
    if (probe.isEmpty) {
      tried.add({
        'judge': judge.id,
        'outcome': 'no verdicts',
        'votes': 0,
        'failures': {for (final f in check.failures) f.failure}.toList(),
      });
      if (check.stopped) break;
      continue;
    }
    final votes = await check.votes(showingsOf(known, seats), 'known');
    if (votes.length < known.length * 0.9) {
      final kinds = {for (final f in check.failures) f.failure};
      tried.add({
        'judge': judge.id,
        'outcome': 'no verdicts',
        'votes': votes.length,
        'failures': kinds.toList(),
      });
      if (check.stopped) break;
      continue;
    }
    final trust = knownGroups(votes).single;
    tried.add({
      'judge': judge.id,
      'outcome': trust.trusted ? 'trusted' : 'not trusted',
      'overControls': trust.overControls,
      'controlPairs': trust.controlPairs,
      'overStories': trust.overStories,
      'storyPairs': trust.storyPairs,
    });
    say(trust.line);
    if (!trust.trusted) continue;
    final asker = Asker(
        apiKey: apiKey,
        http: http,
        budget: budget,
        dirOf: (_) => '$out/third-judge',
        prices: prices,
        phases: const {'pairs'},
        say: say);
    final read = await asker.votes(showingsOf(split, seats), 'pairs');
    final picks = {
      for (final v in read)
        v.pair.a.cell ?? v.pair.id: v.preferred.id == v.pair.a.id ? 'N' : 'R',
    };
    File('$out/third-judge.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
        'judge': judge.id,
        'tried': tried,
        'picks': picks,
        'reasons': {
          for (final v in read) v.pair.a.cell ?? v.pair.id: v.why,
        },
      }));
    return (
      judge: judge,
      tried: tried,
      picks: picks,
      note: read.length == split.length
          ? ''
          : '${read.length} of ${split.length} split pairs were read',
    );
  }
  return (
    judge: null,
    tried: tried,
    picks: const <String, String>{},
    note: 'no candidate passed',
  );
}
