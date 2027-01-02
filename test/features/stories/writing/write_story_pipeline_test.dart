// SPDX-License-Identifier: AGPL-3.0-or-later

// The writer as a pipeline (ADR-0038; plan writer-pipeline, T4 and T5): WriteStory runs deal →
// plan → play → (edit) → stage on fakes and reports each step, sums the estimate and what was
// paid, stops between two steps when the caller stopped waiting, says in which step it failed,
// keeps the single call behind the switch, and runs the change round's two paths. Synthetic
// figures only.

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show SentTextKind;
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_analysis.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart'
    show StageSetLibrary;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/story_material.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../playwright/craft_deck_fixture.dart';
import '../playwright/fake_playwright.dart';
import 'fake_script_author.dart';
import 'look_vocabulary_fixture.dart';
import 'writing_fixtures.dart';

final class _Catalog implements FigureCatalog {
  @override
  Future<Figure?> figure(FigureId id) async => switch (id.value) {
        'plate-meadow' || 'tree' || 'rabbit' => Figure(
            id: id,
            drawing: const DrawingId('meadow'),
            defaultRole: DefaultRole.fixed,
            name: id.value == 'rabbit' ? 'Hoppel' : null,
            box: PixelBox(x: 0, y: 0, width: 10, height: 10),
            createdAt: created,
            plate:
                id.value == 'plate-meadow' ? const AllCutOutsRemoved() : null,
          ),
        _ => null,
      };

  @override
  Future<List<FigureEntry>> figureEntries() async => const [];

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async => null;

  @override
  Future<DrawingMetadata?> drawingMetadata(DrawingId id) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Sets implements StageSetLibrary {
  @override
  Future<StageSet?> stageSet(StageSetId id) async =>
      id.value == 'set1' ? meadowSet() : null;

  @override
  Future<List<StageSet>> stageSets() async => [meadowSet()];

  @override
  Future<StoredStageSetDescription?> description(StageSetId id) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late DriftStoryLibrary stories;
  late FakeScriptAuthor author;
  late FakePlaywright playwright;
  var ids = 0;

  setUp(() {
    stories = DriftStoryLibrary(StoriesDatabase(NativeDatabase.memory()));
    author = FakeScriptAuthor();
    playwright = FakePlaywright();
    ids = 0;
  });
  tearDown(() => stories.close());

  WriteStory writer(
          {WriterSteps steps = WriterSteps.pipeline,
          String audience = 'child',
          FactDeck? facts}) =>
      WriteStory(
        material: StoryMaterial(_Catalog(), _Sets(),
            looks: shippedVocabulary,
            deck: shippedDeck,
            facts: facts == null ? null : () async => facts,
            factSeed: () => 4),
        author: author,
        playwright: playwright,
        steps: steps,
        audience: () async => audience,
        library: stories,
        clock: () => DateTime.utc(2026, 12, 28),
        newId: () => 'story-${ids++}',
      );

  StoryToWrite onMeadow({String ownLines = '', PlayLength? length}) {
    final inputs = MakerInputs(
      stageSets: const [StageSetId('set1')],
      prompt: ownLines.isEmpty ? 'Hoppel sucht seinen Ball.' : '',
      ownLines: parseOwnLines(ownLines),
      ownLinesMode: ownLines.isNotEmpty,
      language: 'de',
      tone: shippedCraftDeck.tones.first.id,
    );
    return StoryToWrite(
        brief: briefOf(inputs),
        language: 'de',
        making: inputs.making,
        length: length);
  }

  test(
      '"Everyone plays": the play\'s commission marks who must play, and a '
      'miss is only restaged', () async {
    author
      ..castNobody = true
      ..repairBrings = 1;
    final inputs = MakerInputs(
      stageSets: const [StageSetId('set1')],
      prompt: 'Hoppel sucht seinen Ball.',
      language: 'de',
      everyonePlays: true,
    );
    final end = await writer().write(StoryToWrite(
        brief: briefOf(inputs),
        language: 'de',
        making: inputs.making)) as Written;
    expect(
        playwright.commissions.last.figures
            .where((f) => f.mustPlay)
            .map((f) => f.name),
        ['Hoppel']);
    expect(author.restaged, hasLength(1),
        reason: 'the repair restages the play: no spoken word changes');
    final script = (end.story.content as ScriptedStory).script;
    expect(script.cast.map((m) => m.figure), [const FigureRef('rabbit')]);
    final spoken = [
      for (final scene in script.scenes)
        for (final step in scene.timeline)
          if (step is SayStep) step.text,
    ];
    expect(spoken, [
      for (final scene in author.staged.single.scenes)
        for (final line in scene.whereType<PlayLine>()) line.text,
    ]);
  });

  List<String> names(List<WriteProgress> progress) => [
        for (final p in progress)
          switch (p) {
            ProgressDealt(:final cards) => 'dealt ${cards.tone?.id}',
            ProgressPlanned(:final title) => 'planned $title',
            ProgressPlayed(:final firstLine) => 'played $firstLine',
            ProgressEdited() => 'edited',
            ProgressStaged() => 'staged',
          },
      ];

  test(
      'deal, plan and play in one answer, then the stage: each step reported, '
      'the story stored with what all steps were paid', () async {
    final progress = <WriteProgress>[];
    final end =
        await writer().write(onMeadow(), progress: progress.add) as Written;

    expect(playwright.calls, ['planAndWrite']);
    expect(author.staged.single.lines.first.text, 'Once upon a time.');
    expect(names(progress), [
      'dealt ${shippedCraftDeck.tones.first.id}',
      'planned The lost ball',
      'played Once upon a time.',
      'staged',
    ]);
    expect(end.saved, isTrue);
    expect(end.story.title, 'The lost ball');
    expect(end.authored.sends, 2);
    expect(end.authored.costUsd, closeTo(0.003, 1e-9));
    expect((await stories.stories()).single.marks, contains(SystemMark.draft));
    // The single call was not asked.
    expect(author.requests, hasLength(1));
    expect(author.changes, isEmpty);
  });

  test(
      'the commission: the figures by name, the place in words, the wish, the '
      'cards, the audience and the length; no id or position', () async {
    await writer(audience: 'teen').write(onMeadow());
    final commission = playwright.commissions.single;
    expect(commission.audience, 'teen');
    expect(commission.language, 'de');
    expect(commission.askedLength, PlayLength.short);
    expect(commission.wish, 'Hoppel sucht seinen Ball.');
    // The tone as the story's audience reads it (plan new-cards).
    expect(commission.cards.tone!.id, shippedCraftDeck.tones.first.id);
    expect(
        commission.cards.tone!.text,
        shippedCraftDeck.textFor(
            shippedCraftDeck.tones.first, commission.audience));
    expect(commission.figures.map((f) => f.name), contains('Hoppel'));
    expect(commission.places.single, contains('Die Wiese'));
    expect(commission.places.single, contains('eine Wiese im Sommer'));
    expect(commission.ownLines, isEmpty);
    expect(commission.onePlaceNoWish, isFalse);
    // The texts of the family's go to the word check with their places.
    expect(commission.texts.map((t) => t.kind), contains(SentTextKind.prompt));

    await writer().write(onMeadow(ownLines: 'Hoppel: Wo ist mein Ball?'));
    final own = playwright.commissions.last;
    expect(own.wish, isNull);
    expect(own.ownLines.single.saidBy('Narrator'), 'Hoppel');
    expect(own.ownLines.single.text, 'Wo ist mein Ball?');
    expect(own.texts.map((t) => t.kind), contains(SentTextKind.ownLine));
    final words = [
      ...commission.places,
      for (final f in commission.figures) '${f.name} ${f.kind} ${f.summary}',
    ].join(' ');
    expect(words, isNot(contains('p1')));
    expect(words, isNot(contains('plate-')));
    printOnFailure(words);
    expect(RegExp(r'\bf\d\b').hasMatch(words), isFalse);
  });

  test('the little ones get their length; a full play is asked when chosen',
      () async {
    await writer(audience: 'little').write(onMeadow(length: PlayLength.full));
    expect(playwright.commissions.last.askedLength, PlayLength.little);
    await writer().write(onMeadow(length: PlayLength.full));
    expect(playwright.commissions.last.askedLength, PlayLength.full);
  });

  test(
      'no room for a full play beside the material: a short one, counted; no '
      'room for any: too much, nothing sent', () async {
    author.fits = (length) => length != PlayLength.full;
    final end =
        await writer().write(onMeadow(length: PlayLength.full)) as Written;
    expect(playwright.commissions.single.askedLength, PlayLength.short);
    expect(
        end.authored.needs, contains('a short play (no room for a full one)'));

    author.fits = (_) => false;
    final none = await writer().write(onMeadow()) as WriteFailed;
    expect(none.failure, WriteFailure.tooMuch);
    expect(playwright.calls, hasLength(1));
  });

  test('plan, play and edit as their own steps', () async {
    final progress = <WriteProgress>[];
    final end = await writer(steps: WriterSteps.planPlayEdit)
        .write(onMeadow(), progress: progress.add) as Written;
    expect(playwright.calls, ['plan', 'write', 'edit']);
    expect(names(progress).sublist(1), [
      'planned The lost ball',
      'played Once upon a time.',
      'edited',
      'staged'
    ]);
    expect(author.staged.single.lines.first.text, 'One day.');
    expect(end.authored.sends, 4);
  });

  test('the developer switch: the single call writes, no playwright', () async {
    final progress = <WriteProgress>[];
    final end = await writer(steps: WriterSteps.singleCall)
        .write(onMeadow(), progress: progress.add) as Written;
    expect(playwright.calls, isEmpty);
    expect(author.staged, isEmpty);
    expect(author.requests, hasLength(1));
    expect(progress, isEmpty);
    expect(end.authored.sends, 1);
  });

  test('a failure in the play step: the writer\'s problem with its sends',
      () async {
    playwright.failNext = const PlaywrightAiFailed(PlaywrightAiProblem.offline,
        receipt: StepReceipt(costUsd: 0.001));
    final end = await writer().write(onMeadow()) as WriteFailed;
    expect(end.failure, WriteFailure.author);
    expect((end.problem! as AuthorAiFailed).problem, AuthorAiProblem.offline);
    expect(end.sends, 1);
    expect(end.costUsd, 0.001);
    expect(author.staged, isEmpty);
    expect(await stories.stories(), isEmpty);
  });

  test('the play step\'s other problems are the author\'s, one to one',
      () async {
    playwright.failNext = PlaywrightInvalid(const ['no play']);
    var end = await writer().write(onMeadow()) as WriteFailed;
    expect((end.problem! as AuthorInvalid).problems, ['no play']);

    playwright.failNext = PlaywrightUnsuitableRequest(const [
      (kind: SentTextKind.prompt, ref: null, words: ['zonk']),
    ], audience: 'child');
    end = await writer().write(onMeadow()) as WriteFailed;
    final request = end.problem! as AuthorUnsuitableRequest;
    expect(request.findings.single.kind, SentTextKind.prompt);
    expect(end.sends, 0);

    playwright.failNext = PlaywrightUnsuitableAnswer(const ['zonk'],
        audience: 'child', receipt: const StepReceipt(sends: 2));
    end = await writer().write(onMeadow()) as WriteFailed;
    final answer = end.problem! as AuthorUnsuitableAnswer;
    expect(answer.words, ['zonk']);
    // A play is not a story: nothing to show anyway.
    expect(answer.story, isNull);
    expect(end.sends, 2);
  });

  test('a failure in the stage step: the play\'s sends count too', () async {
    author.failNext =
        AuthorInvalid(const [], const ['x'], costUsd: 0.004, sends: 2);
    final end = await writer().write(onMeadow()) as WriteFailed;
    expect(end.problem, isA<AuthorInvalid>());
    expect(end.sends, 3);
    expect(end.costUsd, closeTo(0.005, 1e-9));
  });

  test(
      'stopped waiting between two steps: no further send, nothing stored, '
      'what was paid is reported', () async {
    final end =
        await writer().write(onMeadow(), waiting: () => false) as WrittenLate;
    expect(end.stored, isFalse);
    expect(end.sends, 1);
    expect(end.costUsd, 0.001);
    expect(playwright.calls, ['planAndWrite']);
    expect(author.staged, isEmpty);
    expect(await stories.stories(), isEmpty);

    // With the plan as its own step: stopped after the plan.
    playwright.calls.clear();
    final early = await writer(steps: WriterSteps.planPlayEdit)
        .write(onMeadow(), waiting: () => false) as WrittenLate;
    expect(playwright.calls, ['plan']);
    expect(early.sends, 1);
  });

  test('stopped waiting inside the stage step: the story is stored quietly',
      () async {
    author.hold();
    var waiting = true;
    final writing = writer().write(onMeadow(), waiting: () => waiting);
    await pumpEventQueue();
    expect(author.staged, hasLength(1));
    waiting = false;
    author.release();
    final end = await writing as WrittenLate;
    expect(end.stored, isTrue);
    expect((await stories.stories()).single.marks, contains(SystemMark.draft));
  });

  test('an own line the play lost: the problem carries the staged story',
      () async {
    playwright.loseOwnLines = true;
    final end = await writer()
        .write(onMeadow(ownLines: 'Hoppel: Wo ist mein Ball?')) as WriteFailed;
    final lost = end.problem! as AuthorOwnLinesLost;
    expect(lost.lost.single.text, 'Wo ist mein Ball?');
    expect(lost.story!.sends, 2);
    expect(await stories.stories(), isEmpty);
    // With the lines in the play, the story is written.
    playwright.loseOwnLines = false;
    expect(
        await writer().write(onMeadow(ownLines: 'Hoppel: Wo ist mein Ball?')),
        isA<Written>());
  });

  test(
      'an own line the staged story gives to somebody else: the problem '
      'carries the story (ADR-0044)', () async {
    // The play says it by Hoppel; the stager gives every line to the narrator.
    author.everyLineByNarrator = true;
    final end = await writer().write(onMeadow(ownLines: 'Hoppel: Juhu!'))
        as WriteFailed;
    final problem = end.problem! as AuthorOwnLinesLost;
    expect(problem.lost, isEmpty);
    expect(problem.misgiven.single.text, 'Juhu!');
    expect(problem.story, isNotNull);
    expect(await stories.stories(), isEmpty);
    // Said by Hoppel's role, the story is written.
    author.everyLineByNarrator = false;
    final written =
        await writer().write(onMeadow(ownLines: 'Hoppel: Juhu!')) as Written;
    final script = written.authored.script;
    final rabbit =
        script.cast.singleWhere((c) => c.figure == const FigureRef('rabbit'));
    final said = script.scenes
        .expand((s) => s.timeline)
        .whereType<SayStep>()
        .singleWhere((s) => s.text == 'Juhu!');
    expect((said.speaker as RoleSpeaker).role, rabbit.id);
  });

  test(
      'a flagged story a parent may still see says which own lines somebody '
      'else says', () async {
    author.everyLineByNarrator = true;
    final w = writer();
    final lost =
        (await w.write(onMeadow(ownLines: 'Hoppel: Juhu!')) as WriteFailed)
            .problem! as AuthorOwnLinesLost;
    author.failNext = AuthorUnsuitableAnswer(const ['zonk'],
        audience: 'child', story: lost.story, sends: 2);
    final end =
        await w.write(onMeadow(ownLines: 'Hoppel: Juhu!')) as WriteFailed;
    final flagged = end.problem! as AuthorUnsuitableAnswer;
    expect(flagged.words, ['zonk']);
    expect(flagged.story, same(lost.story));
    expect(flagged.misgiven.single.text, 'Juhu!');
    expect(end.sends, 3);
  });

  test(
      'a speaker the family accepted is no mistake in a later change round; '
      'a new one is told', () async {
    author.everyLineByNarrator = true;
    final w = writer();
    final asked = onMeadow(ownLines: 'Hoppel: Juhu!');
    final lost =
        (await w.write(asked) as WriteFailed).problem! as AuthorOwnLinesLost;
    final kept = (await w.keep(lost.story!, asked, null) as Written).story;
    Future<StoryRequestBuild> request(Story story) => w.request(story.brief!,
        language: story.language,
        script: (story.content as ScriptedStory).script);
    // "Keep it as it is": the narrator's line from now on.
    for (final change in const ['Mach es lustiger', 'Es soll Nacht sein.']) {
      expect(
          await w.change(kept, [ChangeRequest(null, change)],
              request: request(kept)),
          isA<Changed>(),
          reason: change);
    }
    expect(playwright.commissions.last.ownLines.single.narrator, isTrue);
    // The family's own wish stays as it was picked.
    expect(kept.brief!.ownLines.single.speaker.kind, 'figure');

    // A story that says it by Hoppel, changed so that the narrator does: told, and kept.
    author.everyLineByNarrator = false;
    final right = (await w.write(asked) as Written).story;
    author.everyLineByNarrator = true;
    final end = await w.change(
        right, const [ChangeRequest(null, 'Mach es lustiger')],
        request: request(right)) as ChangeFailed;
    final problem = end.problem! as AuthorOwnLinesLost;
    expect(problem.misgiven.single.text, 'Juhu!');
    expect(problem.story, isNotNull);
  });

  test('a problem left in the play is counted in the story\'s needs', () async {
    playwright.problems = const ['too long'];
    final end = await writer().write(onMeadow()) as Written;
    expect(end.authored.needs['a problem left in the play'], 1);
  });

  test(
      'the story is dealt its facts: those its figures match, for its '
      'audience; a change round is asked without them; no deck, no fact',
      () async {
    final w = writer(facts: shippedFactDeck);
    final end = await w.write(onMeadow()) as Written;
    final dealt = playwright.commissions.single.facts;
    // The meadow's figures are in the list, in German.
    expect(dealt.length, inInclusiveRange(1, 2));
    for (final fact in dealt) {
      expect(fact.suits('child'), isTrue, reason: fact.id);
      expect(
          fact.subjects.toSet().intersection({'rabbit', 'tree', 'owl', 'ball'}),
          isNotEmpty,
          reason: fact.id);
    }
    expect(playwright.commissions.single.cards.facts, dealt);
    // A story change's play is written: no fact comes late.
    await w.change(
        end.story, const [ChangeRequest('s2', 'Die Eule findet den Ball.')],
        request: w.request(end.story.brief!,
            language: end.story.language,
            script: (end.story.content as ScriptedStory).script));
    expect(playwright.calls.last, 'revise');
    expect(playwright.commissions.last.facts, isEmpty);

    playwright.commissions.clear();
    await writer().write(onMeadow());
    expect(playwright.commissions.single.facts, isEmpty);
  });

  test('the estimate sums the steps; the single call\'s is the author\'s',
      () async {
    final w = writer();
    final build = await w.request(onMeadow().brief, language: 'de');
    final request = (build as StoryRequestReady).request;
    expect(await w.estimateUsd(request), closeTo(0.007, 1e-9));
    expect(await w.maxCostUsd('de'), closeTo(0.010, 1e-9));
    author.stageEstimate = null;
    expect(await w.estimateUsd(request), isNull);
    expect(await w.maxCostUsd('de'), isNull);

    final single = writer(steps: WriterSteps.singleCall);
    expect(await single.estimateUsd(request), 0.004);
    expect(await single.maxCostUsd('de'), 0.012);
  });

  group('the change round', () {
    Future<(WriteStory, Story)> written() async {
      final w = writer();
      final end = await w.write(onMeadow()) as Written;
      playwright.calls.clear();
      return (w, end.story);
    }

    Future<StoryRequestBuild> requestOf(WriteStory w, Story story) =>
        w.request(story.brief!,
            language: story.language,
            script: (story.content as ScriptedStory).script);

    List<String> said(Story story) => [
          for (final scene in (story.content as ScriptedStory).script.scenes)
            for (final step in saidIn(scene)) step.text,
        ];

    test('a staging change reruns the stage step: every line stays', () async {
      final (w, story) = await written();
      final end = await w.change(
          story, const [ChangeRequest('s2', 'Es soll Nacht sein.')],
          request: requestOf(w, story)) as Changed;
      expect(playwright.calls, isEmpty);
      expect(author.restaged.single.lines.map((l) => l.text), said(story));
      expect(said(end.story), said(story));
      expect(end.story.title, story.title);
      final script = (end.story.content as ScriptedStory).script;
      expect(script.scenes[1].stageWish, 'Restaged: Es soll Nacht sein.');
      // Its estimate is the stage step's alone, asked for the restaging's own request.
      final request = (await requestOf(w, story) as StoryRequestReady).request;
      expect(
          await w.estimateUsd(request,
              changing: script,
              changes: const [ChangeRequest(null, 'Es soll regnen')]),
          0.004);
      expect(author.restagingEstimates, 1);
    });

    test('a story change reruns from the play: revised, then staged afresh',
        () async {
      final (w, story) = await written();
      final end = await w.change(
          story, const [ChangeRequest('s2', 'Die Eule findet den Ball.')],
          request: requestOf(w, story)) as Changed;
      expect(playwright.calls, ['revise']);
      final revision = playwright.revisions.single;
      expect(revision.play.lines.map((l) => l.text), said(story));
      expect(revision.requests, ['Scene 2: Die Eule findet den Ball.']);
      expect(author.restaged, isEmpty);
      expect(author.staged, hasLength(2));
      expect(
          said(end.story).last, 'Changed: Scene 2: Die Eule findet den Ball.');
      expect(end.authored.sends, 2);
      // The story's lines and the change go to the word check with their places.
      expect(playwright.commissions.last.texts.map((t) => t.kind),
          containsAll([SentTextKind.changeRequest, SentTextKind.storyLine]));
      // Its estimate is the revision's and the stage step's.
      final request = (await requestOf(w, story) as StoryRequestReady).request;
      expect(
          await w.estimateUsd(request,
              changing: (story.content as ScriptedStory).script,
              changes: const [ChangeRequest(null, 'Mach es lustiger')]),
          closeTo(0.007, 1e-9));
    });

    test('a failed revision is the writer\'s problem', () async {
      final (w, story) = await written();
      playwright.failNext =
          const PlaywrightAiFailed(PlaywrightAiProblem.noCredit);
      final end = await w.change(
          story, const [ChangeRequest(null, 'Mach es lustiger')],
          request: requestOf(w, story)) as ChangeFailed;
      expect(
          (end.problem! as AuthorAiFailed).problem, AuthorAiProblem.noCredit);
    });

    test('with the single call the change round is the author\'s', () async {
      final (_, story) = await written();
      final single = writer(steps: WriterSteps.singleCall);
      await single.change(
          story, const [ChangeRequest('s2', 'Es soll Nacht sein.')],
          request: requestOf(single, story));
      expect(author.changes, hasLength(1));
      expect(author.restaged, isEmpty);
      expect(playwright.calls, isEmpty);
    });
  });
}
