// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/domain/stage_preview.dart';
import 'package:kritzel_theater/features/stories/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/domain/stage_set_library.dart';
import 'package:kritzel_theater/features/stories/domain/stage_set_show.dart';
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
      final (:cast, :overflow) = stageSetCast(screen);
      expect([for (final f in cast) f.id.value],
          ['knight', 'dragon', 'castle', 'ball']);
      expect(overflow, isEmpty);
    });

    test('caps the cast at four with the extras; the rest overflow', () {
      final screen = screenOf([
        for (var i = 0; i < 6; i++) fig('a$i', StageRole.actor),
      ]);
      final full = stageSetCast(screen);
      expect(full.cast, hasLength(4));
      expect([for (final f in full.overflow) f.id.value], ['a4', 'a5']);
      final withExtras = stageSetCast(screen, extras: 1);
      expect(withExtras.cast, hasLength(3));
      expect(withExtras.overflow, hasLength(3));
      final missing = stageSetCast(screen,
          available: (f) => f.id != 'lib-a0' && f.id != 'lib-a1');
      expect(
          [for (final f in missing.cast) f.id.value], ['a2', 'a3', 'a4', 'a5']);
    });

    test('a fixed figure only speaks; the others greet, bounce and exit', () {
      final castle = fig('castle', StageRole.fixed,
          makesSounds: true, x: 0.2, scale: 2.0, name: 'Castle');
      final ball = fig('ball', StageRole.movable);
      final knight = fig('knight', StageRole.actor, name: 'Knight');
      final screen = screenOf([castle, ball, knight]);
      final set = setOf(screen);
      final (:cast, overflow: _) = stageSetCast(screen);
      final script = buildStageSetShow(set,
          flats: {screen.id: const DrawingRef('flat')},
          cast: cast,
          extras: const [ShowFigure(figure: FigureRef('extra'), name: 'Cat')],
          texts: texts);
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
      // A size change at the start and its line; no wiggle, bounce or exit.
      expect(
          castleSteps.map((s) => s.runtimeType).toList(), [ScaleStep, SayStep]);
      expect((castleSteps.last as SayStep).text, 'Hello, I am Castle');
      final ballRole = script.cast[2].id;
      expect(
          steps
              .where((s) => _roleOf(s) == ballRole)
              .map((s) => s.runtimeType)
              .toList(),
          [WiggleStep, BounceStep, ExitStep]);
    });

    test('without a flat image the scene is paper', () {
      final screen = screenOf([]);
      final script = buildStageSetShow(setOf(screen),
          flats: const {}, cast: const [], texts: texts);
      expect(script.scenes.single.backdrop, isA<CanvasBackdrop>());
      expect(validateScript(script), isA<ValidScript>());
    });
  });
}

RoleId? _roleOf(TimelineStep step) => switch (step) {
      SayStep(speaker: RoleSpeaker(:final role)) => role,
      ScaleStep(:final role) => role,
      WiggleStep(:final role) => role,
      BounceStep(:final role) => role,
      ExitStep(:final role) => role,
      EnterStep(:final role) => role,
      _ => null,
    };
