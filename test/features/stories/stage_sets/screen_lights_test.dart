// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags, SkyKind;
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_catalog.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/screen_lights.dart'
    show cloudFigures, lightFigures, screenClouds, screenLights;
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_library.dart'
    show FlatSlot;
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'stage_set_flats_test.dart' show FakePainter, fig, screenOf, setOf;

/// Light words and sky kinds by figure id, changed by a test (the family removes a light word).
class FakeLookup implements LightLookup {
  final words = <String, LightTags>{};
  final plates = <String, List<PlateScreenLight>>{};
  final skies = <String, SkyKind>{};
  final plateClouds_ = <String, List<PlateScreenCloud>>{};

  @override
  Future<SkyKind?> figureSky(FigureRef figure) async => skies[figure.id];

  @override
  Future<List<PlateScreenCloud>> plateClouds(FigureRef plate) async =>
      plateClouds_[plate.id] ?? const [];

  @override
  Future<LightTags?> figureLight(FigureRef figure) async => words[figure.id];

  @override
  Future<List<PlateScreenLight>> plateLights(FigureRef plate) async =>
      plates[plate.id] ?? const [];
}

void main() {
  group('flat recipe with light figures (plan lights-and-toolkit)', () {
    test('leaves the light figures out, and its key changes', () {
      final screen =
          screenOf([fig('tree', StageRole.fixed), fig('sun', StageRole.fixed)]);
      final all = screenRecipe(screen);
      final lit = screenRecipe(screen, lights: {const FigureRef('lib-sun')});
      expect([for (final f in lit.figures) f.id.value], ['tree']);
      expect(recipeJson(lit), isNot(recipeJson(all)));
    });

    test('lightFigures and screenLights read the fixed silent light figures',
        () async {
      final lookup = FakeLookup()
        ..words['lib-sun'] = LightTags('sun')
        ..words['lib-dragon'] = LightTags('fire')
        ..plates['plate'] = [
          PlateScreenLight(
              left: 0.1,
              top: 0.1,
              right: 0.2,
              bottom: 0.2,
              light: LightTags('lamp', glow: const ['optional']))
        ];
      final screen = screenOf([
        fig('tree', StageRole.fixed),
        fig('sun', StageRole.fixed, x: 0.8, scale: 0.6),
        // A live figure is a role: the stage lights it through its own image.
        fig('dragon', StageRole.actor),
      ], base: const PlateScreenBase(FigureRef('plate')));
      expect(await lightFigures(screen, lookup), {const FigureRef('lib-sun')});
      final lights = await screenLights(screen, lookup);
      expect(lights, hasLength(2));
      final plate = lights.first as PlateScreenLight;
      expect((plate.light.kind, plate.left), ('lamp', 0.1));
      expect(plate.light.glow, ['optional']);
      final sun = lights.last as PlacedScreenLight;
      expect((sun.figure, sun.light.kind, sun.x, sun.y, sun.scale, sun.facing),
          (const FigureRef('lib-sun'), 'sun', 0.8, 0.8, 0.6, Facing.right));
    });
  });

  group('drawn clouds (plan drawn-clouds)', () {
    test('the flat recipe leaves the cloud figures out, and its key changes',
        () {
      final screen = screenOf(
          [fig('tree', StageRole.fixed), fig('cloud', StageRole.fixed)]);
      final all = screenRecipe(screen);
      final clouded =
          screenRecipe(screen, clouds: {const FigureRef('lib-cloud')});
      expect([for (final f in clouded.figures) f.id.value], ['tree']);
      expect(recipeJson(clouded), isNot(recipeJson(all)));
    });

    test(
        'cloudFigures and screenClouds read the fixed silent cloud figures and '
        'the plate\'s clouds', () async {
      final lookup = FakeLookup()
        ..skies['lib-cloud'] = SkyKind.cloud
        ..skies['lib-raincloud'] = SkyKind.cloud
        // A cloud with a light word (a glowing cloud) plays as a light layer.
        ..skies['lib-glow'] = SkyKind.cloud
        ..words['lib-glow'] = LightTags('magic')
        ..plateClouds_['plate'] = [
          const PlateScreenCloud(left: 0.1, top: 0.05, right: 0.3, bottom: 0.2)
        ];
      final screen = screenOf([
        fig('tree', StageRole.fixed),
        fig('cloud', StageRole.fixed, x: 0.3, y: 0.2, scale: 0.5),
        fig('glow', StageRole.fixed),
        // A cast role that is a cloud is an actor like any other: left alone.
        fig('raincloud', StageRole.actor),
      ], base: const PlateScreenBase(FigureRef('plate')));
      expect(
          await cloudFigures(screen, lookup), {const FigureRef('lib-cloud')});
      final clouds = await screenClouds(screen, lookup);
      expect(clouds, hasLength(2));
      final plate = clouds.first as PlateScreenCloud;
      expect((plate.left, plate.top, plate.right, plate.bottom),
          (0.1, 0.05, 0.3, 0.2));
      final layer = clouds.last as PlacedScreenCloud;
      expect((layer.figure, layer.x, layer.y, layer.scale, layer.facing),
          (const FigureRef('lib-cloud'), 0.3, 0.2, 0.5, Facing.right));
    });
  });

  group('StageSetFlats and the catalog with lights', () {
    late Directory temp;
    late DriftStageSetLibrary library;

    setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('screen_lights_test');
      library = DriftStageSetLibrary(StoriesDatabase(NativeDatabase.memory()),
          () async => Directory('${temp.path}/stories'));
    });

    tearDown(() async {
      await library.close();
      await temp.delete(recursive: true);
    });

    test(
        'the flat leaves a light figure out; once its light word is removed it '
        'is painted in again', () async {
      final painter = FakePainter();
      final lookup = FakeLookup()..words['lib-sun'] = LightTags('sun');
      final flats = StageSetFlats(library, painter, lights: lookup);
      final screen =
          screenOf([fig('tree', StageRole.fixed), fig('sun', StageRole.fixed)]);
      final set = await library.save(setOf(screen));
      final first = await flats.flatOf(set.id, screen);
      expect([for (final f in painter.recipes.single.figures) f.id.value],
          ['tree']);
      // Painted once and reused.
      expect(await flats.flatOf(set.id, screen), first);
      expect(painter.recipes, hasLength(1));
      lookup.words.remove('lib-sun');
      final again = await flats.flatOf(set.id, screen);
      expect(again, isNot(first));
      expect([for (final f in painter.recipes.last.figures) f.id.value],
          ['tree', 'sun']);
      expect(await flats.lightsOf(screen), isEmpty);
    });

    test('the catalog reads a stored flat image\'s lights by its id', () async {
      final lookup = FakeLookup()
        ..words['lib-sun'] = LightTags('sun')
        ..words['lib-moon'] = LightTags('moon', glow: const ['silver']);
      final flats = StageSetFlats(library, FakePainter(), lights: lookup);
      final catalog = LibraryStageSetCatalog(library, flats);
      // A one-tap stage set: the drawn sun and moon placed back as fixed figures (One-tap
      // plan 2, Decision 3) get their layers like any other light figure.
      final screen = screenOf([
        fig('sun', StageRole.fixed, x: 0.2),
        fig('moon', StageRole.fixed, x: 0.8),
        fig('girl', StageRole.actor),
      ]);
      final set = await library.save(setOf(screen));
      final flat = await flats.flatOf(set.id, screen);
      final lights = await catalog.flatLights(DrawingRef(flat!.value));
      expect([for (final l in lights.cast<PlacedScreenLight>()) l.light.kind],
          ['sun', 'moon']);
      expect(lights.last.light.glow, ['silver']);
      expect(await catalog.flatLights(const DrawingRef('unknown')), isEmpty);
      final owner = await library.flatOwner(flat);
      expect((owner!.set, owner.screen, owner.slot),
          (set.id, screen.id, FlatSlot.screen));
    });

    test('a play-through carries the lights of each screen\'s image', () async {
      final lookup = FakeLookup()..words['lib-sun'] = LightTags('sun');
      final flats = StageSetFlats(library, FakePainter(), lights: lookup);
      final screen = screenOf(
          [fig('sun', StageRole.fixed), fig('dragon', StageRole.actor)]);
      final set = await library.save(setOf(screen));
      for (final stored in [true, false]) {
        final images = await stageSetShowImages(
            flats, set, stageSetCasting(set),
            stored: stored);
        final flat = images.flats[screen.id]!;
        expect(images.lights[flat]!.single.light.kind, 'sun');
        if (!stored) expect(images.previews.keys, [flat.id]);
      }
    });

    test(
        'a stage set with a cloud figure paints its flat without it, and the '
        'catalog and a play-through carry its clouds', () async {
      final painter = FakePainter();
      final lookup = FakeLookup()..skies['lib-cloud'] = SkyKind.cloud;
      final flats = StageSetFlats(library, painter, lights: lookup);
      final catalog = LibraryStageSetCatalog(library, flats);
      final screen = screenOf([
        fig('tree', StageRole.fixed),
        fig('cloud', StageRole.fixed, x: 0.25, y: 0.2),
        fig('dragon', StageRole.actor),
      ]);
      final set = await library.save(setOf(screen));
      final flat = await flats.flatOf(set.id, screen);
      expect([for (final f in painter.recipes.single.figures) f.id.value],
          ['tree']);
      final clouds = await catalog.flatClouds(DrawingRef(flat!.value));
      expect([for (final c in clouds.cast<PlacedScreenCloud>()) c.x], [0.25]);
      expect(await catalog.flatClouds(const DrawingRef('unknown')), isEmpty);
      for (final stored in [true, false]) {
        final images = await stageSetShowImages(
            flats, set, stageSetCasting(set),
            stored: stored);
        final shown = images.flats[screen.id]!;
        expect(images.clouds[shown], hasLength(1));
      }
      await flats.previewFlat(screen, const []);
      expect(
          [for (final f in painter.recipes.last.figures) f.id.value], ['tree']);
      // The family renames the kind: the figure is painted in again.
      lookup.skies.remove('lib-cloud');
      expect(await flats.flatOf(set.id, screen), isNot(flat));
      expect([for (final f in painter.recipes.last.figures) f.id.value],
          ['tree', 'cloud']);
    });

    test('a preview flat leaves the light figures out too', () async {
      final painter = FakePainter();
      final lookup = FakeLookup()..words['lib-sun'] = LightTags('sun');
      final flats = StageSetFlats(library, painter, lights: lookup);
      final screen = screenOf([
        fig('tree', StageRole.fixed),
        fig('sun', StageRole.fixed),
        fig('dragon', StageRole.actor),
      ]);
      await flats.previewFlat(screen, [screen.figures.last]);
      expect([for (final f in painter.recipes.single.figures) f.id.value],
          ['tree', 'dragon']);
    });
  });
}
