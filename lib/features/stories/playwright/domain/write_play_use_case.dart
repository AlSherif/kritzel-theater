// SPDX-License-Identifier: AGPL-3.0-or-later

import 'deal.dart' show DealtCards;
import 'play.dart';
import 'play_commission.dart';
import 'playwright_port.dart';
import 'story_plan.dart';

/// What the writer's pipeline has done so far (ADR-0038: deal → plan → play → edit → stage),
/// for a caller that shows the family what is happening while they wait (plan writer-pipeline,
/// Decision 4: a sink beside the result). No story text but the title and the first line.
sealed class WriteProgress {
  const WriteProgress();
}

/// The cards are dealt: the tone, the genre and the idea of this story.
final class ProgressDealt extends WriteProgress {
  const ProgressDealt(this.cards);

  final DealtCards cards;
}

/// The story is planned; [title] is the plan's working title, when it has one.
final class ProgressPlanned extends WriteProgress {
  const ProgressPlanned(this.title);

  final String? title;
}

/// The play is written; [firstLine] is its first spoken line and [speaker] who says it (null:
/// the narrator, or a play without a line).
final class ProgressPlayed extends WriteProgress {
  const ProgressPlayed(this.firstLine, {this.speaker});

  final String? firstLine;
  final String? speaker;
}

/// The play is edited.
final class ProgressEdited extends WriteProgress {
  const ProgressEdited();
}

/// The play is staged: the story is ready.
final class ProgressStaged extends WriteProgress {
  const ProgressStaged();
}

/// What the play steps made: the [play] (null when the caller stopped before it was written),
/// its [plan] when one was read, what the play's check still finds ([problems]) and what the
/// steps were paid ([receipt]).
typedef PlayRun = ({
  StoryPlan? plan,
  Play? play,
  List<String> problems,
  StepReceipt receipt
});

/// "Write the play" (ADR-0038; ADR-0002 amendment): the playwright's steps in the order
/// [WriterSteps] names (the plan and the play in one answer or two, then the edit), each
/// reported to [progress]. Before every send after the first, [goOn] is asked: false stops
/// there, and nothing more is paid for. A step's [PlaywrightProblem] goes through as it is;
/// [paid] is told every finished step's receipt first, so a caller knows what the steps before
/// a failure cost.
Future<PlayRun> writePlay(
    Playwright playwright, PlayCommission commission, WriterSteps steps,
    {void Function(WriteProgress)? progress,
    bool Function()? goOn,
    void Function(StepReceipt)? paid}) async {
  var receipt = StepReceipt.none;
  void took(StepReceipt step) {
    receipt += step;
    paid?.call(step);
  }

  bool stopped() => !(goOn?.call() ?? true);
  progress?.call(ProgressDealt(commission.cards));
  StoryPlan? plan;
  Played played;
  if (steps.planAndPlayTogether) {
    final both = await playwright.planAndWrite(commission);
    plan = both.plan;
    played = both;
    took(both.receipt);
    progress?.call(ProgressPlanned(_titleOf(plan) ?? both.play.title));
  } else {
    final planned = await playwright.plan(commission);
    plan = planned.plan;
    took(planned.receipt);
    progress?.call(ProgressPlanned(_titleOf(plan)));
    if (stopped()) {
      return (
        plan: plan,
        play: null,
        problems: const <String>[],
        receipt: receipt
      );
    }
    played = await playwright.write(commission, plan);
    took(played.receipt);
  }
  final first = played.play.firstLine;
  progress?.call(ProgressPlayed(first?.text, speaker: first?.speaker));
  if (steps.edit && !stopped()) {
    played = await playwright.edit(commission, plan, played.play);
    took(played.receipt);
    progress?.call(const ProgressEdited());
  }
  return (
    plan: plan,
    play: played.play,
    problems: played.problems,
    receipt: receipt
  );
}

String? _titleOf(StoryPlan? plan) =>
    plan == null || plan.title.trim().isEmpty ? null : plan.title.trim();
