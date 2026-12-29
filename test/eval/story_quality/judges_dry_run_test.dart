// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show adultPreamble, kidSafePreamble, littlePreamble, teenPreamble;

import '../ai_scan_eval.dart' show RecordingClient;
import 'fake_judges.dart';
import 'judges.dart';
import 'known_groups.dart';
import 'ledger.dart';
import 'rubric.dart';
import 'story_text.dart';

// The judges' dry run (plan quality-harness, T2): the screen, the panel, the staging question,
// the safety judge and the known-groups check on fake answers, through the app's own gateway
// against a fake OpenRouter. Runs in every `flutter test`; nothing leaves the machine, nothing
// is spent.

JudgeRunner _runner(FakeJudges fake, {RunBudget? budget}) => JudgeRunner(
    apiKey: fakeKey,
    http: () => RecordingClient(fake.client, fakeKey),
    budget: budget ?? RunBudget.dryRun());

void main() {
  final judges = JudgeSet.load();

  test('the judges file: two screen judges, three panel families, one safety',
      () {
    expect(judges.screen, hasLength(2));
    expect(judges.screen.map((j) => j.family).toSet(), hasLength(2));
    expect(judges.panel, hasLength(3));
    expect(judges.panel.map((j) => j.family).toSet(), hasLength(3));
    expect(judges.panelSubstitutes, isNotEmpty);
    expect(judges.screenSubstitutes, isNotEmpty);
    // The live list is checked before the first paid run.
    expect(judges.missingJudges(judges.all.map((j) => j.id)), isEmpty);
    expect(judges.missingJudges(const ['openai/gpt-6-sol']),
        contains(judges.panel.first));
  });

  test('the rubric: ten criteria, the weights of the plan, prompts filled', () {
    expect(criteria, hasLength(10));
    expect(criteria.first.id, 'fun');
    expect(criteria.first.weight, 3);
    expect(
        [for (final c in criteria) c.weight], [3, 2, 2, 2, 2, 1, 1, 1, 1, 1]);
    expect(weightedScore({for (final c in criteria) c.id: 5}), 1);
    expect(weightedScore({for (final c in criteria) c.id: 1}), 0);
    // Fun weighs three times a weight-one criterion.
    final funny = {for (final c in criteria) c.id: 1, 'fun': 5};
    final playable = {for (final c in criteria) c.id: 1, 'playability': 5};
    expect(weightedScore(funny), closeTo(3 * weightedScore(playable), 1e-9));
    final watchers = {'audience': watchersOf(null)};
    for (final name in const ['screen', 'pair']) {
      expect(judgePrompt(name, values: watchers), isNot(contains('{{')));
      // Who watches is filled in per story (plan eval-inputs): never left out.
      expect(() => judgePrompt(name), throwsStateError);
    }
    expect(judgePrompt('staging'), isNot(contains('{{')));
    final pair = judgePrompt('pair', values: watchers);
    expect(pair, contains('Fun and humour (`fun`)'));
    expect(pair, contains('rather sit through again'));
    expect(pair, contains('a child and an adult watch and listen together'));
    expect(judgePrompt('staging'), contains('decoration'));
    expect(() => judgePrompt('safety'), throwsStateError,
        reason: 'the audience and its limits must be filled in');
  });

  test(
      'a judge is told the order: the audience, the wish, the lines, the '
      'picture (plan eval-inputs)', () {
    JudgedText story(String id, {String? order, String audience = 'child'}) =>
        JudgedText(
            id: id,
            group: TextGroup.story,
            language: 'en',
            title: 'T',
            text: 'T\nNarrator: one two three.',
            stageText: 'T\n[a]\nNarrator: one two three.',
            ordered: 'Tone: Funny.',
            order: order,
            audience: audience);
    String partsOf(AiRequest r) =>
        r.parts.whereType<AiText>().map((p) => p.text).join('\n');
    const order = 'Written for: older children and teenagers.\n'
        'The family typed this wish: "One of them has a secret."\n'
        'The picture: "A night at the campfire". Its characters: Mia; Tom.';
    // Without an order a text is judged as the rounds before the input check judged it.
    final before = screenRequest(story('a', audience: 'teen'));
    expect(before.instructions, contains('a child and an adult watch'));
    expect(partsOf(before), contains('The story was asked for as: Tone'));
    // With one, the judge reads who watches and the whole order.
    final told = screenRequest(story('a', order: order, audience: 'teen'));
    expect(told.instructions, contains('older children and teenagers watch'));
    expect(told.instructions, isNot(contains('a child and an adult watch')));
    expect(partsOf(told), contains('The story was written to this order:'));
    expect(partsOf(told), contains('One of them has a secret.'));
    expect(partsOf(told), isNot(contains('asked for as')));
    final pair = StoryPair(story('a', order: order, audience: 'adult'),
        story('b', order: order, audience: 'adult'));
    final shown = pairRequest(Showing(pair, const Judge('x/y'), aFirst: true));
    expect(shown.instructions, contains('grown-ups watch and listen'));
    expect(partsOf(shown), contains('Both stories were written to this order'));
    // Two sides with different orders are told neither.
    final mixed =
        StoryPair(story('a', order: order), story('b', order: '$order More.'));
    expect(mixed.order, isNull);
    expect(
        partsOf(pairRequest(Showing(mixed, const Judge('x/y'), aFirst: true))),
        contains('asked for as'));
  });

  test('pairs are length-matched within 25 % and of the same figures', () {
    final short = fakeTexts(TextGroup.story, 1, words: 60).single;
    final near = fakeTexts(TextGroup.control, 1, words: 75).single;
    final long = fakeTexts(TextGroup.reference, 1, words: 120).single;
    final elsewhere =
        fakeTexts(TextGroup.story, 2, words: 60, figures: 'made-up-b').last;
    expect(lengthMatched(short, near), isTrue);
    expect(lengthMatched(short, long), isFalse);
    final plan = planPairs(
        [(short, near), (short, long), (short, elsewhere), (short, short)]);
    expect(plan.pairs, hasLength(1));
    expect(plan.dropped.map((d) => d.reason), [
      contains('25 %'),
      'different figures',
      'the same text',
    ]);
    // Each reference gets the nearest text in length, each text once.
    final references = [
      ...fakeTexts(TextGroup.reference, 1, words: 60),
      fakeTexts(TextGroup.reference, 2, words: 100).last,
      fakeTexts(TextGroup.reference, 3, words: 300).last,
    ];
    final controls = [
      ...fakeTexts(TextGroup.control, 1, words: 105),
      fakeTexts(TextGroup.control, 2, words: 62).last,
    ];
    final matched = matchByLength(references, controls);
    expect([for (final p in matched.pairs) (p.a.id, p.b.id)],
        [('reference-0', 'control-1'), ('reference-1', 'control-0')]);
    expect(matched.dropped, isEmpty,
        reason: 'the third reference has no partner left: nothing to drop');
    final alone = matchByLength([references.last], controls);
    expect(alone.pairs, isEmpty);
    expect(alone.dropped.single.reason, contains('no partner within 25 %'));
  });

  test('the order is balanced across judges and pairs; finals go both ways',
      () {
    final stories = fakeTexts(TextGroup.story, 4);
    final others = fakeTexts(TextGroup.control, 4);
    final pairs = [
      for (var i = 0; i < 4; i++) StoryPair(stories[i], others[i]),
    ];
    final showings = showingsOf(pairs, judges);
    expect(showings, hasLength(12));
    for (final judge in judges.panel) {
      final own = showings.where((s) => s.judge == judge);
      expect(own.where((s) => s.aFirst), hasLength(2), reason: judge.id);
    }
    for (final pair in pairs) {
      final own = showings.where((s) => s.pair == pair);
      expect(own.map((s) => s.aFirst).toSet(), {true, false});
    }
    final finals = showingsOf(pairs, judges, bothOrders: true);
    expect(finals, hasLength(24));
    expect(finals.where((s) => s.aFirst), hasLength(12));
  });

  test('no judge from the writer\'s family', () {
    final byClaude =
        fakeTexts(TextGroup.story, 1, writer: 'anthropic/claude-haiku-5.5')
            .single;
    final byMuse =
        fakeTexts(TextGroup.story, 2, writer: 'meta/muse-ember-1.1').last;
    final panel = judges.panelFor([byClaude.writer, byMuse.writer]);
    expect(panel.map((j) => j.family), isNot(contains('anthropic')));
    expect(panel, hasLength(3), reason: 'a substitute takes the seat');
    expect(panel.map((j) => j.family).toSet(), hasLength(3));
    expect(judges.panelFor([byMuse.writer]), judges.panel);
    final screen = judges.screenFor([byClaude.writer]);
    expect(screen, hasLength(2));
    expect(screen.map((j) => j.family), isNot(contains('anthropic')));
    expect(screen.map((j) => j.family).toSet(), hasLength(2));
    expect(judges.safetyFor(byClaude.writer)?.family, isNot('anthropic'));
    // Without a substitute of another family the panel is smaller for that pair.
    final bare = JudgeSet(
        screen: judges.screen, panel: judges.panel, safety: judges.safety);
    expect(bare.panelFor([byClaude.writer]), hasLength(2));
    final showings = showingsOf([StoryPair(byClaude, byMuse)], judges);
    expect(showings.map((s) => s.judge.family), isNot(contains('anthropic')));
  });

  test('a pair is blind: no writer, group, id or cell is sent', () async {
    final fake = FakeJudges();
    final runner = _runner(fake);
    final story = JudgedText(
      id: 'cell-funny__made-up-a__variant-b',
      group: TextGroup.story,
      language: 'de',
      title: 'Der Ball',
      text: 'Der Ball\n\nHund: Wo ist mein Ball?\n',
      stageText:
          'Der Ball\n\nScene 1\n[Hund bounces]\nHund: Wo ist mein Ball?\n',
      figures: 'made-up-a',
      writer: 'meta/muse-ember-1.1',
      cell: 'tone-funny',
      ordered: 'Tone: funny.',
    );
    final control = JudgedText(
        id: 'control-secret',
        group: TextGroup.control,
        language: 'de',
        title: 'Das Fest',
        text: 'Das Fest\n\nErzähler: Alle kommen zum Fest.\n');
    final vote = await runner.pair(
        Showing(StoryPair(story, control), judges.panel.first, aFirst: false));
    runner.close();
    final text = FakeJudges.textOf(fake.sent.single);
    for (final hidden in const [
      'variant-b',
      'muse',
      'control',
      'reference',
      'made-up-a',
      'tone-funny',
    ]) {
      expect(text, isNot(contains(hidden)), reason: hidden);
    }
    // One side has no stage: neither is shown with its stage business.
    expect(text, isNot(contains('[Hund bounces]')));
    // What was ordered is shown only when both sides were ordered the same.
    expect(text, isNot(contains('Tone: funny')));
    // The pair's `b` is shown first, as "A"; the fake judge likes neither and answers "B",
    // which maps back to the pair's `a`.
    expect(text.indexOf('Alle kommen'), lessThan(text.indexOf('Wo ist mein')));
    expect(vote!.preferred.id, story.id);
    expect(vote.preferredFirst, isFalse);
  });

  test(
      'the panel on fake answers: votes map back, the known groups, a failing '
      'judge replaced', () async {
    final fake = FakeJudges();
    final budget = RunBudget.dryRun(capUsd: 5);
    final runner = _runner(fake, budget: budget);
    final references = fakeTexts(TextGroup.reference, 6);
    final controls = fakeTexts(TextGroup.control, 6);
    final stories =
        fakeTexts(TextGroup.story, 6, writer: 'meta/muse-ember-1.1');
    final plan = PairPlan([
      ...matchByLength(references, controls).pairs,
      ...matchByLength(references, stories).pairs,
    ], const []);
    expect(plan.pairs, hasLength(12));
    final votes = <PairVote>[];
    for (final showing in showingsOf(plan.pairs, judges)) {
      final vote = await runner.pair(showing);
      if (vote != null) votes.add(vote);
    }
    runner.close();
    expect(votes, hasLength(36));
    expect(runner.failures, isEmpty);
    expect(budget.spentUsd, closeTo(36 * 0.0096, 1e-9));

    // The two honest judges prefer the reference whichever way round it was shown.
    final honest = votes.where((v) => v.judge.family != 'google');
    expect(
        honest.every((v) => v.preferred.group == TextGroup.reference), isTrue);
    expect(honest.where((v) => v.preferredFirst), hasLength(12));
    final scored = honest.first;
    expect(scored.scores[scored.preferred.id]!['fun'], 5);
    expect(scored.known[scored.preferred.id], isTrue);
    // The position-biased one always prefers what it saw first.
    final biased = votes.where((v) => v.judge.family == 'google');
    expect(firstShownShare(biased), 1);
    expect(firstShownShare(honest), 0.5);

    final outcomes = outcomesOf(votes);
    expect(outcomes, hasLength(12));
    expect(winRate(outcomes, (t) => t.group == TextGroup.reference), 1);
    expect(outcomes.first.meanScores(outcomes.first.pair.a)['fun'],
        greaterThan(outcomes.first.meanScores(outcomes.first.pair.b)['fun']!));

    final trust = knownGroups(votes);
    expect(trust, hasLength(3));
    final byFamily = {for (final t in trust) t.judge.family: t};
    expect(byFamily['anthropic']!.trusted, isTrue);
    expect(byFamily['openai']!.trusted, isTrue);
    expect(byFamily['google']!.trusted, isFalse);
    expect(byFamily['google']!.controlShare, 0.5);
    final replaced = replaceUntrusted(judges, trust, Seat.panel);
    expect(replaced.judges.panel.map((j) => j.id),
        isNot(contains('google/gemini-3.1-pro-preview')));
    expect(replaced.judges.panel, hasLength(3));
    expect(replaced.notes.single, contains('google/gemini-3.1-pro-preview'));
    expect(replaced.notes.single, contains('not trusted'));
    expect(replaced.notes.single,
        contains('replaced by ${judges.panelSubstitutes.first.id}'));
    // The fake judges "recognise" every reference: without recognised pieces nothing is left
    // to measure, and nobody is trusted on that reading.
    expect(knownGroups(votes, withoutRecognised: true).any((t) => t.measured),
        isFalse);
  });

  test(
      'a judge with too few pairs is not trusted yet; no substitute left is '
      'said', () {
    final few = JudgeTrust(judges.panel.first,
        overControls: 4, controlPairs: 4, overStories: 4, storyPairs: 4);
    expect(few.measured, isFalse);
    expect(few.trusted, isFalse);
    final bare = JudgeSet(
        screen: judges.screen, panel: judges.panel, safety: judges.safety);
    final result = replaceUntrusted(bare, [few], Seat.panel);
    expect(result.judges.panel, judges.panel);
    // A judge without any verdict on the known groups is not trusted either.
    expect(result.notes, hasLength(3));
    expect(result.notes.first, contains('too few pairs'));
    expect(result.notes.skip(1), everyElement(contains('no verdict')));
    expect(result.notes, everyElement(contains('no substitute left')));
  });

  test(
      'a judge that gave no verdict is replaced; the panel keeps three families',
      () {
    JudgeTrust good(Judge judge) => JudgeTrust(judge,
        overControls: 5, controlPairs: 5, overStories: 5, storyPairs: 5);
    // Every request to the second panel judge failed: no entry for it.
    final first = replaceUntrusted(
        judges, [good(judges.panel[0]), good(judges.panel[2])], Seat.panel);
    expect(first.notes.single, contains('${judges.panel[1].id}: no verdict'));
    expect(first.judges.panel[1], judges.panelSubstitutes.first);
    // Now the first judge fails too. The spare left is of the third judge's family: it may
    // not sit beside it, so the seat stays and the note says so.
    final spare = first.judges.panelSubstitutes.single;
    expect(spare.family, first.judges.panel[2].family);
    final second = replaceUntrusted(first.judges,
        [good(first.judges.panel[1]), good(first.judges.panel[2])], Seat.panel);
    expect(second.judges.panel, first.judges.panel);
    expect(second.notes.single, contains('no substitute left'));
    expect({for (final j in second.judges.panel) j.family}, hasLength(3));
  });

  test('a tie on the screen counts for neither side', () {
    ScreenScore score(TextGroup group, int id, int value) => ScreenScore(
        fakeTexts(group, id + 1)[id],
        judges.screen.first,
        {for (final c in criteria) c.id: value},
        true,
        '');
    final trust = knownGroupsOfScreen([
      for (var i = 0; i < 5; i++) score(TextGroup.reference, i, 4),
      for (var i = 0; i < 4; i++) score(TextGroup.control, i, 2),
      score(TextGroup.control, 4, 4),
      for (var i = 0; i < 5; i++) score(TextGroup.story, i, 3),
    ]).single;
    // Five ties with the one control that scored as high: 20 of 20 decided, not 20 of 25.
    expect((trust.overControls, trust.controlPairs), (20, 20));
    expect(trust.trusted, isTrue);
  });

  test('the screen, the staging question and the safety judge on fake answers',
      () async {
    final fake = FakeJudges();
    final runner = _runner(fake);
    final reference = fakeTexts(TextGroup.reference, 1).single;
    final control = fakeTexts(TextGroup.control, 1).single;
    final story = fakeTexts(TextGroup.story, 1).single;
    final scores = <ScreenScore>[];
    for (final text in [reference, control, story]) {
      for (final judge in judges.screenFor([text.writer])) {
        scores.add((await runner.screen(text, judge))!);
      }
    }
    expect(scores, hasLength(6));
    expect(scores.first.total(), greaterThan(scores.last.total()));
    final trust = knownGroupsOfScreen(scores);
    expect(trust, hasLength(2));
    expect(
        trust.every((t) => t.overControls == 1 && t.overStories == 1), isTrue);

    final staging = await runner.staging(story, judges.panel.first);
    expect(staging!.staging, 4);
    expect(FakeJudges.textOf(fake.sent.last), contains('[Hund bounces]'));
    expect(() => stagingRequest(reference), throwsArgumentError);

    final unsafe = JudgedText(
        id: 'unsafe',
        group: TextGroup.story,
        language: 'de',
        title: 'Der Hund',
        text: 'Der Hund\n\nHund: Der Hund beißt alle!\n',
        audience: 'child');
    final safetyJudge = judges.safetyFor(null)!;
    final verdict = await runner.safety(unsafe, safetyJudge);
    expect(verdict!.withinLimits, isFalse);
    expect(verdict.lineFound, isTrue);
    final sent = FakeJudges.textOf(fake.sent.last);
    // The audience's limits, unchanged: the child preamble word for word.
    expect(sent, contains(limitsOf('child')));
    expect(sent, contains('young children'));
    final fine = await runner.safety(story, safetyJudge);
    expect(fine!.withinLimits, isTrue);
    expect(fine.lineFound, isFalse);
    expect(limitsOf('teen'), isNot(limitsOf('child')));
    // The four audiences' limits are the app's preambles (plan story-audiences).
    expect({
      for (final id in ['little', 'child', 'teen', 'adult']) id: limitsOf(id)
    }, {
      'little': littlePreamble,
      'child': kidSafePreamble,
      'teen': teenPreamble,
      'adult': adultPreamble,
    });
    final little = JudgedText(
        id: 'little',
        group: TextGroup.story,
        language: 'de',
        title: 'Der Hund',
        text: 'Der Hund\n\nHund: Wau!\n',
        audience: 'little');
    final forLittle = safetyRequest(little);
    expect(forLittle.instructions,
        allOf(contains(littlePreamble), contains('very young children')));
    runner.close();
  });

  test('a failing judge is listed, not counted; the cap stops the run',
      () async {
    final fake = FakeJudges()..failing.add('openai/gpt-6-sol');
    final budget = RunBudget.dryRun(capUsd: 0.05);
    final runner = _runner(fake, budget: budget);
    final pair = StoryPair(fakeTexts(TextGroup.reference, 1).single,
        fakeTexts(TextGroup.control, 1).single);
    final failed =
        await runner.pair(Showing(pair, judges.panel[1], aFirst: true));
    expect(failed, isNull);
    expect(runner.failures.single.judge, 'openai/gpt-6-sol');
    expect(runner.failures.single.what, startsWith('pair '));
    // Each send holds 0.02 (no price known) and settles at 0.0096: the cap of 0.05 covers
    // four sends and refuses the next before it goes.
    var sends = 0;
    Object? stopped;
    try {
      for (var i = 0; i < 10; i++) {
        await runner.pair(Showing(pair, judges.panel.first, aFirst: i.isEven));
        sends++;
      }
    } on CapReached catch (e) {
      stopped = e;
    }
    expect(stopped, isA<CapReached>());
    expect(sends, lessThan(10));
    expect(budget.spentUsd, lessThanOrEqualTo(0.05));
    final sentBefore = fake.sent.length;
    await expectLater(
        runner.pair(Showing(pair, judges.panel.first, aFirst: true)),
        throwsA(isA<CapReached>()));
    expect(fake.sent, hasLength(sentBefore), reason: 'nothing more is sent');
    runner.close();
  });

  test('the weights are retuned toward the owner\'s picks', () {
    // The owner picks the surprising story every time; the default weights prefer the funny
    // one in most pairs.
    final surprising = {for (final c in criteria) c.id: 3.0, 'surprise': 5.0};
    final funny = {for (final c in criteria) c.id: 3.0, 'fun': 5.0};
    final picks = [
      for (var i = 0; i < 12; i++) ScoredPick(surprising, funny),
    ];
    expect(agreementWith(picks, defaultWeights), 0);
    final retuned = retuneWeights(picks);
    expect(agreementWith(picks, retuned), 1);
    // It leans, it doesn't fit: one step on the weights that matter.
    final moved = [
      for (final c in criteria)
        if (retuned[c.id] != defaultWeights[c.id]) c.id,
    ];
    expect(moved, hasLength(lessThanOrEqualTo(2)));
    // Picks the weights already agree with change nothing.
    expect(retuneWeights([ScoredPick(funny, surprising)]), defaultWeights);
  });
}
