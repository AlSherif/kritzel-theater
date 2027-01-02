// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';

/// A playwright for tests (no request leaves the device): plans and writes a play of two scenes
/// from the commission (the narrator, then the first figure when there is one, the family's
/// own lines word for word); a change round adds one narrator line per request ("Changed: …").
/// [failNext] makes the next call throw; [hold] keeps calls waiting until [release]. Records
/// what it was asked.
class FakePlaywright implements Playwright {
  FakePlaywright({this.title = 'The lost ball', this.estimate = 0.003});

  final String title;
  final double? estimate;

  final commissions = <PlayCommission>[];

  /// The steps asked, in order: `planAndWrite`, `plan`, `write`, `edit`, `revise`.
  final calls = <String>[];
  final revisions = <({Play play, StoryPlan? plan, List<String> requests})>[];
  PlaywrightProblem? failNext;
  Completer<void>? _hold;

  /// The audience every play is written under, and whether the extra rules were in force.
  String audience = 'child';
  bool extraRules = false;

  /// Leaves the family's own lines out of every play.
  bool loseOwnLines = false;

  /// What every play's check still finds.
  List<String> problems = const [];

  /// What [maxCostUsd] answers.
  double? maxCost = 0.006;

  void hold() => _hold = Completer<void>();
  void release() {
    _hold?.complete();
    _hold = null;
  }

  Future<void> _wait(String call, PlayCommission commission) async {
    calls.add(call);
    commissions.add(commission);
    final hold = _hold;
    if (hold != null) await hold.future;
    final fail = failNext;
    if (fail != null) {
      failNext = null;
      throw fail;
    }
  }

  StepReceipt get _receipt => StepReceipt(
      model: 'fake/playwright',
      costUsd: 0.001,
      audience: audience,
      extraRules: extraRules);

  /// The play the fake writes for [commission].
  Play playFor(PlayCommission commission) {
    final hero = commission.figures.firstOrNull?.name;
    return Play(title, [
      [
        const StageBusiness(
            'Morning on the meadow; the sun shines from the left'),
        const PlayLine(null, 'Once upon a time.'),
        if (hero != null) PlayLine(hero, 'Where is my ball?'),
        if (!loseOwnLines)
          // The first of a line's speakers says it; a line for anyone, the hero.
          for (final line in commission.ownLines)
            PlayLine(line.anyone ? hero : line.speakers.firstOrNull, line.text),
      ],
      [
        const StageBusiness('Evening; the lamp glows'),
        const PlayLine(null, 'And there it was.'),
      ],
    ]);
  }

  StoryPlan get _plan => StoryPlan(
      want: 'the ball',
      beats: const ['It is lost.', 'BUT it is found.'],
      title: title,
      text: 'WANT: the ball\nBEATS:\n1. It is lost.\n2. BUT it is found.\n'
          'TITLE: $title');

  @override
  Future<PlannedPlay> planAndWrite(PlayCommission commission) async {
    await _wait('planAndWrite', commission);
    return PlannedPlay(_plan, playFor(commission), _receipt,
        problems: problems);
  }

  @override
  Future<Planned> plan(PlayCommission commission) async {
    await _wait('plan', commission);
    return Planned(_plan, _receipt);
  }

  @override
  Future<Played> write(PlayCommission commission, StoryPlan plan) async {
    await _wait('write', commission);
    return Played(playFor(commission), _receipt, problems: problems);
  }

  @override
  Future<Played> edit(
      PlayCommission commission, StoryPlan? plan, Play play) async {
    await _wait('edit', commission);
    return Played(
        Play(play.title, [
          for (final scene in play.scenes)
            [
              for (final item in scene)
                if (item case PlayLine(speaker: null, :final text))
                  PlayLine(
                      null, text.replaceAll('Once upon a time.', 'One day.'))
                else
                  item,
            ],
        ]),
        _receipt,
        problems: problems);
  }

  @override
  Future<Played> revise(PlayCommission commission, StoryPlan? plan, Play play,
      List<String> requests) async {
    await _wait('revise', commission);
    revisions.add((play: play, plan: plan, requests: requests));
    return Played(
        Play(play.title, [
          ...play.scenes.take(play.scenes.length - 1),
          [
            ...play.scenes.last,
            for (final request in requests) PlayLine(null, 'Changed: $request'),
          ],
        ]),
        _receipt,
        problems: problems);
  }

  @override
  Future<double?> estimateCostUsd(PlayCommission commission,
          {required WriterSteps steps, bool revising = false}) async =>
      steps.single ? 0 : estimate;

  @override
  Future<double?> maxCostUsd(String language,
          {required WriterSteps steps}) async =>
      steps.single ? 0 : maxCost;
}
