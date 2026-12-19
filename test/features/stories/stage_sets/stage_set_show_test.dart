// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_preview.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_show.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

PlacedFigure fig(String id, StageRole role,
        {bool? makesSounds,
        double x = 0.5,
        double scale = 1.0,
        String? name}) =>
    PlacedFigure(
      id: PlacedFigureId(id),
      figure: FigureRef('lib-$id'),
      x: x,
      y: 0.8,
      scale: scale,
      role: role,
      makesSounds: makesSounds ?? role == StageRole.actor,
      name: name ?? id,
    );

StageScreen screenOf(List<PlacedFigure> figures,
        {ScreenBase base = const PaperScreenBase()}) =>
    StageScreen(id: const ScreenId('sc'), base: base, figures: figures);

StageSet setOf(StageScreen screen) => StageSet(
      id: const StageSetId('set'),
      screens: [screen],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

final ShowTexts texts = (
  opening: 'Curtain up',
  hello: (name) => 'Hello, I am $name',
  helloUnnamed: 'Hello',
  ending: 'The end',
  unnamed: 'Someone',
);

const onwards = 'On we go';

class FakePainter implements FlatPainter {
  final recipes = <FlatRecipe>[];

  /// What the library holds for the figures (changed by a test to re-cut a figure).
  String library = 'v1';

  @override
  Future<String> stamp(FlatRecipe recipe) async => library;

  @override
  Future<Uint8List> paint(FlatRecipe recipe) async {
    recipes.add(recipe);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return Uint8List.fromList([0xFF, 0xD8, 0xFF, recipes.length]);
  }
}

void main() {
  group('flat recipe', () {
    test('holds the base and only the fixed silent figures', () {
      final screen = screenOf([
        fig('tree', StageRole.fixed),
        fig('castle', StageRole.fixed, makesSounds: true),
        fig('ball', StageRole.movable),
        fig('dragon', StageRole.actor),
      ]);
      expect(
          [for (final f in screenRecipe(screen).figures) f.id.value], ['tree']);
    });

    test('its key is stable across names, tags and roles of live figures', () {
      final tree = fig('tree', StageRole.fixed);
      final dragon = fig('dragon', StageRole.actor);
      final key = recipeJson(screenRecipe(screenOf([tree, dragon])));
      expect(
          recipeJson(screenRecipe(screenOf([
            tree.withChanges(name: 'Oak', description: 'Big', tags: ['t']),
            dragon.withRole(StageRole.movable),
          ]))),
          key);
      expect(recipeJson(screenRecipe(screenOf([tree.withChanges(x: 0.6)]))),
          isNot(key));
      expect(
          recipeJson(screenRecipe(screenOf([tree],
              base: const PlateScreenBase(FigureRef('plate'))))),
          isNot(recipeJson(screenRecipe(screenOf([tree])))));
      // Canonical: sorted keys.
      expect(key, startsWith('{"base":{"fill":{"argb":'));
    });
  });

  group('StageSetFlats', () {
    late Directory temp;
    late DriftStageSetLibrary library;

    setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('flats_test');
      library = DriftStageSetLibrary(StoriesDatabase(NativeDatabase.memory()),
          () async => Directory('${temp.path}/stories'));
    });

    tearDown(() async {
      await library.close();
      await temp.delete(recursive: true);
    });

    test('paints once, stores and reuses the flat while the recipe holds',
        () async {
      final painter = FakePainter();
      final flats = StageSetFlats(library, painter);
      final screen = screenOf([fig('tree', StageRole.fixed)]);
      final set = await library.save(setOf(screen));
      final [a, b] = await Future.wait<FlatId?>(
          [flats.flatOf(set.id, screen), flats.flatOf(set.id, screen)]);
      expect(a, isNotNull);
      expect(a, b);
      expect(painter.recipes, hasLength(1));
      expect(await flats.flatOf(set.id, screen), a);
      expect(painter.recipes, hasLength(1));
      final moved = screen
          .withChanges(figures: [screen.figures.single.withChanges(x: 0.1)]);
      expect(await flats.flatOf(set.id, moved), isNot(a));
      expect(painter.recipes, hasLength(2));
      expect(await flats.flatOf(const StageSetId('gone'), screen), isNull);
      // A figure re-cut, deleted or a plate refreshed in the library: painted again.
      final painted = painter.recipes.length;
      painter.library = 'v2';
      final recut = await flats.flatOf(set.id, moved);
      expect(recut, isNot(a));
      expect(painter.recipes, hasLength(painted + 1));
      expect(await flats.flatOf(set.id, moved), recut);
      expect(painter.recipes, hasLength(painted + 1));
    });

    test('a plate tile has its own flat in slot tile-0; a paper tile none',
        () async {
      final painter = FakePainter();
      final flats = StageSetFlats(library, painter);
      final first = screenOf([fig('tree', StageRole.fixed)]);
      final second = StageScreen(
          id: const ScreenId('sc2'),
          base: const PaperScreenBase(),
          figures: [fig('bush', StageRole.fixed)],
          way: ScreenWay(
              toward: ScreenDirection.right,
              loop: const [PlateScreenBase(FigureRef('woods'))],
              loopScreens: 3));
      final paperWay = StageScreen(
          id: const ScreenId('sc3'),
          base: const PaperScreenBase(),
          way: ScreenWay(
              toward: ScreenDirection.left,
              loop: const [PaperScreenBase()],
              loopScreens: 1));
      final set = await library.save(StageSet(
          id: const StageSetId('wide'),
          screens: [first, second, paperWay],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026)));
      expect(await flats.tileFlatOf(set.id, first), isNull);
      expect(await flats.tileFlatOf(set.id, paperWay), isNull);
      final tile = await flats.tileFlatOf(set.id, second);
      expect(tile, isNotNull);
      final recipe = painter.recipes.single;
      expect((recipe.base as PlateScreenBase).plate.id, 'woods');
      expect(recipe.figures, isEmpty, reason: 'a tile has no figures');
      // Stored apart from the screen's own flat, and reused.
      final own = await flats.flatOf(set.id, second);
      expect(own, isNot(tile));
      expect(await flats.tileFlatOf(set.id, second), tile);
      expect(painter.recipes, hasLength(2));
      expect(await flats.previewTile(second), isNotNull);
      expect(await flats.previewTile(paperWay), isNull);
      expect(painter.recipes, hasLength(3));
    });

    test('a preview flat paints the overflow too, without storing', () async {
      final painter = FakePainter();
      final screen = screenOf([
        fig('tree', StageRole.fixed),
        fig('a', StageRole.actor),
        fig('b', StageRole.actor),
      ]);
      await StageSetFlats(library, painter)
          .previewFlat(screen, [screen.figures.last]);
      expect([for (final f in painter.recipes.single.figures) f.id.value],
          ['tree', 'b']);
    });
  });

  group('stage set show', () {
    test('casts actors, then fixed that make sounds, then movable', () {
      final screen = screenOf([
        fig('ball', StageRole.movable),
        fig('castle', StageRole.fixed, makesSounds: true),
        fig('tree', StageRole.fixed),
        fig('knight', StageRole.actor),
        fig('dragon', StageRole.actor, makesSounds: false),
      ]);
      final StageSetCasting(:cast, :overflow) = stageSetCasting(setOf(screen));
      expect([for (final f in cast) f.id.value],
          ['knight', 'dragon', 'castle', 'ball']);
      expect(overflow, isEmpty);
    });

    test('caps the cast at six with the extras; the rest overflow', () {
      final screen = screenOf([
        for (var i = 0; i < 8; i++) fig('a$i', StageRole.actor),
      ]);
      final set = setOf(screen);
      final full = stageSetCasting(set);
      expect(full.cast, hasLength(6));
      expect([for (final f in full.overflow) f.id.value], ['a6', 'a7']);
      expect([for (final f in full.stillOn(screen)) f.id.value], ['a6', 'a7']);
      final withExtras = stageSetCasting(set, extras: 1);
      expect(withExtras.cast, hasLength(5));
      expect(withExtras.overflow, hasLength(3));
      final missing = stageSetCasting(set,
          available: (f) => f.id != 'lib-a0' && f.id != 'lib-a1');
      expect([for (final f in missing.cast) f.id.value],
          ['a2', 'a3', 'a4', 'a5', 'a6', 'a7']);
    });

    test(
        'a fixed figure only speaks; the others greet and exit, nobody bounces',
        () {
      final castle = fig('castle', StageRole.fixed,
          makesSounds: true, x: 0.2, scale: 2.0, name: 'Castle');
      final ball = fig('ball', StageRole.movable);
      final knight = fig('knight', StageRole.actor, name: 'Knight');
      final screen = screenOf([castle, ball, knight]);
      final set = setOf(screen);
      final script = buildStageSetShow(set,
          casting: stageSetCasting(set, extras: 1),
          flats: {screen.id: const DrawingRef('flat')},
          extras: const [ShowFigure(figure: FigureRef('extra'), name: 'Cat')],
          texts: texts,
          onwards: onwards);
      expect(validateScript(script), isA<ValidScript>());
      final scene = script.scenes.single;
      expect((scene.backdrop as ImageBackdrop).drawing.id, 'flat');
      // Order: knight, castle, ball, then the extra.
      expect([for (final c in script.cast) c.name],
          ['Knight', 'Castle', 'ball', 'Cat']);
      final castleRole = script.cast[1].id;
      expect([for (final p in scene.onStage) p.role],
          [for (final c in script.cast.take(3)) c.id]);
      expect((scene.onStage[1].at.x, scene.onStage[1].at.y), (0.2, 0.8));
      List<TimelineStep> flat(List<TimelineStep> steps) => [
            for (final s in steps)
              if (s is TogetherStep) ...flat(s.steps) else s,
          ];
      final steps = flat(scene.timeline);
      final castleSteps = [
        for (final s in steps)
          if (_roleOf(s) == castleRole) s,
      ];
      // In place at its size (ADR-0022: the placement's scale), then its line; no wiggle,
      // bounce or exit.
      expect(scene.onStage[1].scale, 2.0);
      expect(castleSteps.map((s) => s.runtimeType).toList(), [SayStep]);
      expect((castleSteps.last as SayStep).text, 'Hello, I am Castle');
      final ballRole = script.cast[2].id;
      expect(
          steps
              .where((s) => _roleOf(s) == ballRole)
              .map((s) => s.runtimeType)
              .toList(),
          [WiggleStep, ExitStep]);
    });

    test('without a flat image the scene is paper', () {
      final screen = screenOf([]);
      final set = setOf(screen);
      final script = buildStageSetShow(set,
          casting: stageSetCasting(set),
          flats: const {},
          texts: texts,
          onwards: onwards);
      expect(script.scenes.single.backdrop, isA<CanvasBackdrop>());
      expect(validateScript(script), isA<ValidScript>());
    });
  });

  group('play-through of a path of screens', () {
    test('screen k is scene k: the curtain, then a pan along each way', () {
      const ways = [
        null,
        ScreenDirection.right,
        ScreenDirection.right,
        ScreenDirection.left,
        ScreenDirection.right,
        ScreenDirection.left,
      ];
      for (var n = 2; n <= 6; n++) {
        final set = wideSet([
          for (var k = 0; k < n; k++)
            wideScreen('s$k', [fig('a${k % 4}', StageRole.actor)],
                toward: ways[k]),
        ]);
        final script = playThrough(set);
        expect(validateScript(script), isA<ValidScript>(), reason: '$n');
        expect(script.scenes, hasLength(n));
        expect(script.scenes.first.transition, isA<Curtain>());
        for (var k = 1; k < n; k++) {
          final pan = script.scenes[k].transition as Pan;
          expect(pan.toward.name, ways[k]!.name);
        }
        expect([
          for (final s in script.scenes)
            (s.backdrop as ImageBackdrop).drawing.id
        ], [
          for (var k = 0; k < n; k++) 'flat-s$k'
        ]);
        // Each scene has its own figure in place; each later one starts with "On we go".
        for (var k = 0; k < n; k++) {
          final scene = script.scenes[k];
          expect(scene.onStage.single.role, script.cast[k % 4].id);
          final first = flatSteps(scene.timeline)
              .whereType<SayStep>()
              .firstWhere((s) => s.speaker is Narrator);
          expect(first.text, k == 0 ? texts.opening : onwards);
        }
      }
    });

    test('a way with a repeating tile opens its scene with a travel', () {
      final set = wideSet([
        wideScreen('s0', const []),
        wideScreen('s1', const [],
            toward: ScreenDirection.right,
            tile: const PlateScreenBase(FigureRef('woods')),
            loopScreens: 3),
        wideScreen('s2', const [],
            toward: ScreenDirection.left,
            tile: const PaperScreenBase(Fill.paper),
            loopScreens: 1),
        wideScreen('s3', const [], toward: ScreenDirection.right),
      ]);
      final script = playThrough(set);
      expect(validateScript(script), isA<ValidScript>());
      expect(script.scenes[0].travel, isNull);
      final woods = script.scenes[1].travel!;
      expect((woods.tile as ImageBackdrop).drawing.id, 'tile-s1');
      expect((woods.screens, woods.toward), (3, StageDirection.right));
      expect(woods.duration, const Duration(seconds: 9));
      final paper = script.scenes[2].travel!;
      expect(paper.tile, isA<CanvasBackdrop>(),
          reason: 'a paper tile is a fill');
      expect((paper.screens, paper.toward), (1, StageDirection.left));
      expect(script.scenes[3].travel, isNull);
      // A plate tile without an image plays on paper.
      final noTiles = buildStageSetShow(set,
          casting: stageSetCasting(set),
          flats: const {},
          texts: texts,
          onwards: onwards);
      expect(noTiles.scenes[1].travel!.tile, isA<CanvasBackdrop>());
    });

    test('the same figure on two screens is one cast member that glides', () {
      final set = wideSet([
        wideScreen('s0', [
          fig('knight', StageRole.actor, x: 0.2, name: 'Knight'),
          fig('tree', StageRole.fixed),
        ]),
        wideScreen('s1', [fig('knight', StageRole.actor, x: 0.7)],
            toward: ScreenDirection.right),
        wideScreen('s2', [fig('dragon', StageRole.actor, name: 'Dragon')],
            toward: ScreenDirection.right),
      ]);
      final script = playThrough(set);
      expect(validateScript(script), isA<ValidScript>());
      expect([for (final c in script.cast) c.name], ['Knight', 'Dragon']);
      final knight = script.cast.first.id;
      expect([for (final p in script.scenes[0].onStage) (p.role, p.at.x)],
          [(knight, 0.2)]);
      expect([for (final p in script.scenes[1].onStage) (p.role, p.at.x)],
          [(knight, 0.7)]);
      expect(script.scenes[2].onStage.single.role, script.cast[1].id);
      // Hello once, at its first appearance; it exits only at the end of the scene it is in.
      final hellos = [
        for (final scene in script.scenes)
          [
            for (final s in flatSteps(scene.timeline))
              if (s case SayStep(speaker: RoleSpeaker(:final role)))
                if (role == knight) s
          ].length,
      ];
      expect(hellos, [1, 0, 0]);
      expect(
          flatSteps(script.scenes[1].timeline).whereType<ExitStep>(), isEmpty);
      expect(
          flatSteps(script.scenes[2].timeline)
              .whereType<ExitStep>()
              .map((s) => s.role),
          [script.cast[1].id]);
    });

    test(
        'a figure fixed on one screen stays put there, though it moves elsewhere',
        () {
      final set = wideSet([
        wideScreen('s0', [fig('owl', StageRole.actor)]),
        wideScreen('s1', [fig('owl', StageRole.fixed, makesSounds: true)],
            toward: ScreenDirection.right),
      ]);
      final script = playThrough(set);
      expect(script.cast, hasLength(1));
      final owl = script.cast.single.id;
      expect(script.scenes[1].onStage.single.role, owl);
      final later = flatSteps(script.scenes[1].timeline);
      expect(later.whereType<BounceStep>(), isEmpty);
      expect(later.whereType<ExitStep>(), isEmpty);
      expect(flatSteps(script.scenes[0].timeline).whereType<BounceStep>(),
          isEmpty);
      expect(validateScript(script), isA<ValidScript>());
    });

    test('a fixed silent placement is painted even if live elsewhere', () {
      final set = wideSet([
        wideScreen('s0', [fig('tree', StageRole.movable)]),
        wideScreen('s1', [fig('tree', StageRole.fixed)],
            toward: ScreenDirection.left),
      ]);
      final casting = stageSetCasting(set);
      expect(casting.cast, hasLength(1));
      final script = playThrough(set);
      expect(script.scenes[1].onStage, isEmpty);
      expect(screenRecipe(set.screens[1]).figures.single.id.value, 'tree');
      expect(validateScript(script), isA<ValidScript>());
    });

    test('two of a figure on one screen are two roles; each glides on', () {
      final set = wideSet([
        wideScreen('s0', [
          fig('cat', StageRole.actor, x: 0.2),
          PlacedFigure(
              id: const PlacedFigureId('cat2'),
              figure: const FigureRef('lib-cat'),
              x: 0.8,
              y: 0.8,
              role: StageRole.actor,
              makesSounds: true),
        ]),
        wideScreen('s1', [fig('cat', StageRole.actor, x: 0.5)],
            toward: ScreenDirection.right),
      ]);
      final script = playThrough(set);
      expect(script.cast, hasLength(2));
      expect(script.scenes[1].onStage.single.role, script.cast.first.id);
      expect(validateScript(script), isA<ValidScript>());
    });

    test('the cast cap counts distinct live figures over all screens', () {
      final set = wideSet([
        wideScreen('s0', [
          fig('a', StageRole.actor),
          fig('b', StageRole.actor),
          fig('e', StageRole.actor),
          fig('m', StageRole.movable),
        ]),
        wideScreen(
            's1',
            [
              fig('a', StageRole.actor),
              fig('c', StageRole.actor),
              fig('f', StageRole.actor),
              fig('d', StageRole.actor),
            ],
            toward: ScreenDirection.right),
      ]);
      final casting = stageSetCasting(set);
      expect(casting.roles, 7);
      // Actors first (by first appearance), then the movable one.
      expect([for (final f in casting.cast) f.id.value],
          ['a', 'b', 'e', 'c', 'f', 'd']);
      expect([for (final f in casting.overflow) f.id.value], ['m']);
      expect(
          [for (final f in casting.stillOn(set.screens[0])) f.id.value], ['m']);
      expect(casting.stillOn(set.screens[1]), isEmpty);
      final withExtra = stageSetCasting(set, extras: 1);
      expect([for (final f in withExtra.stillOn(set.screens[1])) f.id.value],
          ['d']);
      expect(validateScript(playThrough(set)), isA<ValidScript>());
    });

    test('extras enter on the first screen and go along', () {
      final set = wideSet([
        wideScreen('s0', [fig('a', StageRole.actor)]),
        wideScreen('s1', const [], toward: ScreenDirection.right),
      ]);
      final script = playThrough(set,
          extras: const [ShowFigure(figure: FigureRef('cat'), name: 'Cat')]);
      expect(validateScript(script), isA<ValidScript>());
      final cat = script.cast.last.id;
      expect(
          flatSteps(script.scenes[0].timeline)
              .whereType<EnterStep>()
              .map((s) => s.role),
          [cat]);
      expect([for (final p in script.scenes[1].onStage) p.role], [cat]);
      expect(
          flatSteps(script.scenes[1].timeline)
              .whereType<ExitStep>()
              .map((s) => s.role),
          [cat]);
    });

    test('extras that entered on the first screen travel into the second', () {
      final set = wideSet([
        wideScreen('s0', [fig('a', StageRole.actor)]),
        wideScreen('s1', [fig('a', StageRole.actor)],
            toward: ScreenDirection.right,
            tile: const PaperScreenBase(),
            loopScreens: 2),
      ]);
      final script = playThrough(set,
          extras: const [ShowFigure(figure: FigureRef('cat'), name: 'Cat')]);
      expect(validateScript(script), isA<ValidScript>());
      expect(script.scenes[1].travel!.travellers,
          [script.cast.first.id, script.cast.last.id]);
    });

    test('a long show: later greetings wiggle, then the travels shorten', () {
      // 20 words in the 40 code points a name may have.
      final long = List.filled(20, 'a').join(' ');
      ShowTexts longTexts() => (
            opening: texts.opening,
            hello: (name) => 'Hello, I am $name',
            helloUnnamed: texts.helloUnnamed,
            ending: texts.ending,
            unnamed: texts.unnamed,
          );
      // Greetings on later screens only: they turn into wiggles.
      final later = wideSet([
        wideScreen('s0', const []),
        for (var k = 1; k < 5; k++)
          wideScreen('s$k', [fig('a$k', StageRole.actor, name: long)],
              toward: ScreenDirection.right,
              tile: const PaperScreenBase(),
              loopScreens: 3),
      ]);
      final laterScript = playThrough(later, withTexts: longTexts());
      expect(validateScript(laterScript), isA<ValidScript>());
      for (final scene in laterScript.scenes.skip(1)) {
        expect(scene.travel!.duration, const Duration(seconds: 9),
            reason: 'the travels keep their length');
      }
      expect(
          flatSteps(
                  laterScript.scenes.skip(1).expand((s) => s.timeline).toList())
              .whereType<SayStep>()
              .where((s) => s.speaker is RoleSpeaker),
          isEmpty);
      expect(
          flatSteps(
                  laterScript.scenes.skip(1).expand((s) => s.timeline).toList())
              .whereType<WiggleStep>(),
          hasLength(4));

      // Six screens with the longest tiles and four long greetings at the start: the travels
      // shorten to fit.
      final widest = wideSet([
        wideScreen('s0', [
          for (var i = 0; i < 4; i++) fig('a$i', StageRole.actor, name: long),
        ]),
        for (var k = 1; k < 6; k++)
          wideScreen('s$k', [fig('a0', StageRole.actor)],
              toward: k.isEven ? ScreenDirection.left : ScreenDirection.right,
              tile: const PaperScreenBase(),
              loopScreens: StageSetLimits.maxLoopScreens),
      ]);
      final script = playThrough(widest, withTexts: longTexts());
      final result = validateScript(script);
      expect(result, isA<ValidScript>());
      expect((result as ValidScript).estimatedLength,
          lessThanOrEqualTo(ScriptLimits.maxLength));
      for (final scene in script.scenes.skip(1)) {
        expect(scene.travel!.duration, lessThan(const Duration(seconds: 24)));
        expect(scene.travel!.screens, StageSetLimits.maxLoopScreens);
      }
      // The first screen's greetings stay.
      expect(
          flatSteps(script.scenes.first.timeline)
              .whereType<SayStep>()
              .where((s) => s.speaker is RoleSpeaker),
          hasLength(4));
    });

    test('every built script validates', () {
      for (var n = 1; n <= StageSetLimits.maxScreens; n++) {
        for (final tile in [null, const PaperScreenBase()]) {
          for (final extras in [0, 1, 2]) {
            final set = wideSet([
              for (var k = 0; k < n; k++)
                wideScreen(
                    's$k',
                    [
                      fig('a${k % 3}', StageRole.actor, scale: 1.5),
                      fig('m$k', StageRole.movable, scale: 0.5),
                      fig('t$k', StageRole.fixed, makesSounds: k.isEven),
                      fig('p$k', StageRole.fixed),
                    ],
                    toward: k == 0
                        ? null
                        : k.isEven
                            ? ScreenDirection.left
                            : ScreenDirection.right,
                    tile: tile,
                    loopScreens: k + 2),
            ]);
            final script = playThrough(set, extras: [
              for (var j = 0; j < extras; j++)
                ShowFigure(figure: FigureRef('x$j'), speaks: j.isEven),
            ]);
            expect(validateScript(script), isA<ValidScript>(),
                reason: '$n screens, tile $tile, $extras extras');
          }
        }
      }
    });

    test('ways go up and down too; a loop has one tile', () {
      expect(stageDirection(ScreenDirection.up), StageDirection.up);
      expect(stageDirection(ScreenDirection.down), StageDirection.down);
      final set = wideSet([
        wideScreen('s0', [fig('a', StageRole.actor)]),
        wideScreen('s1', [fig('a', StageRole.actor), fig('b', StageRole.actor)],
            toward: ScreenDirection.up,
            tile: const PaperScreenBase(),
            loopScreens: 2),
        wideScreen('s2', const [], toward: ScreenDirection.down),
      ]);
      final script = playThrough(set);
      expect(validateScript(script), isA<ValidScript>());
      final up = script.scenes[1];
      expect((up.transition as Pan).toward, StageDirection.up);
      expect(up.travel!.toward, StageDirection.up);
      // The figure from the screen before travels along; the new one arrives with the screen.
      expect(up.travel!.travellers, [script.cast[0].id]);
      expect((script.scenes[2].transition as Pan).toward, StageDirection.down);
      expect(
          () => ScreenWay(
              toward: ScreenDirection.right,
              loop: const [PaperScreenBase(), PaperScreenBase()],
              loopScreens: 1),
          throwsArgumentError);
    });
  });
}

/// The screen [id] reached by a way [toward] (none for the first), optionally over a [tile].
StageScreen wideScreen(String id, List<PlacedFigure> figures,
        {ScreenDirection? toward,
        ScreenBase? tile,
        int loopScreens = 2,
        ScreenBase base = const PaperScreenBase()}) =>
    StageScreen(
      id: ScreenId(id),
      base: base,
      figures: figures,
      way: toward == null
          ? null
          : ScreenWay(
              toward: toward,
              loop: [if (tile != null) tile],
              loopScreens: tile == null ? 0 : loopScreens),
    );

StageSet wideSet(List<StageScreen> screens) => StageSet(
      id: const StageSetId('wide'),
      screens: screens,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

/// The play-through of [set] with its flats named `flat-<screen>` and tiles `tile-<screen>`.
StoryScript playThrough(StageSet set,
        {List<ShowFigure> extras = const [], ShowTexts? withTexts}) =>
    buildStageSetShow(set,
        casting: stageSetCasting(set, extras: extras.length),
        flats: {
          for (final s in set.screens) s.id: DrawingRef('flat-${s.id.value}')
        },
        tiles: {
          for (final s in set.screens) s.id: DrawingRef('tile-${s.id.value}')
        },
        extras: extras,
        texts: withTexts ?? texts,
        onwards: onwards);

List<TimelineStep> flatSteps(List<TimelineStep> steps) => [
      for (final s in steps)
        if (s is TogetherStep) ...flatSteps(s.steps) else s,
    ];

RoleId? _roleOf(TimelineStep step) => switch (step) {
      SayStep(speaker: RoleSpeaker(:final role)) => role,
      ScaleStep(:final role) => role,
      WiggleStep(:final role) => role,
      BounceStep(:final role) => role,
      ExitStep(:final role) => role,
      EnterStep(:final role) => role,
      _ => null,
    };
