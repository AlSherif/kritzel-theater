// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

PlacedFigure fig(String id, StageRole role,
        {bool? makesSounds,
        double x = 0.5,
        double y = 0.8,
        double scale = 1.0,
        String? name}) =>
    PlacedFigure(
      id: PlacedFigureId(id),
      figure: FigureRef('lib-$id'),
      x: x,
      y: y,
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

class FakePainter implements FlatPainter {
  final recipes = <FlatRecipe>[];

  /// What the library holds for the figures (changed by a test to re-cut a figure).
  String library = 'v1';

  @override
  Future<String> stamp(FlatRecipe recipe) async => library;

  @override
  Future<PictureArea?> pictureArea(FlatRecipe recipe) async =>
      recipe.base is PlateScreenBase
          ? (left: 0.25, top: 0.0, right: 0.75, bottom: 1.0)
          : null;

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
}
