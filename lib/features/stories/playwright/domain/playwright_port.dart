// SPDX-License-Identifier: AGPL-3.0-or-later

import 'play.dart';
import 'play_commission.dart';
import 'story_plan.dart';

/// The playwright (ADR-0038, decision 2): plans a story and writes it as a play in plain text,
/// with none of the stage grammar. Implemented in `playwright/data` over `ai_access`'s gateway
/// (text requests, the slot `writer`; ADR-0005: the port in the consumer). Every method throws
/// a [PlaywrightProblem]; nothing is sent without the family's tap (the caller asks for consent
/// and the cost gate with [estimateCostUsd] first). Each answer is checked ([playProblems]) and
/// asked again once when the check finds something.
abstract interface class Playwright {
  /// Plans the story and writes the play in one answer (the confirmed pipeline of round 1).
  Future<PlannedPlay> planAndWrite(PlayCommission commission);

  /// Plans the story.
  Future<Planned> plan(PlayCommission commission);

  /// Writes the play to [plan].
  Future<Played> write(PlayCommission commission, StoryPlan plan);

  /// Reads [play] cold and writes it again, better (the edit step; off since round 1).
  Future<Played> edit(PlayCommission commission, StoryPlan? plan, Play play);

  /// Changes [play] as the family asks in [requests]; [plan] when the session still has it.
  /// What the requests don't touch stays word for word.
  Future<Played> revise(PlayCommission commission, StoryPlan? plan, Play play,
      List<String> requests);

  /// What writing a play for [commission] may cost at most in USD, every send of [steps]
  /// with its repair (a change round's [revise] instead with [revising]); null when the price
  /// is unknown (offline, not connected, no consent yet).
  Future<double?> estimateCostUsd(PlayCommission commission,
      {required WriterSteps steps, bool revising = false});

  /// What writing a play in [language] may cost at most for the largest commission.
  Future<double?> maxCostUsd(String language, {required WriterSteps steps});
}

/// Which steps write a story (ADR-0038, decision 1; plan writer-pipeline, Decision 1): a small
/// configuration, so a later round can change it without code.
final class WriterSteps {
  const WriterSteps(
      {this.single = false,
      this.planAndPlayTogether = true,
      this.edit = false});

  /// Round 1's confirmed pipeline (C): the plan and the play as one answer, no edit step, then
  /// the stager.
  static const pipeline = WriterSteps();

  /// The single call (the writer before the pipeline): the fallback until the final round
  /// confirms the pipeline (plan writer-pipeline, Decision 10).
  static const singleCall = WriterSteps(single: true);

  /// The plan's own shape (variant D): plan, play and edit as three answers.
  static const planPlayEdit =
      WriterSteps(planAndPlayTogether: false, edit: true);

  /// One call writes plot, lines and staging at once; no playwright is asked.
  final bool single;

  /// The plan and the play come in one answer.
  final bool planAndPlayTogether;

  /// The cold edit runs after the play.
  final bool edit;

  /// How many text answers a first write asks for.
  int get textSends =>
      single ? 0 : (planAndPlayTogether ? 1 : 2) + (edit ? 1 : 0);
}

/// What a step of the playwright cost and under which rules it was written.
final class StepReceipt {
  const StepReceipt(
      {this.model,
      this.costUsd,
      this.sends = 1,
      this.audience = 'child',
      this.extraRules = false});

  static const none = StepReceipt(sends: 0);

  final String? model;

  /// What the sends cost as the provider reported it; null when it didn't say.
  final double? costUsd;
  final int sends;

  /// The id of the audience whose rules the answer was written under, and whether the parent's
  /// extra rules were in force.
  final String audience;
  final bool extraRules;

  /// This receipt and [next]'s together; the rules are [next]'s.
  StepReceipt operator +(StepReceipt next) => StepReceipt(
        model: next.model ?? model,
        costUsd: costUsd == null && next.costUsd == null
            ? null
            : (costUsd ?? 0) + (next.costUsd ?? 0),
        sends: sends + next.sends,
        audience: next.sends == 0 ? audience : next.audience,
        extraRules: next.sends == 0 ? extraRules : next.extraRules,
      );
}

/// A plan as the playwright wrote it.
final class Planned {
  const Planned(this.plan, this.receipt);

  final StoryPlan plan;
  final StepReceipt receipt;
}

/// A play as the playwright wrote it; [problems] is what its check still finds (a lost own
/// line, a play too long: the play is kept, never dropped).
final class Played {
  Played(this.play, this.receipt, {List<String> problems = const []})
      : problems = List.unmodifiable(problems);

  final Play play;
  final StepReceipt receipt;
  final List<String> problems;
}

/// A plan and its play from one answer; [plan] is null when the answer held a play only.
final class PlannedPlay extends Played {
  PlannedPlay(this.plan, super.play, super.receipt, {super.problems});

  final StoryPlan? plan;
}

/// Why the playwright failed. [text] is the last answer that came back before the problem
/// (paid for, never dropped), [receipt] what the sends so far cost.
sealed class PlaywrightProblem implements Exception {
  const PlaywrightProblem({this.text, this.receipt = StepReceipt.none});

  final String? text;
  final StepReceipt receipt;
}

/// What went wrong with the AI request: `ai_access`'s problems, one to one (the domain imports
/// no other module).
enum PlaywrightAiProblem {
  notConnected,
  noConsent,
  invalidKey,
  noCredit,
  rateLimited,
  freeModelBusy,
  offline,
  providerUnavailable,
  modelUnsupported,
  invalidOutput,
  unsuitable,
}

/// The AI request failed.
final class PlaywrightAiFailed extends PlaywrightProblem {
  const PlaywrightAiFailed(this.problem,
      {this.dailyLimitResetsAt, super.text, super.receipt});

  final PlaywrightAiProblem problem;

  /// When a free model's daily limit resets (UTC), for [PlaywrightAiProblem.rateLimited].
  final DateTime? dailyLimitResetsAt;

  @override
  String toString() => 'PlaywrightAiFailed(${problem.name})';
}

/// The answer is no plan or no play after the one repair: [problems] say why.
final class PlaywrightInvalid extends PlaywrightProblem {
  PlaywrightInvalid(List<String> problems, {super.text, super.receipt})
      : problems = List.unmodifiable(problems);

  final List<String> problems;

  @override
  String toString() => 'PlaywrightInvalid($problems)';
}

/// Where the word check found words in the commission: the text's kind and ref
/// ([CommissionText]) and the words.
typedef FlaggedCommissionText = ({
  String kind,
  String? ref,
  List<String> words
});

/// The commission held words not suitable for the [audience]: nothing was sent or spent.
final class PlaywrightUnsuitableRequest extends PlaywrightProblem {
  PlaywrightUnsuitableRequest(List<FlaggedCommissionText> findings,
      {required this.audience})
      : findings = List.unmodifiable(findings);

  final List<FlaggedCommissionText> findings;
  final String audience;

  @override
  String toString() => 'PlaywrightUnsuitableRequest($findings)';
}

/// The answer still held [words] not suitable for the [audience] after the gateway's one word
/// retry; [play] is the play it holds when it can be read (kept: a parent may still choose to
/// see the story).
final class PlaywrightUnsuitableAnswer extends PlaywrightProblem {
  PlaywrightUnsuitableAnswer(List<String> words,
      {required this.audience, this.play, this.plan, super.text, super.receipt})
      : words = List.unmodifiable(words);

  final List<String> words;
  final String audience;
  final Play? play;
  final StoryPlan? plan;

  @override
  String toString() => 'PlaywrightUnsuitableAnswer($words)';
}
