// SPDX-License-Identifier: AGPL-3.0-or-later

// The one write path (review E2): WriteStory builds the request, asks the writer, collects the
// story's drawings by one rule, stores the draft, keeps a late story, runs the change round and
// stores a new version. Synthetic figures only.

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes_model.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_analysis.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart'
    show StageSetLibrary;
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/data/story_material.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'fake_script_author.dart';
import 'writing_fixtures.dart';
import 'look_vocabulary_fixture.dart';
import '../../ai_access/support.dart' show ScriptedGateway;
import '../playwright/craft_deck_fixture.dart';

Figure _figure(String id, String drawing, DefaultRole role, String? name) =>
    Figure(
      id: FigureId(id),
      drawing: DrawingId(drawing),
      defaultRole: role,
      name: name,
      box: PixelBox(x: 0, y: 0, width: 10, height: 10),
      createdAt: created,
      plate: id == 'plate-meadow' ? const AllCutOutsRemoved() : null,
    );

final class _Catalog implements FigureCatalog {
  @override
  Future<Figure?> figure(FigureId id) async => switch (id.value) {
        'plate-meadow' ||
        'tree' =>
          _figure(id.value, 'meadow', DefaultRole.fixed, null),
        'rabbit' => _figure('rabbit', 'meadow', DefaultRole.fixed, 'Hoppel'),
        'fox' => _figure('fox', 'forest', DefaultRole.actor, 'Fuchs'),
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

/// [StoryMaterial] that counts its drawing reads and can fail them.
final class _Material implements StoryRequestSource {
  _Material(this._inner);

  final StoryMaterial _inner;
  var drawingReads = 0;
  var failDrawings = false;

  /// Fails the reads after the first [n] (null: never).
  int? failAfter;

  @override
  Future<StoryRequestBuild> build(StoryBrief brief,
          {required String language,
          bool withLibrary = false,
          StoryScript? script}) =>
      _inner.build(brief,
          language: language, withLibrary: withLibrary, script: script);

  @override
  Future<List<DrawingRef>> drawingsOf(List<StageSetId> stageSets,
      {List<FigureRef> figures = const []}) async {
    drawingReads++;
    if (failDrawings || (failAfter != null && drawingReads > failAfter!)) {
      throw StateError('unreadable');
    }
    return _inner.drawingsOf(stageSets, figures: figures);
  }
}

/// A store whose saves fail while [failing].
final class _Library implements StoryLibrary {
  _Library(this._inner);

  final DriftStoryLibrary _inner;
  var failing = false;

  @override
  Future<Story> save(Story story) =>
      failing ? Future.error(StateError('full')) : _inner.save(story);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late DriftStoryLibrary stories;
  late _Library library;
  late FakeScriptAuthor author;
  late _Material material;
  var ids = 0;

  setUp(() {
    stories = DriftStoryLibrary(StoriesDatabase(NativeDatabase.memory()));
    library = _Library(stories);
    author = FakeScriptAuthor();
    material = _Material(StoryMaterial(_Catalog(), _Sets(),
        looks: shippedVocabulary, deck: shippedDeck));
    ids = 0;
  });
  tearDown(() => stories.close());

  WriteStory writer({AiWishLog wishes = AiWishLog.none}) => WriteStory(
        material: material,
        author: author,
        library: library,
        wishes: wishes,
        clock: () => DateTime.utc(2026, 12, 21),
        newId: () => 'story-${ids++}',
      );

  StoryToWrite onMeadow({bool withLibrary = false}) => StoryToWrite.of(
        MakerInputs(
          stageSets: const [StageSetId('set1')],
          pictures: const [DrawingRef('picked')],
          prompt: 'Hoppel sucht seinen Ball.',
          language: 'de',
          making: StoryMaking.picture,
          withLibrary: withLibrary,
        ),
      );

  group('"Everyone plays" (ADR-0035)', () {
    // On the meadow the rabbit is the one figure the library knows that can act.
    StoryToWrite everyone(
            {bool everyonePlays = true, List<FigureRef> leftOut = const []}) =>
        StoryToWrite.of(MakerInputs(
          stageSets: const [StageSetId('set1')],
          pictures: const [DrawingRef('picked')],
          prompt: 'Hoppel sucht seinen Ball.',
          language: 'de',
          making: StoryMaking.picture,
          everyonePlays: everyonePlays,
          leftOut: leftOut,
        ));
    Future<List<String>> missing(Story story) async {
      final build = await writer().request(story.brief!, language: 'de');
      return [
        for (final f in WriteStory.missingIn(
            story, (build as StoryRequestReady).request))
          f.ref.id,
      ];
    }

    test('everyone is on stage: nothing more is sent', () async {
      final end = await writer().write(everyone()) as Written;
      expect(author.changes, isEmpty);
      expect(end.authored.sends, 1);
      expect(end.story.brief!.everyonePlays, isTrue);
      expect(await missing(end.story), isEmpty);
    });

    test('a miss: the writer is asked once and the repaired story is kept',
        () async {
      author
        ..castNobody = true
        ..repairBrings = 1
        ..asked = const [];
      final end = await writer().write(everyone()) as Written;
      expect(author.changes, hasLength(1));
      final change = author.changes.single.single;
      expect(change.scene, isNull);
      expect(change.text, startsWith('Everyone plays:'));
      expect(change.text, contains('Hoppel'));
      expect(end.saved, isTrue);
      expect(await missing(end.story), isEmpty);
      final saved = (await stories.story(end.story.id))!;
      final script = (saved.content as ScriptedStory).script;
      expect(script.cast.map((m) => m.figure), [const FigureRef('rabbit')]);
      // Nothing of the first answer is lost: its title, its outline, both costs and sends.
      expect(saved.title, 'The lost ball');
      expect(end.authored.outline, hasLength(2));
      expect(end.authored.sends, 2);
      expect(end.authored.costUsd, closeTo(0.003, 1e-12));
    });

    test(
        'still missing after the repair: the first story is kept and the '
        'review can name who is missing', () async {
      author.castNobody = true; // and a repair that brings nobody
      final end = await writer().write(everyone()) as Written;
      expect(author.changes, hasLength(1), reason: 'asked once, never twice');
      expect(end.saved, isTrue);
      expect(await missing(end.story), ['rabbit']);
      final script = (end.story.content as ScriptedStory).script;
      expect(script.cast, isEmpty, reason: 'the story as first written');
      expect(end.story.title, 'The lost ball');
      expect(end.authored.sends, 2, reason: 'the repair was paid');
      expect(end.authored.costUsd, closeTo(0.003, 1e-12));
    });

    test('a repair that fails: the first story is kept', () async {
      author
        ..castNobody = true
        ..failNextChange = const AuthorAiFailed(AuthorAiProblem.offline);
      final end = await writer().write(everyone()) as Written;
      expect(end.saved, isTrue);
      expect(await missing(end.story), ['rabbit']);
    });

    test('not asked, or the figure left out: no repair', () async {
      author.castNobody = true;
      final plain =
          await writer().write(everyone(everyonePlays: false)) as Written;
      expect(await missing(plain.story), isEmpty);
      final left = await writer()
          .write(everyone(leftOut: const [FigureRef('rabbit')])) as Written;
      expect(left.story.brief!.leftOut, const [FigureRef('rabbit')]);
      expect(await missing(left.story), isEmpty);
      expect(author.changes, isEmpty);
    });

    test('the estimate counts the possible repair', () async {
      final w = writer();
      Future<double?> of(StoryToWrite story) async => w.estimateUsd(
          ((await w.request(story.brief, language: 'de')) as StoryRequestReady)
              .request);
      expect(await of(everyone(everyonePlays: false)), closeTo(0.004, 1e-12));
      expect(await of(everyone()), closeTo(0.008, 1e-12));
      expect(await w.maxCostUsd('de'), closeTo(0.012, 1e-12));
      expect(
          await w.maxCostUsd('de', everyonePlays: true), closeTo(0.024, 1e-12));
    });
  });

  test('a written story is stored at once as a draft with its brief and marks',
      () async {
    final end = await writer().write(onMeadow());
    expect(end, isA<Written>());
    final written = end as Written;
    expect(written.saved, isTrue);
    final saved = (await stories.story(written.story.id))!;
    expect(saved.marks, contains(SystemMark.draft));
    expect(saved.marks, contains(StoryMarks.madeFromPicture));
    expect(saved.marks, isNot(contains(StoryMarks.withLibraryThings)));
    expect(saved.brief!.prompt, 'Hoppel sucht seinen Ball.');
    expect(saved.createdAt, DateTime.utc(2026, 12, 21));
    expect(saved.id, const StoryId('story-0'));
  });

  test(
      'the single call reads a card as the story\'s audience does: the little '
      'ones\' "Sarcastic" has no irony, the kids\' has its addition and notes '
      '(plan new-cards)', () async {
    final card = shippedCraftDeck.card(CardKinds.tone, 'sarcastic')!;
    StoryToWrite sarcastic() => StoryToWrite.of(MakerInputs(
          stageSets: const [StageSetId('set1')],
          pictures: const [DrawingRef('picked')],
          tone: 'sarcastic',
          language: 'en',
          making: StoryMaking.picture,
        ));
    for (final audience in ['little', 'child', 'teen', 'adult', 'later']) {
      author.requests.clear();
      final writer = WriteStory(
        material: material,
        author: author,
        library: library,
        audience: () async => audience,
        newId: () => 'story-${ids++}',
      );
      expect(await writer.write(sarcastic()), isA<Written>());
      final sent = author.requests.single;
      expect(sent.tone!.text, shippedCraftDeck.textFor(card, audience),
          reason: audience);
      expect(sent.inputText, contains(sent.tone!.text), reason: audience);
      // Asked again, for anybody, the request says the same.
      expect(sent.forAudience('adult').tone!.text, sent.tone!.text);
    }
    author.requests.clear();
    await WriteStory(
      material: material,
      author: author,
      library: library,
      audience: () async => 'little',
      newId: () => 'story-${ids++}',
    ).write(sarcastic());
    final little = author.requests.single.tone!.text;
    expect(little, card.insteadFor['little']);
    expect(little, isNot(contains('irony. The narrator says one thing')));
    expect(little, isNot(contains('Devices that fit')));
  });

  test(
      'every written story is stamped with the audience it was written under '
      '(plan audience-setting)', () async {
    var saved = (await writer().write(onMeadow()) as Written).story;
    expect((await stories.story(saved.id))!.audience, StoryAudience.child);
    expect(saved.marks, isNot(contains(StoryMarks.extraAudienceRules)));

    author
      ..audience = StoryAudience.adult
      ..extraRules = true;
    saved = (await writer().write(onMeadow()) as Written).story;
    final stored = (await stories.story(saved.id))!;
    expect(stored.audience, StoryAudience.adult);
    expect(stored.marks, contains(StoryMarks.extraAudienceRules));
    expect(stored.marks, contains(SystemMark.draft));

    // Written again from it under other rules: the new rules' audience, the old mark not kept.
    author
      ..audience = StoryAudience.teen
      ..extraRules = false;
    final again = await writer().write(StoryToWrite(
        brief: stored.brief!,
        language: 'de',
        kept: StoryMarks.keptBy(stored.marks))) as Written;
    expect(again.story.audience, StoryAudience.teen);
    expect(again.story.marks, isNot(contains(StoryMarks.extraAudienceRules)));
  });

  test(
      'a story for the little ones is stamped little and keeps it through '
      'save, load and "Write again"', () async {
    author
      ..audience = StoryAudience.little
      ..extraRules = false;
    final saved = (await writer().write(onMeadow()) as Written).story;
    expect(saved.audience, StoryAudience.little);
    final stored = (await stories.story(saved.id))!;
    expect(stored.audience, StoryAudience.little);
    final again = await writer().write(StoryToWrite(
        brief: stored.brief!,
        language: 'de',
        kept: StoryMarks.keptBy(stored.marks))) as Written;
    expect(again.story.audience, StoryAudience.little);
  });

  test('a story kept without the lost lines is stamped too', () async {
    author
      ..audience = StoryAudience.teen
      ..extraRules = true;
    final authored = await author.write((await writer()
            .request(onMeadow().brief, language: 'de') as StoryRequestReady)
        .request);
    final kept = await writer().keep(authored, onMeadow(), null) as Written;
    expect(kept.story.audience, StoryAudience.teen);
    expect(kept.story.marks, contains(StoryMarks.extraAudienceRules));
  });

  test(
      'an unwired look vocabulary fails the write visibly, nothing is sent '
      '(review G5)', () async {
    material = _Material(StoryMaterial(_Catalog(), _Sets(),
        looks: const UnwiredLookVocabulary(), deck: shippedDeck));
    final end = await writer().write(onMeadow());
    expect(end, isA<WriteFailed>());
    expect((end as WriteFailed).failure, WriteFailure.failed);
    expect(author.requests, isEmpty);
  });

  test('the request carries the looks and the tone\'s start looks', () async {
    final build = await material.build(
        StoryBrief(prompt: 'x', tone: 'unbearablyBoring'),
        language: 'en');
    final request = (build as StoryRequestReady).request;
    expect(
        request.looks.knows(LookAxis.weather, const LookId('stormy')), isTrue);
    expect(request.inputText, contains('Looks (use only these ids):'));
    expect(request.inputText, contains('mood look boring'));
  });

  test(
      'with the recorded staged answer, a maker input and a one-tap input '
      'both get a v5 story with a look and a transition per scene, an opening '
      'and a closing (plan writer-looks)', () async {
    final gateway = _StagedGateway();
    WriteStory staged() => WriteStory(
          material: material,
          author: OpenRouterScriptAuthor(gateway),
          library: library,
          newId: () => 'staged-${ids++}',
        );
    final oneTap = StoryToWrite.of(MakerInputs(
      stageSets: const [StageSetId('set1')],
      pictures: const [DrawingRef('picked')],
      prompt: '',
      language: 'de',
      making: StoryMaking.picture,
    ));
    for (final input in [onMeadow(), oneTap]) {
      final end = await staged().write(input);
      expect(end, isA<Written>(), reason: '${input.brief.prompt}');
      final authored = (end as Written).authored;
      // This library's owl screen has no window: the window's glow is a hint for one repair
      // round, then kept out (Decision 4: never blocks).
      expect(authored.sends, 2);
      expect(authored.needs, {'a staging hint left after the repair': 1});
      final script = authored.script;
      expect(validateScript(script), isA<ValidScript>());
      expect(script.look.mood, const LookId('cheerful'));
      expect(script.opening.kind, ChangeKind.paperDissolve);
      expect(script.closing.pace, ChangePace.slow);
      expect(script.scenes.map((s) => s.look.weather.id), ['sunny', 'clear']);
      expect(
          script.scenes.map((s) => s.transition), everyElement(isA<Change>()));
    }
    // Both requests carried the same looks.
    final [maker, _, tap, _] = gateway.texts;
    String looksOf(String text) =>
        text.substring(text.indexOf('Looks (use only these ids):'));
    expect(
        looksOf(maker).split('\n\n').first, looksOf(tap).split('\n\n').first);
    // One picture without a prompt, but the meadow set has two screens: no "one place" ask.
    expect(tap, isNot(contains('two or three scenes on this place')));
  });

  group('the sources rule', () {
    test('the pictures, then the stage sets\' drawings, each once', () async {
      final end = await writer().write(onMeadow()) as Written;
      expect(end.story.sources,
          const [DrawingRef('picked'), DrawingRef('meadow')]);
      // Nothing optional: one read only.
      expect(material.drawingReads, 1);
    });

    test('a library candidate the story casts adds its drawing', () async {
      author.castOptionalInWrite = true;
      final end = await writer().write(onMeadow(withLibrary: true)) as Written;
      expect(end.story.sources, const [
        DrawingRef('picked'),
        DrawingRef('meadow'),
        DrawingRef('forest'),
      ]);
      expect(end.story.marks, contains(StoryMarks.withLibraryThings));
    });

    test('candidates offered but not cast add nothing', () async {
      final end = await writer().write(onMeadow(withLibrary: true)) as Written;
      expect(
          author.requests.single.figures.where((f) => f.optional), isNotEmpty);
      expect(end.story.sources,
          const [DrawingRef('picked'), DrawingRef('meadow')]);
    });

    test('a failing read of the candidates\' drawings keeps the base',
        () async {
      author.castOptionalInWrite = true;
      material.failAfter = 1;
      final end = await writer().write(onMeadow(withLibrary: true)) as Written;
      expect(end.story.sources,
          const [DrawingRef('picked'), DrawingRef('meadow')]);
    });
  });

  test('too much material: nothing is sent', () async {
    final end = await writer().write(onMeadow(),
        request: Future.value(const StoryRequestTooMuch(9000, 8000)));
    expect((end as WriteFailed).failure, WriteFailure.tooMuch);
    expect(author.requests, isEmpty);
  });

  test('a writer problem is the author failure', () async {
    author.failNext = const AuthorAiFailed(AuthorAiProblem.offline);
    final end = await writer().write(onMeadow()) as WriteFailed;
    expect(end.failure, WriteFailure.author);
    expect(end.problem, isA<AuthorAiFailed>());
  });

  test('unreadable libraries fail before anything is sent', () async {
    material.failDrawings = true;
    final end = await writer().write(onMeadow()) as WriteFailed;
    expect(end.failure, WriteFailure.failed);
    expect(author.requests, isEmpty);
  });

  test('a failing store keeps the draft for the caller', () async {
    library.failing = true;
    final end = await writer().write(onMeadow()) as Written;
    expect(end.saved, isFalse);
    expect(end.story.marks, contains(SystemMark.draft));
    library.failing = false;
    final stored = await writer().saveAgain(end.story);
    expect(stored!.id, end.story.id);
    expect(await stories.story(end.story.id), isNotNull);
  });

  test('stopped waiting: the story is stored quietly', () async {
    author.hold();
    var waiting = true;
    final writing = writer().write(onMeadow(), waiting: () => waiting);
    await pumpEventQueue();
    waiting = false;
    author.release();
    expect(await writing, isA<WrittenLate>());
    expect((await stories.stories()).single.marks, contains(SystemMark.draft));
  });

  test('stopped waiting while own lines were lost: that story is kept',
      () async {
    final written = await FakeScriptAuthor().write(meadowRequest());
    author.failNext = AuthorOwnLinesLost(
        const [OwnLine(FigureSpeaks('Hoppel'), 'Wo ist mein Ball?')],
        story: written);
    expect(await writer().write(onMeadow(), waiting: () => false),
        isA<WrittenLate>());
    expect((await stories.stories()).single.marks, contains(SystemMark.draft));
  });

  test('own lines lost while waiting: the problem carries the story', () async {
    final written = await FakeScriptAuthor().write(meadowRequest());
    author.failNext = AuthorOwnLinesLost(
        const [OwnLine(FigureSpeaks('Hoppel'), 'Wo ist mein Ball?')],
        story: written);
    final end = await writer().write(onMeadow()) as WriteFailed;
    expect(end.problem, isA<AuthorOwnLinesLost>());
    expect(await stories.stories(), isEmpty);
    final kept = await writer().keep(written, onMeadow(), null) as Written;
    expect(kept.saved, isTrue);
    expect(
        kept.story.sources, const [DrawingRef('picked'), DrawingRef('meadow')]);
  });

  test('keep: stopped waiting meanwhile, the story is stored quietly',
      () async {
    final written = await FakeScriptAuthor().write(meadowRequest());
    expect(await writer().keep(written, onMeadow(), null, waiting: () => false),
        isA<WrittenLate>());
    expect((await stories.stories()).single.marks, contains(SystemMark.draft));
  });

  test('keep: unreadable libraries keep the pictures alone', () async {
    material.failDrawings = true;
    final written = await FakeScriptAuthor().write(meadowRequest());
    final kept = await writer().keep(written, onMeadow(), null) as Written;
    expect(kept.story.sources, const [DrawingRef('picked')]);
  });

  group('the change round', () {
    Future<(WriteStory, Story)> written({bool withLibrary = true}) async {
      final w = writer();
      final end = await w.write(onMeadow(withLibrary: withLibrary)) as Written;
      return (w, end.story);
    }

    Future<StoryRequestBuild> requestOf(WriteStory w, Story story) =>
        w.request(story.brief!,
            language: story.language,
            withLibrary: true,
            script: (story.content as ScriptedStory).script);

    test('changes the scenes asked for, joins the cast candidate\'s drawing',
        () async {
      final (w, story) = await written();
      author.castOptionalInChange = true;
      final end = await w.change(
          story, const [ChangeRequest('s2', 'Der Fuchs kommt.')],
          request: requestOf(w, story)) as Changed;
      expect(end.saved, isTrue);
      expect(end.story.id, story.id);
      expect(end.story.sources, contains(const DrawingRef('forest')));
      expect((await stories.story(story.id))!.sources,
          contains(const DrawingRef('forest')));
    });

    test(
        'a change round stamps the audience it was written under; a hand-made '
        'copy keeps the story\'s', () async {
      final (w, story) = await written();
      expect(story.audience, StoryAudience.child);
      author
        ..audience = StoryAudience.teen
        ..extraRules = true;
      final changed = await w.change(
          story, const [ChangeRequest('s2', 'Der Fuchs kommt.')],
          request: requestOf(w, story)) as Changed;
      expect(changed.story.audience, StoryAudience.teen);
      expect(changed.story.marks, contains(StoryMarks.extraAudienceRules));
      expect(changed.story.marks, contains(SystemMark.draft));
      expect((await stories.story(story.id))!.audience, StoryAudience.teen);

      final copy = await w.newVersion(changed.story);
      expect(copy!.audience, StoryAudience.teen);
      expect(copy.marks, contains(StoryMarks.extraAudienceRules));

      author
        ..audience = StoryAudience.child
        ..extraRules = false;
      final back = await w.change(
          changed.story, const [ChangeRequest('s2', 'Sanfter.')],
          request: requestOf(w, changed.story)) as Changed;
      expect(back.story.audience, StoryAudience.child);
      expect(back.story.marks, isNot(contains(StoryMarks.extraAudienceRules)));
    });

    test('stopped waiting: the answer goes back to the caller', () async {
      final (w, story) = await written();
      final end = await w.change(story, const [ChangeRequest('s2', 'pond')],
          request: requestOf(w, story), waiting: () => false);
      expect(end, isA<ChangedLate>());
      final late = end as ChangedLate;
      final applied = await w.applyChange(
          story.copyWith(title: 'Renamed'), late.authored, late.request,
          keepTitle: true);
      expect(applied.story.title, 'Renamed');
      final shown = await w.changedStory(story, late.authored, late.request);
      expect(shown.title, late.authored.title);
      expect(await stories.story(story.id), isNotNull);
    });

    test('too much, a writer problem, unreadable', () async {
      final (w, story) = await written();
      expect(
          (await w.change(story, const [ChangeRequest(null, 'x')],
                      request:
                          Future.value(const StoryRequestTooMuch(9000, 8000)))
                  as ChangeFailed)
              .failure,
          WriteFailure.tooMuch);
      author.failNext = const AuthorAiFailed(AuthorAiProblem.offline);
      expect(
          (await w.change(story, const [ChangeRequest(null, 'x')],
                  request: requestOf(w, story)) as ChangeFailed)
              .failure,
          WriteFailure.author);
      expect(
          (await w.change(story, const [ChangeRequest(null, 'x')],
                  request: Future.error(StateError('x'))) as ChangeFailed)
              .failure,
          WriteFailure.failed);
    });
  });

  test('a new version is a stored draft based on the story', () async {
    final w = writer();
    final story = (await w.write(onMeadow()) as Written).story;
    final copy = await w.newVersion(story);
    expect(copy!.basedOn, story.id);
    expect(copy.id, isNot(story.id));
    expect(copy.marks, contains(SystemMark.draft));
    library.failing = true;
    expect(await w.newVersion(story), isNull);
  });

  group('what the AI asked for (plan ai-wishes-and-test-stories)', () {
    const aurora = AiWish(AiWishKind.weather, 'aurora');

    setUp(() => author.asked = const [aurora]);

    test('each write and each change round records once', () async {
      final log = _Log();
      final w = writer(wishes: log);
      final story = (await w.write(onMeadow()) as Written).story;
      await pumpEventQueue();
      expect(log.records, [
        [aurora]
      ]);
      await w.change(story, const [ChangeRequest('s2', 'x')],
          request: w.request(story.brief!, language: 'de'));
      await pumpEventQueue();
      expect(log.records, hasLength(2));
    });

    test('keep, applyChange, changedStory and newVersion record nothing',
        () async {
      final log = _Log();
      final w = writer(wishes: log);
      final written = await FakeScriptAuthor().write(meadowRequest());
      final story = (await w.keep(written, onMeadow(), null) as Written).story;
      final changed = await FakeScriptAuthor().change(
          meadowRequest(),
          (story.content as ScriptedStory).script,
          const [ChangeRequest('s2', 'x')]);
      await w.applyChange(story, changed, null);
      await w.changedStory(story, changed, null);
      await w.newVersion(story);
      await pumpEventQueue();
      expect(log.records, isEmpty);
    });

    test('a late story and one without the lost lines record too', () async {
      final log = _Log();
      final w = writer(wishes: log);
      expect(
          await w.write(onMeadow(), waiting: () => false), isA<WrittenLate>());
      author.failNext = AuthorOwnLinesLost(
          const [OwnLine(FigureSpeaks('Hoppel'), 'Wo ist mein Ball?')],
          story: await author.write(meadowRequest()));
      expect(await w.write(onMeadow()), isA<WriteFailed>());
      await pumpEventQueue();
      expect(log.records, hasLength(2));
    });

    test('a story without wishes records nothing', () async {
      author.asked = const [];
      final log = _Log();
      await writer(wishes: log).write(onMeadow());
      await pumpEventQueue();
      expect(log.records, isEmpty);
    });

    test('a failing log never fails a write', () async {
      for (final log in [_Log(throwing: true), _Log(failing: true)]) {
        expect(await writer(wishes: log).write(onMeadow()), isA<Written>());
        await pumpEventQueue();
      }
    });
  });

  test('estimates go to the writer', () async {
    final w = writer();
    final build = await w.request(onMeadow().brief, language: 'de');
    expect(await w.estimateUsd((build as StoryRequestReady).request), 0.004);
    expect(await w.maxCostUsd('de'), 0.012);
  });
}

/// The gateway answering every send with the recorded staged answer.
/// The real gateway with its one loop (plan provider-port), answering every send with the
/// recorded staged answer.
final class _StagedGateway extends ScriptedGateway {
  _StagedGateway()
      : super(const [], costUsd: 0.003, model: 'anthropic/claude-haiku-5.5') {
    provider.answer = jsonDecode(
        File('test/fixtures/stories/llm/write_staged.json')
            .readAsStringSync()) as Map<String, Object?>;
  }

  /// The text of every request sent.
  List<String> get texts => [
        for (final request in requests)
          request.parts.whereType<AiText>().map((t) => t.text).join(),
      ];
}

/// Records what it is asked to record; [throwing] throws at once, [failing] fails the future.
final class _Log implements AiWishLog {
  _Log({this.throwing = false, this.failing = false});

  final bool throwing;
  final bool failing;
  final records = <List<AiWish>>[];

  @override
  Future<void> record(Iterable<AiWish> asked) {
    if (throwing) throw StateError('broken');
    if (failing) return Future.error(StateError('broken'));
    records.add([...asked]);
    return Future.value();
  }

  @override
  Future<AiWishes> read() async => AiWishes.empty;

  @override
  Future<void> clear() async {}
}
