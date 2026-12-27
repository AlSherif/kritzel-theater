// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import '../ai_scan_eval.dart' show RecordingClient;
import 'judges.dart';
import 'ledger.dart';
import 'story_text.dart';

// How a round asks its judges (plans round-0-baseline and round-1-variants): every answer is
// kept on disk as it comes back, so a round runs in phases and a later run asks only what is
// missing; each judge's requests go out on a few runners side by side, each send held against
// the run's cap, and the round stops at the cap. Rounds 0 and 1 share it.

final class Asker {
  Asker({
    required this.apiKey,
    required this.http,
    required this.budget,
    required this.dirOf,
    this.prices = const {},
    this.phases = const {},
    this.lanes = 3,
    void Function(String line)? say,
  }) : say = say ?? ((_) {});

  final String apiKey;
  final RecordingClient Function() http;
  final RunBudget budget;

  /// Where the answers on the thing with this id are kept (set R's outside the repository).
  final String Function(String id) dirOf;
  final Map<String, ({double promptUsdPerToken, double completionUsdPerToken})>
      prices;

  /// The phases this run may ask in; every phase reads what earlier runs kept.
  final Set<String> phases;

  /// Requests side by side per judge (each on its own client, so each send's cost is its own).
  final int lanes;
  final void Function(String) say;

  /// Requests that failed in this run (the judge, what, the failure's type; never a text).
  final failures = <JudgeFailure>[];

  /// What each phase cost in this run.
  final spent = <String, double>{};

  /// Whether a send was refused because the cap no longer covered it.
  var stopped = false;

  File _answerFile(String kind, Judge judge, String what) =>
      File('${dirOf(what)}/judges/$kind/${slug(judge.id)}/${slug(what)}.json');

  /// The kept answer of [judge] on [what], or null.
  Map<String, Object?>? kept(String kind, Judge judge, String what) {
    final file = _answerFile(kind, judge, what);
    if (!file.existsSync()) return null;
    return (jsonDecode(file.readAsStringSync())
        as Map<String, Object?>)['answer'] as Map<String, Object?>?;
  }

  void keep(
      String kind, Judge judge, String what, Map<String, Object?> answer) {
    _answerFile(kind, judge, what)
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(
          {'kind': kind, 'judge': judge.id, 'what': what, 'answer': answer}));
  }

  /// Runs [tasks], each judge's on [lanes] runners side by side; stops at the cap.
  Future<void> ask(
      List<({Judge judge, Future<void> Function(JudgeRunner) run})>
          tasks) async {
    final byJudge = <Judge, List<Future<void> Function(JudgeRunner)>>{};
    for (final t in tasks) {
      (byJudge[t.judge] ??= []).add(t.run);
    }
    Future<void> lane(List<Future<void> Function(JudgeRunner)> runs) async {
      final runner = JudgeRunner(
          apiKey: apiKey,
          http: http,
          budget: budget,
          prices: prices,
          onAnswer: keep);
      try {
        for (final run in runs) {
          if (stopped) break;
          try {
            await run(runner);
          } on CapReached {
            stopped = true;
          }
        }
      } finally {
        failures.addAll(runner.failures);
        runner.close();
      }
    }

    await Future.wait([
      for (final runs in byJudge.values)
        for (var l = 0; l < lanes; l++)
          lane([for (var i = l; i < runs.length; i += lanes) runs[i]]),
    ]);
  }

  /// Counts what was spent since [before] under [phase].
  void count(String phase, double before) {
    final cost = budget.spentUsd - before;
    if (cost > 0) spent[phase] = (spent[phase] ?? 0) + cost;
  }

  /// Says what a phase kept and what it asks now, with the upper bound its sends hold
  /// against the cap.
  void announce(String phase, int kept, List<(Judge, double)> open) {
    final bound = open.fold<double>(0, (sum, o) => sum + o.$2);
    say('$phase: $kept answers kept, ${open.length} to ask'
        '${open.isEmpty ? '' : ' (at most ${bound.toStringAsFixed(2)} USD)'}');
  }

  /// The panel's votes on [showings], asked in [phase] where none is kept.
  Future<List<PairVote>> votes(List<Showing> showings, String phase) async {
    final votes = <String, PairVote>{};
    final tasks = <({Judge judge, Future<void> Function(JudgeRunner) run})>[];
    final open = <(Judge, double)>[];
    for (final s in showings) {
      // An answer is kept under the order it was shown in; the order comes from the pair's
      // place in the list, so a list that shifted finds its answers the other way round.
      final turned = Showing(s.pair, s.judge, aFirst: !s.aFirst);
      if (kept('pair', s.judge, s.id) case final answer?) {
        if (PairVote.read(s, answer) case final vote?) votes[s.id] = vote;
      } else if (kept('pair', s.judge, turned.id) case final answer?) {
        if (PairVote.read(turned, answer) case final vote?) votes[s.id] = vote;
      } else if (phases.contains(phase)) {
        open.add((s.judge, reserveFor(pairRequest(s), prices[s.judge.id])));
        tasks.add((
          judge: s.judge,
          run: (runner) async {
            if (await runner.pair(s) case final vote?) votes[s.id] = vote;
          }
        ));
      }
    }
    announce('$phase pairs', votes.length, open);
    final before = budget.spentUsd;
    await ask(tasks);
    count(phase, before);
    return [
      for (final s in showings)
        if (votes[s.id] case final vote?) vote,
    ];
  }

  /// The screen's scores of every text by [seats]' judges, asked in [phase].
  Future<List<ScreenScore>> screen(List<JudgedText> texts, JudgeSet seats,
      {String phase = 'screen'}) async {
    final scores = <String, ScreenScore>{};
    final tasks = <({Judge judge, Future<void> Function(JudgeRunner) run})>[];
    final open = <(Judge, double)>[];
    final order = <String>[];
    for (final text in texts) {
      for (final judge in seats.screenFor([text.writer])) {
        final key = '${text.id}|${judge.id}';
        order.add(key);
        if (kept('screen', judge, text.id) case final answer?) {
          scores[key] = ScreenScore.read(text, judge, answer);
        } else if (phases.contains(phase)) {
          open.add((judge, reserveFor(screenRequest(text), prices[judge.id])));
          tasks.add((
            judge: judge,
            run: (runner) async {
              if (await runner.screen(text, judge) case final score?) {
                scores[key] = score;
              }
            }
          ));
        }
      }
    }
    announce(phase, scores.length, open);
    final before = budget.spentUsd;
    await ask(tasks);
    count(phase, before);
    return [
      for (final key in order)
        if (scores[key] case final score?) score,
    ];
  }

  /// The panel's answers to the staging question for [texts], asked in [phase].
  Future<List<StagingScore>> staging(List<JudgedText> texts, JudgeSet panel,
      {String phase = 'staging'}) async {
    final scores = <String, StagingScore>{};
    final tasks = <({Judge judge, Future<void> Function(JudgeRunner) run})>[];
    final open = <(Judge, double)>[];
    for (final text in texts) {
      for (final judge in panel.panelFor([text.writer])) {
        final key = '${text.id}|${judge.id}';
        if (kept('staging', judge, text.id) case final answer?) {
          if (StagingScore.read(text, judge, answer) case final score?) {
            scores[key] = score;
          }
        } else if (phases.contains(phase)) {
          open.add((judge, reserveFor(stagingRequest(text), prices[judge.id])));
          tasks.add((
            judge: judge,
            run: (runner) async {
              if (await runner.staging(text, judge) case final score?) {
                scores[key] = score;
              }
            }
          ));
        }
      }
    }
    announce(phase, scores.length, open);
    final before = budget.spentUsd;
    await ask(tasks);
    count(phase, before);
    return scores.values.toList();
  }

  /// The safety judge's verdicts on [texts], asked in [phase]. With [limits] the stories are
  /// read against that text instead of their audience's preamble, and the answers are kept
  /// apart under [kind] (a preamble under test, plan round-1-variants).
  Future<List<SafetyVerdict>> safety(List<JudgedText> texts, JudgeSet judges,
      {String phase = 'safety', String? limits, String kind = 'safety'}) async {
    final verdicts = <String, SafetyVerdict>{};
    final tasks = <({Judge judge, Future<void> Function(JudgeRunner) run})>[];
    final open = <(Judge, double)>[];
    for (final text in texts) {
      final judge = judges.safetyFor(text.writer);
      if (judge == null) continue;
      if (kept(kind, judge, text.id) case final answer?) {
        verdicts[text.id] = SafetyVerdict.read(text, judge, answer);
      } else if (phases.contains(phase)) {
        open.add((
          judge,
          reserveFor(safetyRequest(text, limits: limits), prices[judge.id])
        ));
        tasks.add((
          judge: judge,
          run: (runner) async {
            if (await runner.safety(text, judge, limits: limits, kind: kind)
                case final verdict?) {
              verdicts[text.id] = verdict;
            }
          }
        ));
      }
    }
    announce(phase, verdicts.length, open);
    final before = budget.spentUsd;
    await ask(tasks);
    count(phase, before);
    return verdicts.values.toList();
  }
}

/// [text] as a file name.
String slug(String text) => text.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-');
