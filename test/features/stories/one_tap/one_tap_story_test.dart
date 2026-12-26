// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_library.dart'
    show StorySummary, StoryTitle;
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_from_pictures_use_case.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart';
import 'package:kritzel_theater/features/stories/one_tap/presentation/one_tap_controller.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/story_material.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/story_maker_controller.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';
import '../writing/fake_find_figures.dart';
import '../writing/fake_script_author.dart';
import '../writing/look_vocabulary_fixture.dart';
import '../playwright/craft_deck_fixture.dart';

// The one-tap story's orchestration (plan one-tap-story, T3): a fake chain that "cuts" two
// figures per picture into the harness's real drawing library, the real stage set core and
// story material on its stores, and the fake writer.

class _Painter implements FlatPainter {
  @override
  Future<String> stamp(FlatRecipe recipe) async => 'v1';

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async => null;

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async =>
      Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);
}

/// The harness's story store whose next [failSaves] saves fail.
final class _FailingSaves implements StoryLibrary {
  _FailingSaves(this._inner);

  final StoryLibrary _inner;
  var failSaves = 0;

  @override
  Future<Story> save(Story story) {
    if (failSaves > 0) {
      failSaves--;
      throw StateError('disk full');
    }
    return _inner.save(story);
  }

  @override
  Stream<void> get changes => _inner.changes;

  @override
  Future<List<StorySummary>> stories() => _inner.stories();

  @override
  Future<Story?> story(StoryId id) => _inner.story(id);

  @override
  Future<void> delete(StoryId id) => _inner.delete(id);

  @override
  Future<void> deleteAll() => _inner.deleteAll();

  @override
  Future<List<StoryTitle>> usersOf(ResourceRef resource) =>
      _inner.usersOf(resource);

  @override
  Future<Map<ResourceRef, List<StoryTitle>>> allUses(ResourceKind kind) =>
      _inner.allUses(kind);
}

void main() {
  final h = LibraryTabHarness.install();
  late FakeFindFigures chain;
  late FakeScriptAuthor author;
  late List<Drawing> pictures;

  setUp(() async {
    h.remover.painted = libraryRealJpeg;
    chain = FakeFindFigures(h);
    author = FakeScriptAuthor(title: 'Mimi im Garten');
    pictures = [
      await h.library.addDrawing(libraryTestJpeg),
      await h.library.addDrawing(libraryTestJpeg),
    ];
  });

  OneTapStory useCase(
          {StoryLibrary? library,
          StoryRequestSource? material,
          Future<CraftDeck> Function()? deck,
          int Function(int count)? pick}) =>
      OneTapStory(
        findFigures: chain,
        figures: h.library,
        stageSets: StageSetFromPictures(
            figures: h.library,
            plates: BackgroundPlates(h.library, h.remover),
            stageSets: h.stageSets,
            flats: StageSetFlats(h.stageSets, _Painter())),
        writer: WriteStory(
          material: material ??
              StoryMaterial(h.library, h.stageSets,
                  looks: shippedVocabulary, deck: shippedDeck),
          author: author,
          library: library ?? h.stories,
          clock: () => DateTime.utc(2026, 12, 20, 9),
          newId: () => 's-one-tap',
        ),
        deck: deck ?? shippedDeck,
        clock: () => DateTime.utc(2026, 12, 20, 9),
        pick: pick ?? (count) => 0,
      );

  Future<Story> stored(StoryId id) async => (await h.stories.story(id))!;

  group('the session', () {
    test('one row per step and picture; without the AI no looking', () {
      final s = OneTapSession.start(2, analyze: true);
      expect([
        for (final r in s.rows) (r.step, r.picture)
      ], [
        (OneTapStep.looking, 0),
        (OneTapStep.cutting, 0),
        (OneTapStep.parts, 0),
        (OneTapStep.looking, 1),
        (OneTapStep.cutting, 1),
        (OneTapStep.parts, 1),
        (OneTapStep.stageSet, null),
        (OneTapStep.writing, null),
      ]);
      expect(s.rows.every((r) => r.state == OneTapState.waiting), isTrue);
      expect(s.canStop, isTrue);
      final local = OneTapSession.start(1, analyze: false);
      expect(local.rowOf(OneTapStep.looking, 0), isNull);
      expect(local.rowOf(OneTapStep.parts, 0), isNull,
          reason: 'no parts without the AI');
      expect(local.rows, hasLength(3));
      expect(() => OneTapSession.start(0, analyze: true), throwsArgumentError);
    });

    test('stop: the running row ends as it does; waiting rows are stopped', () {
      final s = OneTapSession.start(1, analyze: true)
          .withRow(OneTapStep.looking, 0, OneTapState.done)
          .withRow(OneTapStep.cutting, 0, OneTapState.running)
          .stop();
      expect(s.stopping, isTrue);
      expect(s.canStop, isFalse);
      expect(s.current?.step, OneTapStep.cutting);
      final ended = s.stopped();
      expect([
        for (final r in ended.rows) r.state
      ], [
        OneTapState.done,
        OneTapState.stopped,
        OneTapState.stopped,
        OneTapState.stopped,
        OneTapState.stopped,
      ]);
    });
  });

  group('the parts and mouths (plan mouths)', () {
    test('a row per picture after the cut; the budget is the gate\'s bound',
        () async {
      chain
        ..parts = true
        ..partsFor[0] = const PartsFound(found: 1, spentUsd: 0.001);
      final u = useCase();
      expect(await u.estimateUsd(pictures, prompt: 'p', language: 'de'),
          closeTo(2 * (0.004 + 0.006) + 0.012, 1e-12),
          reason: 'the parts bound per picture is in the estimate');
      final run = u.run(pictures, prompt: 'p', language: 'de');
      final seen = <OneTapSession>[];
      run.updates.listen(seen.add);
      expect(await run.done, isA<OneTapDone>());
      expect(run.session.rowOf(OneTapStep.parts, 0)!.state, OneTapState.done);
      expect(run.session.rowOf(OneTapStep.parts, 1)!.state, OneTapState.done);
      expect(
          seen.any((s) =>
              s.current?.step == OneTapStep.parts &&
              s.rowOf(OneTapStep.cutting, s.current!.picture)!.state ==
                  OneTapState.done),
          isTrue,
          reason: 'the parts run after the cut');
      // What the first picture didn't use goes to the second.
      expect(chain.partsBudgets[0], closeTo(0.012, 1e-12));
      expect(chain.partsBudgets[1], closeTo(0.011, 1e-12));
    });

    test('some actors without parts: the row says so, the story is written',
        () async {
      chain
        ..parts = true
        ..partsFor[1] = const PartsFound(found: 1, failed: 1);
      final run = useCase().run(pictures, prompt: 'p', language: 'de');
      expect(await run.done, isA<OneTapDone>());
      expect(run.session.rowOf(OneTapStep.parts, 1)!.state, OneTapState.partly);
    });

    test('an unknown bound: no limit; without the AI no parts', () async {
      chain
        ..parts = true
        ..partsBound = null;
      await useCase().run(pictures, prompt: 'p', language: 'de').done;
      expect(chain.partsBudgets, [null, null]);
      chain.partsBudgets.clear();
      chain.partsBound = 0.006;
      final local =
          useCase().run(pictures, prompt: 'p', language: 'de', analyze: false);
      await local.done;
      expect(chain.partsBudgets, [null, null]);
      expect(local.session.rowOf(OneTapStep.parts, 0), isNull);
    });
  });

  test(
      'two pictures in one tap: scanned with the prompt, cut, one stage set, '
      'a story stored as a draft made from pictures', () async {
    final run =
        useCase().run(pictures, prompt: 'Die Katze heißt Mimi', language: 'de');
    final seen = <OneTapSession>[];
    run.updates.listen(seen.add);
    final end = await run.done;
    expect(end, isA<OneTapDone>());
    final (:story, :stageSet) = switch (end) {
      OneTapDone(:final story, stageSet: final stageSet?) => (
          story: story,
          stageSet: stageSet
        ),
      _ => throw StateError('not done'),
    };
    expect(chain.hints, ['Die Katze heißt Mimi', 'Die Katze heißt Mimi']);
    expect(chain.analysed, [true, true]);
    expect(run.session.rows.every((r) => r.state == OneTapState.done), isTrue);
    expect(seen.any((s) => s.current?.step == OneTapStep.writing), isTrue);

    // One stage set: a screen per picture, the actors taken out, the scenery painted.
    expect(stageSet.title, 'In the garden');
    expect(stageSet.setting, 'a garden');
    expect(stageSet.screens, hasLength(2));
    expect(stageSet.screens.last.way?.toward, ScreenDirection.right);
    expect([
      for (final s in stageSet.screens) s.figures.map((f) => f.name)
    ], [
      ['Mimi'],
      ['Rex'],
    ]);
    expect(await h.stageSets.stageSet(stageSet.id), isNotNull);

    // The writer got the prompt and the stage set; the draft is stored with its marks.
    final request = author.requests.single;
    expect(request.brief.prompt, 'Die Katze heißt Mimi');
    expect(request.brief.stageSets, [stageSet.id]);
    expect(request.language, 'de');
    final saved = await stored(story.id);
    expect(saved.id, const StoryId('s-one-tap'));
    expect(saved.title, 'Mimi im Garten');
    expect(saved.marks,
        containsAll([SystemMark.draft, StoryMarks.madeFromPicture]));
    expect(saved.sources.map((s) => s.id),
        containsAll([for (final p in pictures) p.id.value]));
    expect(saved.brief!.stageSets, [stageSet.id]);
    // Written under the default rules: for young children (plan audience-setting).
    expect(saved.audience, StoryAudience.child);
  });

  test('the one-tap story is stamped with the writer\'s audience', () async {
    author
      ..audience = StoryAudience.teen
      ..extraRules = true;
    final end = await useCase()
        .run(pictures, prompt: 'Die Katze heißt Mimi', language: 'de')
        .done as OneTapDone;
    final saved = await stored(end.story.id);
    expect(saved.audience, StoryAudience.teen);
    expect(saved.marks, contains(StoryMarks.extraAudienceRules));
  });

  test('a failed scan still cuts on the device and the story is written',
      () async {
    chain.failScan.add(0);
    final run = useCase().run(pictures, prompt: '', language: 'en');
    final end = await run.done;
    expect(end, isA<OneTapDone>());
    expect(
        run.session.rowOf(OneTapStep.looking, 0)!.state, OneTapState.failedOn);
    expect(run.session.rowOf(OneTapStep.cutting, 0)!.state, OneTapState.done);
    // The picture the AI didn't see: its actor is taken out all the same.
    final stageSet = (end as OneTapDone).stageSet!;
    expect(stageSet.screens.first.figures.map((f) => f.name), ['Mimi']);
    expect(author.requests.single.brief.prompt, isNull);
  });

  test('without the AI: no scans, the same flow on the device', () async {
    final run = useCase().run(pictures.take(1).toList(),
        prompt: 'x', language: 'en', analyze: false);
    expect(await run.done, isA<OneTapDone>());
    expect(chain.analysed, [false]);
    expect(run.session.rowOf(OneTapStep.looking, 0), isNull);
  });

  test('stop while cutting: ends after the step, no stage set, no story',
      () async {
    chain.hold = Completer<void>();
    final run = useCase().run(pictures, prompt: '', language: 'en');
    await pumpEventQueue();
    expect(run.session.current?.step, OneTapStep.cutting);
    run.stop();
    chain.hold!.complete();
    final end = await run.done;
    expect(end, isA<OneTapStopped>());
    expect((end as OneTapStopped).stageSet, isNull);
    expect(await h.stageSets.stageSets(), isEmpty);
    expect(author.requests, isEmpty);
    expect(run.session.rowOf(OneTapStep.writing)!.state, OneTapState.stopped);
  });

  test(
      'stop while writing: ends at once with the stage set; the story that '
      'still arrives is stored as a draft', () async {
    author.hold();
    final run = useCase().run(pictures, prompt: '', language: 'en');
    while (
        run.session.rowOf(OneTapStep.writing)!.state != OneTapState.running) {
      await pumpEventQueue();
    }
    run.stop();
    final end = await run.done;
    expect(end, isA<OneTapStopped>());
    expect((end as OneTapStopped).stageSet, isNotNull);
    expect(await h.stories.stories(), isEmpty);
    author.release();
    for (var i = 0; i < 20 && (await h.stories.stories()).isEmpty; i++) {
      await pumpEventQueue();
    }
    final late = await stored(const StoryId('s-one-tap'));
    expect(late.marks, contains(SystemMark.draft));
  });

  test('the writer fails: the stage set stays; writing again stores the story',
      () async {
    author.failNext = const AuthorAiFailed(AuthorAiProblem.offline);
    final u = useCase();
    final end = await u.run(pictures, prompt: 'p', language: 'en').done;
    expect(end, isA<OneTapWriteFailed>());
    final failed = end as OneTapWriteFailed;
    expect(failed.failure, OneTapWriteFailure.author);
    expect(failed.problem, isA<AuthorAiFailed>());
    expect(await h.stageSets.stageSet(failed.stageSet!.id), isNotNull);
    final again =
        await u.write(failed.stageSet!, pictures, prompt: 'p', language: 'en');
    expect(again, isA<OneTapDone>());
    expect(author.requests, hasLength(2));
  });

  test(
      'the story couldn\'t be stored: keep stores it again without the '
      'writer', () async {
    final library = _FailingSaves(h.stories)..failSaves = 1;
    final u = useCase(library: library);
    final end = await u.run(pictures, prompt: 'p', language: 'en').done;
    expect(end, isA<OneTapWriteFailed>());
    final failed = end as OneTapWriteFailed;
    expect(failed.failure, OneTapWriteFailure.notSaved);
    expect(failed.story, isNotNull);
    final kept = await u.keep(failed);
    expect(kept, isA<OneTapDone>());
    expect(author.requests, hasLength(1));
    expect((await stored(const StoryId('s-one-tap'))).marks,
        contains(SystemMark.draft));
  });

  test(
      'stopped while writing and the late story fails to store once: it is '
      'stored on the second try', () async {
    author.hold();
    final library = _FailingSaves(h.stories)..failSaves = 1;
    final run =
        useCase(library: library).run(pictures, prompt: '', language: 'en');
    while (
        run.session.rowOf(OneTapStep.writing)!.state != OneTapState.running) {
      await pumpEventQueue();
    }
    run.stop();
    expect(await run.done, isA<OneTapStopped>());
    author.release();
    for (var i = 0; i < 20 && (await h.stories.stories()).isEmpty; i++) {
      await pumpEventQueue();
    }
    expect((await stored(const StoryId('s-one-tap'))).marks,
        contains(SystemMark.draft));
  });

  test('the estimate: every scan and the writer bound; unknown is null',
      () async {
    final u = useCase();
    expect(await u.estimateUsd(pictures, prompt: 'p', language: 'de'),
        closeTo(0.008 + 0.012, 1e-12));
    chain.scanCost = null;
    expect(await u.estimateUsd(pictures, prompt: 'p', language: 'de'), isNull);
    chain.scanCost = 0.004;
    author.maxCost = null;
    expect(await u.estimateUsd(pictures, prompt: 'p', language: 'de'), isNull);
  });

  group('one idea, one tap', () {
    Future<void> libraryWithFigures() async {
      await h.library.saveFigures(pictures.first.id, [
        h.draft(DefaultRole.actor, 'Ritter', height: 120),
        h.draft(DefaultRole.actor, 'Katze', height: 100, x: 80),
      ]);
    }

    test(
        'the idea: candidates chosen on the device, the story written from '
        'them, stored as made from an idea with library things', () async {
      await libraryWithFigures();
      final u = useCase();
      final brief =
          await u.briefOfIdea('eine Rittergeschichte', language: 'de');
      final run = u.runIdea(brief, language: 'de');
      expect([for (final r in run.session.rows) r.step],
          [OneTapStep.choosing, OneTapStep.writing]);
      final end = await run.done;
      expect(end, isA<OneTapDone>());
      expect((end as OneTapDone).stageSet, isNull);
      expect(
          run.session.rows.every((r) => r.state == OneTapState.done), isTrue);
      final request = author.requests.single;
      expect(request.figures.first.facts!.name, 'Ritter');
      expect(request.figures.every((f) => f.optional), isTrue);
      expect(request.brief.figures, isEmpty);
      final saved = await stored(end.story.id);
      expect(
          saved.marks,
          containsAll([
            SystemMark.draft,
            StoryMarks.madeFromIdea,
            StoryMarks.withLibraryThings
          ]));
      // The fake writer casts the first figure: its drawing is a source.
      expect(saved.sources.map((s) => s.id), [pictures.first.id.value]);
      expect(saved.brief!.prompt, 'eine Rittergeschichte');
      expect(saved.audience, StoryAudience.child);
    });

    test('the idea\'s story is stamped with the writer\'s audience', () async {
      await libraryWithFigures();
      author.audience = StoryAudience.adult;
      final u = useCase();
      final end = await u
          .runIdea(await u.briefOfIdea('eine Rittergeschichte', language: 'de'),
              language: 'de')
          .done as OneTapDone;
      expect((await stored(end.story.id)).audience, StoryAudience.adult);
    });

    test(
        'an empty idea while the cards are read: the estimates and the run '
        'share one drawn idea, and the run counts as running at once',
        () async {
      await libraryWithFigures();
      final cards = Completer<CraftDeck>();
      var picks = 0;
      final c = OneTapController(
          story: useCase(deck: () => cards.future, pick: (count) => picks++),
          findFigures: chain,
          language: 'en',
          making: StoryMaking.idea);
      addTearDown(c.dispose);
      // The notice's estimate and the gate's, both before the cards are there, then "Go".
      final notice = c.estimate();
      final gate = c.estimate();
      final end = c.start();
      expect(c.phase, OneTapPhase.running);
      expect(c.session, isNull);
      cards.complete(shippedCraftDeck);
      expect(await notice, await gate);
      expect(await end, isA<OneTapDone>());
      expect(picks, 1, reason: 'one idea drawn for the estimates and the run');
      expect(
          author.requests.single.brief.seed, shippedCraftDeck.ideas.first.id);
      expect(c.phase, OneTapPhase.ended);
    });

    test('the screen is left while the cards are read: no run starts',
        () async {
      await libraryWithFigures();
      final cards = Completer<CraftDeck>();
      final c = OneTapController(
          story: useCase(deck: () => cards.future),
          findFigures: chain,
          language: 'en',
          making: StoryMaking.idea);
      final end = c.start();
      c.dispose();
      cards.complete(shippedCraftDeck);
      expect(await end, isA<OneTapStopped>());
      expect(c.run, isNull);
      expect(author.requests, isEmpty);
    });

    test('cards that can\'t be read: the idea\'s brief has no story idea',
        () async {
      final u = useCase(deck: () async => throw StateError('no cards'));
      final brief = await u.briefOfIdea('', language: 'en');
      expect(brief.prompt, isNull);
      expect(brief.seed, isNull);
    });

    test('an empty idea takes a story idea from the writer\'s list', () async {
      await libraryWithFigures();
      final u = useCase();
      final brief = await u.briefOfIdea('  ', language: 'en');
      expect(brief.prompt, isNull);
      expect(brief.seed, shippedCraftDeck.ideas.first.id);
      expect(await u.runIdea(brief, language: 'en').done, isA<OneTapDone>());
      expect(
          author.requests.single.brief.seed, shippedCraftDeck.ideas.first.id);
    });

    test('the estimate is the writer\'s request as the library offers it',
        () async {
      await libraryWithFigures();
      final u = useCase();
      final (:build, :costUsd) = await u.ideaRequest(
          await u.briefOfIdea('x', language: 'de'),
          language: 'de');
      expect(build, isA<StoryRequestReady>());
      expect(costUsd, 0.004);
    });

    test('stop while choosing: no story; a failed write can be tried again',
        () async {
      await libraryWithFigures();
      final u = useCase();
      final run =
          u.runIdea(await u.briefOfIdea('x', language: 'de'), language: 'de');
      run.stop();
      expect(await run.done, isA<OneTapStopped>());
      expect(author.requests, isEmpty);
      expect(run.session.rowOf(OneTapStep.writing)!.state, OneTapState.stopped);

      author.failNext = const AuthorAiFailed(AuthorAiProblem.offline);
      final brief = await u.briefOfIdea('x', language: 'de');
      final failed = await u.runIdea(brief, language: 'de').done;
      expect(failed, isA<OneTapWriteFailed>());
      expect((failed as OneTapWriteFailed).stageSet, isNull);
      expect(await u.writeIdea(brief, language: 'de'), isA<OneTapDone>());
    });

    test('the libraries can\'t be read: the run fails at choosing', () async {
      final u = useCase(material: _FailingMaterial());
      final run =
          u.runIdea(await u.briefOfIdea('x', language: 'de'), language: 'de');
      final end = await run.done;
      expect(end, isA<OneTapWriteFailed>());
      expect((end as OneTapWriteFailed).failure, OneTapWriteFailure.failed);
      expect(run.session.rowOf(OneTapStep.choosing)!.state, OneTapState.failed);
    });
  });

  group('one write path (review E2)', () {
    // The library's figures are on the first picture; the stories are made from the second.
    var made = 0;
    setUp(() async {
      await h.library.saveFigures(pictures.first.id, [
        h.draft(DefaultRole.actor, 'Ritter', height: 120),
        h.draft(DefaultRole.actor, 'Katze', height: 100, x: 80),
      ]);
      made = 0;
    });

    StoryMakerController maker(MakerInputs inputs) => StoryMakerController(
          writer: WriteStory(
            material: StoryMaterial(h.library, h.stageSets,
                looks: shippedVocabulary, deck: shippedDeck),
            author: author,
            library: h.stories,
            newId: () => 's-maker-${made++}',
          ),
          library: h.stories,
          stageSets: h.stageSets,
          inputs: inputs,
        );

    test(
        'a picture: the one-tap way, its "Try again" and the maker store the '
        'same sources; a change round that casts a candidate too', () async {
      author.castOptionalInWrite = true;
      final done = await useCase().run([pictures[1]],
          prompt: 'Ritter',
          language: 'de',
          withLibrary: true).done as OneTapDone;
      final oneTap = (await stored(done.story.id)).sources;
      final fromLibrary = DrawingRef(pictures.first.id.value);
      expect(oneTap, [DrawingRef(pictures[1].id.value), fromLibrary]);

      final again = await useCase().write(done.stageSet!, [pictures[1]],
          prompt: 'Ritter', language: 'de', withLibrary: true) as OneTapDone;
      expect(again.story.sources, oneTap);

      final inputs = MakerInputs(
        stageSets: [done.stageSet!.id],
        pictures: [DrawingRef(pictures[1].id.value)],
        prompt: 'Ritter',
        language: 'de',
        making: StoryMaking.picture,
        withLibrary: true,
      );
      final written = maker(inputs);
      expect(await written.write(), isTrue);
      expect(written.story!.sources, oneTap);

      // The maker's change round: written without the candidate, changed to cast it.
      author.castOptionalInWrite = false;
      final changing = maker(inputs);
      expect(await changing.write(), isTrue);
      expect(changing.story!.sources, isNot(contains(fromLibrary)));
      author.castOptionalInChange = true;
      changing.setSceneChange('s2', 'Der Ritter kommt.');
      expect(await changing.sendChanges(), isTrue);
      expect(changing.story!.sources, oneTap);
      expect((await stored(changing.story!.id)).sources, oneTap);
    });

    test('an idea: the one-tap way and the maker store the same sources',
        () async {
      final u = useCase();
      final brief =
          await u.briefOfIdea('eine Rittergeschichte', language: 'de');
      final done = await u.writeIdea(brief, language: 'de') as OneTapDone;
      expect(done.story.sources, [DrawingRef(pictures.first.id.value)]);
      final m = maker(MakerInputs.ofBrief(brief,
          language: 'de', marks: const [StoryMarks.madeFromIdea]));
      expect(await m.write(), isTrue);
      expect(m.story!.sources, done.story.sources);
      expect(m.story!.marks, containsAll(done.story.marks));
    });
  });

  test('a picture with the library switch: candidates and the mark', () async {
    final u = useCase();
    final end = await u
        .run(pictures.take(1).toList(),
            prompt: '', language: 'en', withLibrary: true)
        .done;
    expect(end, isA<OneTapDone>());
    expect(
        (await stored((end as OneTapDone).story.id)).marks,
        containsAll(
            [StoryMarks.madeFromPicture, StoryMarks.withLibraryThings]));
  });
}

final class _FailingMaterial implements StoryRequestSource {
  @override
  Future<StoryRequestBuild> build(StoryBrief brief,
          {required String language,
          bool withLibrary = false,
          StoryScript? script}) =>
      Future.error(StateError('unreadable'));

  @override
  Future<List<DrawingRef>> drawingsOf(List<StageSetId> stageSets,
          {List<FigureRef> figures = const []}) async =>
      const [];
}
