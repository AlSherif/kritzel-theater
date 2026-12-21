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
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/story_material.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';
import 'fake_find_figures.dart';
import 'fake_script_author.dart';

// The one-tap story's orchestration (plan one-tap-story, T3): a fake chain that "cuts" two
// figures per picture into the harness's real drawing library, the real stage set core and
// story material on its stores, and the fake writer.

class _Painter implements FlatPainter {
  @override
  Future<String> stamp(FlatRecipe recipe) async => 'v1';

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

  OneTapStory useCase({StoryLibrary? library}) => OneTapStory(
        findFigures: chain,
        figures: h.library,
        stageSets: StageSetFromPictures(
            figures: h.library,
            plates: BackgroundPlates(h.library, h.remover),
            stageSets: h.stageSets,
            flats: StageSetFlats(h.stageSets, _Painter())),
        material: StoryMaterial(h.library, h.stageSets),
        author: author,
        library: library ?? h.stories,
        clock: () => DateTime.utc(2026, 12, 20, 9),
        newId: () => 's-one-tap',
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
        (OneTapStep.looking, 1),
        (OneTapStep.cutting, 1),
        (OneTapStep.stageSet, null),
        (OneTapStep.writing, null),
      ]);
      expect(s.rows.every((r) => r.state == OneTapState.waiting), isTrue);
      expect(s.canStop, isTrue);
      final local = OneTapSession.start(1, analyze: false);
      expect(local.rowOf(OneTapStep.looking, 0), isNull);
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
      ]);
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
      OneTapDone(:final story, :final stageSet) => (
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
    final stageSet = (end as OneTapDone).stageSet;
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
    expect(await h.stageSets.stageSet(failed.stageSet.id), isNotNull);
    final again =
        await u.write(failed.stageSet, pictures, prompt: 'p', language: 'en');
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
}
