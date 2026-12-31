// SPDX-License-Identifier: AGPL-3.0-or-later

// The maker's session (plan prompt-screen, T1): writing stores a draft at once, busy and
// cancel (a story that still arrives is kept), problems, the change round touches only the
// scenes asked for, the answers for painted figures, rename, done, throw away, a new version,
// and the session's pure rules. Synthetic figures only.

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show AiProblem;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/domain/story.dart'
    show newStoryId;
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_analysis.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart'
    show StageSetLibrary;
import 'package:kritzel_theater/features/stories/writing/data/story_material.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/story_maker_controller.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../writing/fake_script_author.dart';
import '../writing/writing_fixtures.dart';
import '../writing/look_vocabulary_fixture.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';
import '../playwright/craft_deck_fixture.dart';
import '../playwright/fake_playwright.dart';

final class _Catalog implements FigureCatalog {
  @override
  Future<Figure?> figure(FigureId id) async => switch (id.value) {
        'plate-meadow' || 'rabbit' || 'tree' => Figure(
            id: id,
            drawing: const DrawingId('meadow'),
            defaultRole: DefaultRole.fixed,
            name: id.value == 'rabbit' ? 'Hoppel' : null,
            box: PixelBox(x: 0, y: 0, width: 10, height: 10),
            createdAt: created,
            plate:
                id.value == 'plate-meadow' ? const AllCutOutsRemoved() : null,
          ),
        'fox' => Figure(
            id: id,
            drawing: const DrawingId('forest'),
            defaultRole: DefaultRole.actor,
            name: 'Fuchs',
            box: PixelBox(x: 0, y: 0, width: 10, height: 10),
            createdAt: created,
          ),
        _ => null,
      };

  /// The library: the fox from another drawing, a candidate when the switch is on.
  @override
  Future<List<FigureEntry>> figureEntries() async =>
      [FigureEntry((await figure(const FigureId('fox')))!)];

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async => null;

  @override
  Future<DrawingMetadata?> drawingMetadata(DrawingId id) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Sets implements StageSetLibrary {
  final sets = {'set1': meadowSet()};

  @override
  Future<StageSet?> stageSet(StageSetId id) async => sets[id.value];

  @override
  Future<StageSet> save(StageSet set) async => sets[set.id.value] = set;

  @override
  Future<List<StageSet>> stageSets() async => [...sets.values];

  @override
  Future<StoredStageSetDescription?> description(StageSetId id) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late DriftStoryLibrary library;
  late FakeScriptAuthor author;
  late _Sets sets;
  var ids = 0;

  setUp(() {
    library = DriftStoryLibrary(StoriesDatabase(NativeDatabase.memory()));
    author = FakeScriptAuthor();
    sets = _Sets();
    ids = 0;
  });
  tearDown(() => library.close());

  StoryMakerController controller(
          {List<StageSetId> stageSets = const [StageSetId('set1')],
          String prompt = 'Hoppel sucht seinen Ball.',
          bool withLibrary = false,
          Playwright? playwright}) =>
      StoryMakerController(
        writer: WriteStory(
          playwright: playwright,
          material: StoryMaterial(_Catalog(), sets,
              looks: shippedVocabulary, deck: shippedDeck),
          author: author,
          library: library,
          clock: () => DateTime.utc(2026, 12, 20),
          newId: () => 'story-${ids++}',
        ),
        library: library,
        stageSets: sets,
        inputs: MakerInputs(
            stageSets: stageSets,
            pictures: const [DrawingRef('picked')],
            prompt: prompt,
            tone: 'funny',
            language: 'de',
            withLibrary: withLibrary),
      );

  test(
      'with the pipeline, the writer\'s steps are kept in order while it writes',
      () async {
    final c = controller(playwright: FakePlaywright());
    final seen = <List<Type>>[];
    c.addListener(() {
      final steps = [for (final step in c.writeSteps) step.runtimeType];
      if (steps.isNotEmpty && seen.lastOrNull?.length != steps.length) {
        seen.add(steps);
      }
    });
    expect(c.writeSteps, isEmpty);
    expect(await c.write(), isTrue);
    expect(seen.last, [
      ProgressDealt,
      ProgressPlanned,
      ProgressPlayed,
      ProgressStaged,
    ]);
    // Every step was told as it came, none skipped.
    expect([for (final steps in seen) steps.length], [1, 2, 3, 4]);
    // Nothing is being written any more.
    expect(c.writeSteps, isEmpty);
    expect(c.story!.title, 'The lost ball');
  });

  test(
      'the playbill\'s own material: the family\'s figures by name, the tone, '
      'the wish; never the library\'s offers', () async {
    final c = controller(playwright: FakePlaywright(), withLibrary: true);
    author.hold();
    final writing = c.write();
    await pumpEventQueue();
    expect(c.busy, isTrue);
    final bill = c.playbill;
    // The rabbit stands on the family's stage set; the fox is only offered by the library.
    expect(bill.names, ['Hoppel']);
    expect(bill.tone?.id, 'funny');
    expect(bill.genre, isNull);
    expect(bill.wish, 'Hoppel sucht seinen Ball.');
    // The play is written, the stage is held: the title and the first line with its speaker.
    final played = c.writeSteps.whereType<ProgressPlayed>().single;
    expect((played.firstLine, played.speaker), ('Once upon a time.', null));
    expect(c.writeSteps.whereType<ProgressPlanned>().single.title,
        'The lost ball');
    author.release();
    expect(await writing, isTrue);
    expect(c.playbill.names, isEmpty, reason: 'nothing is being written');
  });

  test(
      'an answer the word check refuses shows no text of it: no title, no '
      'first line', () async {
    final playwright = FakePlaywright()
      ..failNext =
          PlaywrightUnsuitableAnswer(const ['badword'], audience: 'child');
    final c = controller(playwright: playwright);
    final seen = <WriteProgress>{};
    c.addListener(() => seen.addAll(c.writeSteps));
    expect(await c.write(), isFalse);
    expect(c.problem, isA<MakerUnsuitableAnswer>());
    expect(seen.map((step) => step.runtimeType), [ProgressDealt]);
  });

  test(
      'a change of the story shows its title while it is sent, a change of '
      'the staging does not', () async {
    final c = controller(playwright: FakePlaywright());
    await c.write();
    expect(c.changingStory, isFalse);
    c.setSceneChange('s2', 'The owl finds it.');
    author.hold();
    final playwright = c.sendChanges();
    await pumpEventQueue();
    expect(c.busy, isTrue);
    expect(c.changingStory, isTrue);
    expect(c.writeSteps, isEmpty);
    author.release();
    await playwright;
    expect(c.changingStory, isFalse);

    c.setSceneChange('s2', 'Make it night.');
    expect(
        isStagingChange(const [ChangeRequest('s2', 'Make it night.')]), isTrue);
    author.hold();
    final staging = c.sendChanges();
    await pumpEventQueue();
    expect(c.busy, isTrue);
    expect(c.changingStory, isFalse);
    author.release();
    await staging;
  });

  test('writing stores the story at once as a draft with its brief', () async {
    final c = controller();
    expect(await c.write(), isTrue);
    expect(c.busy, isFalse);
    expect(c.problem, isNull);
    final story = c.story!;
    expect(story.marks, [SystemMark.draft, StoryMarks.madeFromPicks]);
    expect(story.title, 'The lost ball');
    expect(story.language, 'de');
    expect(story.origin, ResourceOrigin.madeHere);
    // The picked picture, then the drawing behind the stage set's plate.
    expect(story.sources, const [DrawingRef('picked'), DrawingRef('meadow')]);
    expect(story.brief!.prompt, 'Hoppel sucht seinen Ball.');
    expect(story.brief!.tone, 'funny');
    expect(story.brief!.stageSets, const [StageSetId('set1')]);
    expect(c.outline.map((o) => o.scene), ['s1', 's2']);
    final stored = (await library.stories()).single;
    expect(stored.id, const StoryId('story-0'));
    expect(stored.isDraft, isTrue);
    expect(author.requests.single.language, 'de');
  });

  test('busy while writing; cancel goes back, and the late story is kept',
      () async {
    final c = controller();
    author.hold();
    final writing = c.write();
    await pumpEventQueue();
    expect(c.busy, isTrue);
    c.cancel();
    expect(c.busy, isFalse);
    expect(c.story, isNull);
    author.release();
    expect(await writing, isFalse);
    expect(c.story, isNull);
    // Paid for: kept quietly under "Drafts".
    final kept = (await library.stories()).single;
    expect(kept.isDraft, isTrue);
  });

  test('an AI failure is the problem; trying again writes', () async {
    final c = controller();
    author.failNext = const AuthorAiFailed(AuthorAiProblem.offline);
    expect(await c.write(), isFalse);
    expect((c.problem as MakerAiFailed).problem, AiProblem.offline);
    expect(await library.stories(), isEmpty);
    expect(await c.write(), isTrue);
    expect(c.problem, isNull);
  });

  test(
      'an invalid story and lost own lines are problems; the story without '
      'the lost line can be kept', () async {
    final c = controller();
    author.failNext = AuthorInvalid(const [], const ['unknown place']);
    await c.write();
    expect(c.problem, isA<MakerInvalid>());
    final written = await FakeScriptAuthor().write(meadowRequest());
    author.failNext = AuthorOwnLinesLost(
        const [OwnLine(FigureSpeaks('Hoppel'), 'Wo ist mein Ball?')],
        story: written);
    await c.write();
    final lost = c.problem as MakerOwnLinesLost;
    expect(lost.lost.single.text, 'Wo ist mein Ball?');
    expect(await c.keepWithoutLostLines(), isTrue);
    expect(c.story!.marks, [SystemMark.draft, StoryMarks.madeFromPicks]);
  });

  test('too much material is said before anything is sent', () async {
    final c = controller(prompt: 'x' * (maxStoryInputCharacters + 10));
    expect(await c.write(), isFalse);
    expect(c.problem, isA<MakerTooMuch>());
    expect(author.requests, isEmpty);
    expect(await c.estimateWrite(), isNull);
    expect(await c.fits(), isFalse);
  });

  test('the change round changes only the scene asked for and stores it',
      () async {
    final c = controller();
    await c.write();
    final before = switch (c.story!.content) {
      ScriptedStory(:final script) => script,
    };
    expect(c.hasChanges, isFalse);
    c.setSceneChange('s2', 'The owl finds it.');
    expect(c.hasChanges, isTrue);
    expect(await c.estimateChange(), 0.004);
    expect(await c.sendChanges(), isTrue);
    final after = switch (c.story!.content) {
      ScriptedStory(:final script) => script,
    };
    expect(identical(after.scenes[0], before.scenes[0]), isTrue);
    expect((after.scenes[1].timeline.single as SayStep).text,
        'Changed: The owl finds it.');
    expect(author.changes.single.single.scene, 's2');
    expect(c.sceneChange('s2'), isEmpty);
    expect(c.story!.marks, [SystemMark.draft, StoryMarks.madeFromPicks]);
    final stored = (await library.story(c.story!.id))!;
    expect(
        (switch (stored.content) {
          ScriptedStory(:final script) => script,
        })
            .scenes[1]
            .timeline
            .whereType<SayStep>()
            .single
            .text,
        'Changed: The owl finds it.');
  });

  test(
      'with the library switch: a change round that casts a candidate adds '
      'its drawing to the sources', () async {
    final c = controller(withLibrary: true);
    await c.write();
    expect(author.requests.single.figures.where((f) => f.optional), isNotEmpty);
    expect(c.story!.marks, contains(StoryMarks.withLibraryThings));
    expect(c.story!.sources, isNot(contains(const DrawingRef('forest'))));
    author.castOptionalInChange = true;
    c.setSceneChange('s2', 'Der Fuchs kommt dazu.');
    expect(await c.sendChanges(), isTrue);
    expect(c.story!.sources, contains(const DrawingRef('forest')));
    expect((await library.story(c.story!.id))!.sources,
        contains(const DrawingRef('forest')));
  });

  test(
      'a painted figure: yes takes it out of the background, no keeps it '
      'with the next change round', () async {
    final tree = BackgroundFigure(const StageSetId('set1'), const ScreenId('a'),
        const PlacedFigureId('pt'), const FigureRef('tree'));
    final owl = BackgroundFigure(const StageSetId('set1'), const ScreenId('b'),
        const PlacedFigureId('po'), const FigureRef('owl'));
    author.takeFromBackground = [tree, owl];
    final c = controller();
    await c.write();
    expect(c.toAsk, [tree, owl]);
    await c.answerBackground(tree, takeOut: true, name: 'Baum');
    final placed = sets.sets['set1']!.screens.first.figures
        .firstWhere((f) => f.id == const PlacedFigureId('pt'));
    expect((placed.role, placed.makesSounds), (StageRole.actor, true));
    await c.answerBackground(owl, takeOut: false, name: 'Eule');
    expect(c.toAsk, isEmpty);
    expect(c.keptInBackground, ['Eule']);
    expect(c.hasChanges, isTrue);
    author.takeFromBackground = const [];
    await c.sendChanges();
    expect(author.changes.single.single.scene, isNull);
    expect(author.changes.single.single.text, contains('"Eule"'));
    expect(c.keptInBackground, isEmpty);
  });

  test('rename, done and throw away', () async {
    final c = controller();
    await c.write();
    await c.rename('  Der Ball  ');
    expect((await library.story(c.story!.id))!.title, 'Der Ball');
    expect(await c.done(), isTrue);
    expect(c.story!.marks, [StoryMarks.madeFromPicks]);
    expect((await library.stories()).single.isDraft, isFalse);
    expect(await c.throwAway(), isTrue);
    expect(await library.stories(), isEmpty);
  });

  test('a new version is a draft based on the story; the original stays',
      () async {
    final c = controller();
    await c.write();
    await c.done();
    final copy = (await c.newVersion())!;
    expect(copy.id, isNot(c.story!.id));
    expect(copy.basedOn, c.story!.id);
    expect(copy.marks, [SystemMark.draft, StoryMarks.madeFromPicks]);
    expect(copy.brief!.prompt, c.story!.brief!.prompt);
    expect(
        (await library.story(c.story!.id))!.marks, [StoryMarks.madeFromPicks]);
    expect(await library.stories(), hasLength(2));
  });

  test('a reopened draft asks again for the painted figures it casts',
      () async {
    final c = controller();
    await c.write();
    final draft = c.story!;
    // The story casts the tree, painted into screen a.
    final script = switch (draft.content) {
      ScriptedStory(:final script) => script,
    };
    final withTree = storyWith(draft,
        script: StoryScript(
          cast: [
            CastMember(
                id: const RoleId('tree'),
                name: 'Baum',
                figure: const FigureRef('tree')),
          ],
          scenes: [
            Scene(
              id: 's1',
              backdrop: script.scenes.first.backdrop,
              onStage: const [
                Placement(role: RoleId('tree'), at: StagePoint(0.8, 0.9)),
              ],
              timeline: const [SayStep(RoleSpeaker(RoleId('tree')), 'Hallo.')],
            ),
          ],
        ));
    final reopened = controller();
    await reopened.open(withTree);
    expect(reopened.inputs.prompt, 'Hoppel sucht seinen Ball.');
    expect(reopened.inputs.language, 'de');
    expect(reopened.outline, isEmpty);
    expect(reopened.toAsk.single.placed, const PlacedFigureId('pt'));
  });

  group('rules', () {
    test(
        'the brief takes the prompt or the own lines, a seed only without a '
        'prompt', () {
      final idea = MakerInputs(
          prompt: '  Ein Ball.  ',
          seed: 'rescue',
          tone: 'calm',
          language: 'de');
      expect(briefOf(idea).prompt, 'Ein Ball.');
      expect(briefOf(idea).seed, isNull);
      expect(briefOf(idea.copyWith(prompt: '')).seed, 'rescue');
      // Rows (ADR-0043): each with its speaker; a row without words is not a line yet, and
      // the words are kept as typed (a name and a colon in them are words).
      const hoppel = FigureSpeaks('Hoppel', ref: FigureRef('rabbit'));
      final lines = idea.copyWith(ownLinesMode: true, ownLines: const [
        OwnLine(hoppel, '  Hallo!  '),
        OwnLine(AnyoneSpeaks(), '   '),
        OwnLine(NarratorSpeaks(), 'Mimi: Ende.'),
      ]);
      expect(briefOf(lines).prompt, isNull);
      expect(briefOf(lines).ownLines, const [
        OwnLine(hoppel, 'Hallo!'),
        OwnLine(NarratorSpeaks(), 'Mimi: Ende.'),
      ]);
      expect(briefOf(lines).seed, 'rescue');
      expect(canWrite(lines), isTrue);
      expect(
          canWrite(
              lines.copyWith(ownLines: const [OwnLine(AnyoneSpeaks(), ' ')])),
          isFalse);
      expect(canWrite(lines.copyWith(ownLines: const [])), isFalse);
      expect(canWrite(idea.copyWith(prompt: '')), isTrue);
    });

    test('inputs come back from a brief', () {
      final inputs = MakerInputs.ofBrief(
          StoryBrief(
              ownLines: const [OwnLine(FigureSpeaks('A'), 'b')],
              genre: 'ballad',
              stageSets: const [StageSetId('set1')]),
          language: 'en',
          sources: const [DrawingRef('d')]);
      expect(inputs.ownLinesMode, isTrue);
      expect(inputs.ownLines, const [OwnLine(FigureSpeaks('A'), 'b')]);
      expect(inputs.genre, 'ballad');
      expect(inputs.pictures, const [DrawingRef('d')]);
    });

    test('change requests per scene in order, the whole story last', () {
      final requests = changeRequestsOf(
          {'s2': ' Mehr Regen ', 's1': '', 'gone': 'x'},
          'Kürzer',
          ['s1', 's2']);
      expect([for (final r in requests) (r.scene, r.text)],
          [('s2', 'Mehr Regen'), (null, 'Kürzer')]);
    });

    test('surprise picks another seed', () {
      expect(surpriseIdea(shippedCraftDeck, 'lostAndFound', (_) => 0),
          isNot('lostAndFound'));
      expect(shippedCraftDeck.ideas.map((s) => s.id),
          contains(surpriseIdea(shippedCraftDeck, null, (n) => n - 1)));
    });

    test('a new story id is 32 hex digits', () {
      expect(newStoryId(), matches(RegExp(r'^[0-9a-f]{32}$')));
    });
  });

  // Code review of plan prompt-screen: paid answers are never dropped, and nothing is saved
  // twice or over a newer version.
  test(
      'a change round the family stopped waiting for still replaces the '
      'reviewed story', () async {
    final c = controller();
    await c.write();
    c.setSceneChange('s2', 'pond');
    author.hold();
    final sending = c.sendChanges();
    await pumpEventQueue();
    c.cancel();
    expect(c.busy, isFalse);
    author.release();
    expect(await sending, isTrue);
    final script = (c.story!.content as ScriptedStory).script;
    expect(linesOf(script.scenes[1]).single.text, 'Changed: pond');
    expect(c.hasChanges, isFalse);
    await c.done();
    final stored = await library.story(c.story!.id);
    expect(
        (stored!.content as ScriptedStory)
            .script
            .scenes[1]
            .timeline
            .whereType<SayStep>()
            .single
            .text,
        'Changed: pond');
  });

  test('a write stopped while its own lines were lost is kept as a draft',
      () async {
    final c = controller();
    final written = await FakeScriptAuthor().write(meadowRequest());
    author.hold();
    author.failNext = AuthorOwnLinesLost(
        const [OwnLine(FigureSpeaks('Hoppel'), 'Wo ist mein Ball?')],
        story: written);
    final writing = c.write();
    await pumpEventQueue();
    c.cancel();
    author.release();
    expect(await writing, isFalse);
    expect(c.problem, isNull);
    expect((await library.stories()).single.isDraft, isTrue);
  });

  test('lost own lines in a change round can be kept, once', () async {
    final c = controller();
    await c.write();
    final id = c.story!.id;
    c.setSceneChange('s2', 'pond');
    final changed =
        await FakeScriptAuthor(title: 'Kept').write(meadowRequest());
    author.failNext = AuthorOwnLinesLost(
        const [OwnLine(FigureSpeaks('Hoppel'), 'Wo ist mein Ball?')],
        story: changed);
    expect(await c.sendChanges(), isFalse);
    expect(c.problem, isA<MakerOwnLinesLost>());
    final first = c.keepWithoutLostLines();
    final second = c.keepWithoutLostLines();
    expect(await first, isTrue);
    expect(await second, isFalse);
    expect(c.problem, isNull);
    expect((c.story!.id, c.story!.title), (id, 'Kept'));
    expect((await library.stories()).single.title, 'Kept');
  });

  test('the maker keeps own lines and the prompt within the brief limits', () {
    MakerInputs lines(List<String> texts) => MakerInputs(
        ownLinesMode: true,
        ownLines: [
          for (final text in texts) OwnLine(const FigureSpeaks('A'), text)
        ],
        language: 'de');
    expect(canWrite(lines(List.filled(maxMakerOwnLines, 'hi'))), isTrue);
    expect(canWrite(lines(List.filled(maxMakerOwnLines + 1, 'hi'))), isFalse);
    // A row's words count, not who says them.
    expect(canWrite(lines(['x' * maxMakerLineLength])), isTrue);
    expect(canWrite(lines(['x' * (maxMakerLineLength + 1)])), isFalse);
    expect(
        canWrite(
            MakerInputs(prompt: 'x' * maxMakerPromptLength, language: 'de')),
        isTrue);
    expect(
        canWrite(MakerInputs(
            prompt: 'x' * (maxMakerPromptLength + 1), language: 'de')),
        isFalse);
  });
}
