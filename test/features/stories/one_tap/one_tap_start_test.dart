// SPDX-License-Identifier: AGPL-3.0-or-later

// The one-tap run from anything (plan one-tap-from-anywhere, T2): saved pictures skip what
// they have, a stage set skips everything before the writing, the estimate counts only what
// runs, and every row says what it made. Fakes: the chain, the writer; the libraries are the
// harness's real ones, with made-up drawings.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_from_pictures_use_case.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/story_material.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';
import '../playwright/craft_deck_fixture.dart';
import '../writing/fake_find_figures.dart';
import '../writing/fake_script_author.dart';
import '../writing/look_vocabulary_fixture.dart';

class _Painter implements FlatPainter {
  @override
  Future<String> stamp(FlatRecipe recipe) async => 'v1';

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async => null;

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async =>
      Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);
}

void main() {
  final h = LibraryTabHarness.install();
  late FakeFindFigures chain;
  late FakeScriptAuthor author;

  setUp(() {
    h.remover.painted = libraryRealJpeg;
    chain = FakeFindFigures(h)..parts = true;
    author = FakeScriptAuthor(title: 'Mimi im Garten');
  });

  OneTapStory useCase() => OneTapStory(
        findFigures: chain,
        figures: h.library,
        stageSets: StageSetFromPictures(
            figures: h.library,
            plates: BackgroundPlates(h.library, h.remover),
            stageSets: h.stageSets,
            flats: StageSetFlats(h.stageSets, _Painter())),
        stageSetLibrary: h.stageSets,
        writer: WriteStory(
          material: StoryMaterial(h.library, h.stageSets,
              looks: shippedVocabulary, deck: shippedDeck),
          author: author,
          library: h.stories,
          clock: () => DateTime.utc(2026, 12, 30, 9),
          newId: () => 's-one-tap',
        ),
        deck: shippedDeck,
        clock: () => DateTime.utc(2026, 12, 30, 9),
        pick: (count) => 0,
      );

  Future<Drawing> fresh() => h.library.addDrawing(libraryTestJpeg);

  /// A picture the AI looked at and nobody cut.
  Future<Drawing> looked() async {
    final drawing = await fresh();
    await h.library.applyAnalysis(
        drawing.id,
        DrawingAnalysis(
            formatVersion: 2,
            model: 'test/model',
            language: 'de',
            drawing: DrawingFindings(title: 'Garden'),
            figures: const []));
    return drawing;
  }

  /// A cut picture: an actor big enough for parts (with them when [withParts]), a prop and
  /// scenery.
  Future<(Drawing, List<Figure>)> cut(String actor,
      {bool withParts = false}) async {
    final drawing = await fresh();
    final saved = await h.library.saveFigures(drawing.id, [
      // Wide enough to be asked for its parts.
      FigureDraft(
          spritePng: libraryTestPng,
          maskPng: libraryTestPng,
          box: PixelBox(x: 10, y: 10, width: 220, height: 40),
          defaultRole: DefaultRole.actor,
          name: actor),
      h.draft(DefaultRole.movable, '$actor\'s ball', height: 30, x: 240),
      h.draft(DefaultRole.fixed, 'Tree', height: 120, x: 120),
    ]);
    if (withParts) {
      await h.library.applyParts(
          saved.first.id,
          FigureParts(
              formatVersion: 1,
              model: 'test/model',
              language: 'de',
              parts: const []));
    }
    return (drawing, saved);
  }

  ResourceRef refOf(Drawing d) => ResourceRef(ResourceKind.drawing, d.id.value);

  List<(OneTapStep, int?, OneTapState)> rows(OneTapSession s) =>
      [for (final r in s.rows) (r.step, r.picture, r.state)];

  group('the starts', () {
    test('1 to 6 pictures, each once', () {
      expect(() => FromPictures(const []), throwsArgumentError);
      expect(() => FromPictures([for (var i = 0; i < 7; i++) DrawingId('d$i')]),
          throwsArgumentError);
      expect(() => FromPictures(const [DrawingId('a'), DrawingId('a')]),
          throwsArgumentError);
      expect(FromPictures([for (var i = 0; i < 6; i++) DrawingId('d$i')]),
          isA<OneTapStart>());
      expect(() => FromNewPhotos(const []), throwsArgumentError);
    });

    test('the session: steps that are there show so and never change', () {
      const ref = ResourceRef(ResourceKind.drawing, 'd1');
      final s = OneTapSession.from([
        (look: false, cut: false, parts: true, ref: ref),
      ], analyze: true);
      expect(rows(s), [
        (OneTapStep.looking, 0, OneTapState.alreadyThere),
        (OneTapStep.cutting, 0, OneTapState.alreadyThere),
        (OneTapStep.parts, 0, OneTapState.waiting),
        (OneTapStep.stageSet, null, OneTapState.waiting),
        (OneTapStep.writing, null, OneTapState.waiting),
      ]);
      expect(s.rowOf(OneTapStep.cutting, 0)!.made, ref,
          reason: 'what is there can be opened');
      expect(s.rowOf(OneTapStep.parts, 0)!.made, isNull);
      final after = s.withRow(OneTapStep.cutting, 0, OneTapState.done);
      expect(
          after.rowOf(OneTapStep.cutting, 0)!.state, OneTapState.alreadyThere);
      expect(rows(s.stop().stopped()).take(2).map((r) => r.$3),
          everyElement(OneTapState.alreadyThere),
          reason: 'a stop leaves what was there');
      final made = s.withRow(OneTapStep.parts, 0, OneTapState.done, made: ref);
      expect(made.rowOf(OneTapStep.parts, 0)!.made, ref);
      expect(
          made
              .withRow(OneTapStep.parts, 0, OneTapState.partly)
              .rowOf(OneTapStep.parts, 0)!
              .made,
          ref,
          reason: 'kept when not given');
    });

    test('the session of a stage set: no picture rows, the stage set is there',
        () {
      const ref = ResourceRef(ResourceKind.stageSet, 'set1');
      final s = OneTapSession.from(const [], analyze: true, stageSet: ref);
      expect(rows(s), [
        (OneTapStep.stageSet, null, OneTapState.alreadyThere),
        (OneTapStep.writing, null, OneTapState.waiting),
      ]);
      expect(s.rows.first.made, ref);
      expect(() => OneTapSession.from(const [], analyze: true),
          throwsArgumentError);
    });
  });

  group('the material', () {
    test('saved pictures: what each has, and who would play', () async {
      final a = await fresh();
      final b = await looked();
      final (c, cFigures) = await cut('Mimi');
      final (d, dFigures) = await cut('Rex', withParts: true);
      final m =
          await useCase().material(FromPictures([a.id, b.id, c.id, d.id]));
      expect(m.pictures.map((p) => p.id), [a.id, b.id, c.id, d.id]);
      expect(m.stageSet, isNull);
      expect(m.needs, [
        (look: true, cut: true, parts: true, ref: refOf(a)),
        (look: false, cut: true, parts: true, ref: refOf(b)),
        (look: false, cut: false, parts: true, ref: refOf(c)),
        (look: false, cut: false, parts: false, ref: refOf(d)),
      ]);
      expect(
          m.players.map((f) => f.id),
          [
            cFigures[0].id,
            cFigures[1].id,
            dFigures[0].id,
            dFigures[1].id,
          ],
          reason: 'who can act or move, in the pictures\' order; no scenery');
      expect(m.worksOn, {a.id, b.id, c.id, d.id});
    });

    test('a picture that is gone is left out; none left fails', () async {
      final a = await fresh();
      final u = useCase();
      final m = await u.material(FromPictures([const DrawingId('gone'), a.id]));
      expect(m.pictures.map((p) => p.id), [a.id]);
      expect(m.progress, hasLength(1));
      await expectLater(u.material(FromPictures(const [DrawingId('gone')])),
          throwsStateError);
      await expectLater(
          u.material(const FromStageSet(StageSetId('gone'))), throwsStateError);
    });

    test(
        'a stage set: its players are the figures "Everyone plays" asks for, also '
        'an actor that stands as scenery (code review)', () async {
      final (_, figures) = await cut('Mimi');
      final [mimi, ball, tree] = figures;
      PlacedFigure placed(Figure f, StageRole role) => PlacedFigure(
          figure: FigureRef(f.id.value),
          x: 0.5,
          y: 0.8,
          role: role,
          makesSounds: false);
      final set = await h.stageSets.save(StageSet(
        id: const StageSetId('garden'),
        title: 'Garden',
        screens: [
          StageScreen(base: const PaperScreenBase(), figures: [
            // An actor in the library, placed as scenery: the writer's rule still wants it.
            placed(mimi, StageRole.fixed),
            placed(tree, StageRole.fixed),
            placed(ball, StageRole.movable),
          ]),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ));
      final m = await useCase().material(FromStageSet(set.id));
      expect(m.players.map((f) => f.id), [mimi.id, ball.id]);
    });

    test('a stage set: the run works on the pictures it was cut from',
        () async {
      final (_, [mimi, ...]) = await cut('Mimi');
      final (_, [_, _, tree]) = await cut('Rex');
      await cut('Nobody');
      final set = await h.stageSets.save(StageSet(
        id: const StageSetId('garden'),
        title: 'Garden',
        screens: [
          // One picture as the background, a figure of another on it.
          StageScreen(
              base: PlateScreenBase(FigureRef(tree.id.value)),
              figures: [
                PlacedFigure(
                    figure: FigureRef(mimi.id.value),
                    x: 0.5,
                    y: 0.8,
                    role: StageRole.fixed,
                    makesSounds: false),
              ]),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ));
      final m = await useCase().material(FromStageSet(set.id));
      expect(m.worksOn, {mimi.drawing, tree.drawing});
    });

    test('new photos: nothing is there', () async {
      final a = await fresh();
      final m = await useCase().material(FromNewPhotos([a]));
      expect(m.needs, [(look: true, cut: true, parts: true, ref: null)]);
      expect(m.players, isEmpty);
      expect(m.worksOn, {a.id});
    });
  });

  group('the estimate counts only what runs', () {
    test('per mix of pictures', () async {
      final a = await fresh();
      final b = await looked();
      final (c, _) = await cut('Mimi');
      final (d, _) = await cut('Rex', withParts: true);
      final u = useCase();
      Future<double?> of(List<Drawing> pictures,
              {bool analyze = true, bool everyonePlays = false}) async =>
          u.estimate(
              await u.material(FromPictures([for (final p in pictures) p.id])),
              prompt: 'p',
              language: 'de',
              analyze: analyze,
              everyonePlays: everyonePlays);
      const scan = 0.004, parts = 0.006, writer = 0.012;
      expect(await of([a]), closeTo(scan + parts + writer, 1e-12));
      expect(await of([b]), closeTo(parts + writer, 1e-12),
          reason: 'looked at: no scan');
      expect(await of([c]), closeTo(parts + writer, 1e-12),
          reason: 'cut: only its actors\' parts');
      expect(await of([d]), closeTo(writer, 1e-12),
          reason: 'everything is there');
      expect(await of([a, b, c, d]), closeTo(scan + 3 * parts + writer, 1e-12));
      expect(await of([a, b, c, d], analyze: false), closeTo(writer, 1e-12),
          reason: 'without the AI only the writer sends');
      expect(await of([d], everyonePlays: true), closeTo(2 * writer, 1e-12),
          reason: 'the one repair is counted');
      chain.partsBound = null;
      expect(await of([c]), isNull, reason: 'unknown: the gate asks');
      expect(await of([d]), closeTo(writer, 1e-12));
      author.maxCost = null;
      expect(await of([d]), isNull);
    });

    test('a stage set: only the writer', () async {
      final (c, _) = await cut('Mimi', withParts: true);
      final u = useCase();
      final first = u.start(await u.material(FromPictures([c.id])),
          prompt: '', language: 'de');
      final done = await first.done as OneTapDone;
      final m = await u.material(FromStageSet(done.stageSet!.id));
      expect(await u.estimate(m, prompt: 'p', language: 'de'),
          closeTo(0.012, 1e-12));
    });
  });

  group('the run', () {
    test('a cut picture: nothing is cut again, its actors get their parts',
        () async {
      final (c, figures) = await cut('Mimi');
      final u = useCase();
      final run = u.start(await u.material(FromPictures([c.id])),
          prompt: 'Ein Tag im Garten', language: 'de');
      expect(rows(run.session).take(2), [
        (OneTapStep.looking, 0, OneTapState.alreadyThere),
        (OneTapStep.cutting, 0, OneTapState.alreadyThere),
      ]);
      final done = await run.done as OneTapDone;
      expect(chain.hints, isEmpty, reason: 'no scan, no cut');
      expect(chain.partsOnly, [c.id]);
      expect(chain.partsBudgets.single, closeTo(0.006, 1e-12));
      expect(await h.library.figures(drawing: c.id), hasLength(figures.length));
      expect(rows(run.session), [
        (OneTapStep.looking, 0, OneTapState.alreadyThere),
        (OneTapStep.cutting, 0, OneTapState.alreadyThere),
        (OneTapStep.parts, 0, OneTapState.done),
        (OneTapStep.stageSet, null, OneTapState.done),
        (OneTapStep.writing, null, OneTapState.done),
      ]);
      // Every row opens what it made or what was there.
      expect([
        for (final r in run.session.rows) r.made
      ], [
        refOf(c),
        refOf(c),
        refOf(c),
        ResourceRef(ResourceKind.stageSet, done.stageSet!.id.value),
        ResourceRef(ResourceKind.story, done.story.id.value),
      ]);
      expect(done.story.brief!.stageSets, [done.stageSet!.id]);
      expect(done.story.sources, [DrawingRef(c.id.value)]);
    });

    test('a cut picture with its parts, or without the AI: nothing runs',
        () async {
      final (d, _) = await cut('Rex', withParts: true);
      final (c, _) = await cut('Mimi');
      final u = useCase();
      final run = u.start(await u.material(FromPictures([d.id])),
          prompt: '', language: 'de');
      expect(await run.done, isA<OneTapDone>());
      expect(chain.hints, isEmpty);
      expect(chain.partsOnly, isEmpty);
      expect(run.session.rowOf(OneTapStep.parts, 0)!.state,
          OneTapState.alreadyThere);
      final local = u.start(await u.material(FromPictures([c.id])),
          prompt: '', language: 'de', analyze: false);
      expect(await local.done, isA<OneTapDone>());
      expect(chain.partsOnly, isEmpty, reason: 'no parts without the AI');
      expect(rows(local.session), [
        (OneTapStep.cutting, 0, OneTapState.alreadyThere),
        (OneTapStep.stageSet, null, OneTapState.done),
        (OneTapStep.writing, null, OneTapState.done),
      ]);
    });

    test('a picture the AI looked at: cut without a second look', () async {
      final b = await looked();
      final u = useCase();
      final run = u.start(await u.material(FromPictures([b.id])),
          prompt: '', language: 'de');
      expect(await run.done, isA<OneTapDone>());
      expect(chain.analysed, [false], reason: 'the chain ran without the look');
      expect(rows(run.session).take(3), [
        (OneTapStep.looking, 0, OneTapState.alreadyThere),
        (OneTapStep.cutting, 0, OneTapState.done),
        (OneTapStep.parts, 0, OneTapState.done),
      ]);
      expect(await h.library.figures(drawing: b.id), isNotEmpty);
    });

    test('a mix: each picture runs what it lacks; the parts budget is theirs',
        () async {
      final a = await fresh();
      final (c, _) = await cut('Mimi');
      final (d, _) = await cut('Rex', withParts: true);
      final u = useCase();
      final run = u.start(await u.material(FromPictures([a.id, c.id, d.id])),
          prompt: '', language: 'de');
      final done = await run.done as OneTapDone;
      expect(chain.analysed, [true]);
      expect(chain.partsOnly, [c.id]);
      // Two pictures' parts steps run: twice the bound, what the first leaves goes on.
      expect(
          chain.partsBudgets, [closeTo(0.012, 1e-12), closeTo(0.012, 1e-12)]);
      expect(rows(run.session).map((r) => r.$3), [
        OneTapState.done,
        OneTapState.done,
        OneTapState.done,
        OneTapState.alreadyThere,
        OneTapState.alreadyThere,
        OneTapState.done,
        OneTapState.alreadyThere,
        OneTapState.alreadyThere,
        OneTapState.alreadyThere,
        OneTapState.done,
        OneTapState.done,
      ]);
      expect(done.stageSet!.screens, hasLength(3));
      expect(done.story.sources, [
        for (final p in [a, c, d]) DrawingRef(p.id.value)
      ]);
    });

    test('a stage set: straight to the writing, no stage set is made',
        () async {
      final (c, figures) = await cut('Mimi', withParts: true);
      final u = useCase();
      final first = await u
          .start(await u.material(FromPictures([c.id])),
              prompt: '', language: 'de')
          .done as OneTapDone;
      final set = first.stageSet!;
      final sets = (await h.stageSets.stageSets()).length;
      author.requests.clear();

      final m = await u.material(FromStageSet(set.id));
      expect(m.pictures, isEmpty);
      expect(m.players.map((f) => f.id), [figures[0].id, figures[1].id],
          reason: 'its placed figures that can act or move');
      final run = u.start(m, prompt: 'Noch eine', language: 'de');
      expect(rows(run.session), [
        (OneTapStep.stageSet, null, OneTapState.alreadyThere),
        (OneTapStep.writing, null, OneTapState.running),
      ]);
      final done = await run.done as OneTapDone;
      expect(done.stageSet!.id, set.id);
      expect((await h.stageSets.stageSets()).length, sets);
      expect(chain.hints, isEmpty);
      expect(chain.partsOnly, isEmpty);
      expect(done.story.brief!.stageSets, [set.id]);
      expect(done.story.brief!.prompt, 'Noch eine');
      expect(run.session.rows.last.made,
          ResourceRef(ResourceKind.story, done.story.id.value));
    });

    test('"Everyone plays" and who is left out go into the brief', () async {
      final (c, figures) = await cut('Mimi', withParts: true);
      final u = useCase();
      final run = u.start(await u.material(FromPictures([c.id])),
          prompt: '',
          language: 'de',
          everyonePlays: true,
          leftOut: {figures[1].id});
      final done = await run.done as OneTapDone;
      expect(done.story.brief!.everyonePlays, isTrue);
      expect(done.story.brief!.leftOut, [FigureRef(figures[1].id.value)]);
      final plain = await u
          .start(await u.material(FromPictures([c.id])),
              prompt: '', language: 'de')
          .done as OneTapDone;
      expect(plain.story.brief!.everyonePlays, isFalse);
      expect(plain.story.brief!.leftOut, isEmpty);
    });

    test('stop while the parts of a cut picture are found', () async {
      final (c, _) = await cut('Mimi');
      final (d, _) = await cut('Rex');
      final u = useCase();
      final run = u.start(await u.material(FromPictures([c.id, d.id])),
          prompt: '', language: 'de');
      run.updates.listen((s) {
        if (s.rowOf(OneTapStep.parts, 0)?.state == OneTapState.running) {
          scheduleMicrotask(run.stop);
        }
      });
      expect(await run.done, isA<OneTapStopped>());
      expect(chain.partsOnly, [c.id]);
      expect(rows(run.session).map((r) => r.$3), [
        OneTapState.alreadyThere,
        OneTapState.alreadyThere,
        isNot(OneTapState.waiting),
        OneTapState.alreadyThere,
        OneTapState.alreadyThere,
        OneTapState.stopped,
        OneTapState.stopped,
        OneTapState.stopped,
      ]);
      expect(await h.stories.stories(), isEmpty);
    });

    test('stop before the writing of a stage set start keeps the stage set',
        () async {
      final (c, _) = await cut('Mimi', withParts: true);
      final u = useCase();
      final first = await u
          .start(await u.material(FromPictures([c.id])),
              prompt: '', language: 'de')
          .done as OneTapDone;
      author.hold();
      final run = u.start(await u.material(FromStageSet(first.stageSet!.id)),
          prompt: '', language: 'de');
      await pumpEventQueue();
      run.stop();
      final end = await run.done as OneTapStopped;
      expect(end.stageSet!.id, first.stageSet!.id);
      expect(run.session.rows.first.state, OneTapState.alreadyThere);
      author.release();
    });

    test('a failed write of a stage set start: the stage set stays', () async {
      final (c, _) = await cut('Mimi', withParts: true);
      final u = useCase();
      final first = await u
          .start(await u.material(FromPictures([c.id])),
              prompt: '', language: 'de')
          .done as OneTapDone;
      author.failNext = const AuthorAiFailed(AuthorAiProblem.offline);
      final run = u.start(await u.material(FromStageSet(first.stageSet!.id)),
          prompt: '', language: 'de');
      final end = await run.done as OneTapWriteFailed;
      expect(end.failure, OneTapWriteFailure.author);
      expect(end.stageSet!.id, first.stageSet!.id);
      expect(rows(run.session), [
        (OneTapStep.stageSet, null, OneTapState.alreadyThere),
        (OneTapStep.writing, null, OneTapState.failed),
      ]);
    });
  });
}
