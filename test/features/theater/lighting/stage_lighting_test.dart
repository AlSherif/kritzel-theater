// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show EffectMood, EffectStyle, ParticleBudget, StageGrade, StageLook;
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/lighting/presentation/stage_lighting.dart';

import '../stage/scene_looks_test.dart' show catalog;

/// The stage's lighting wiring (review "Lighting & looks", F6): what `StageLighting` reads
/// before the show and what it passes on to the drawn lights and the lighting steps.

const plate = DrawingRef('plate');
const tile = DrawingRef('tile');
const broken = DrawingRef('broken');

class _Images implements TheaterImages {
  _Images(this.sources);

  final Map<DrawingRef, List<StageLightSource>> sources;
  final Map<DrawingRef, int> asked = {};

  @override
  Future<FigureImage?> figure(FigureRef figure) async => null;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => null;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => null;

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async {
    asked.update(drawing, (n) => n + 1, ifAbsent: () => 1);
    if (drawing == broken) throw StateError('unreadable');
    return sources[drawing] ?? const [];
  }

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}

StageLighting _lighting({Map<RoleId, FigureRef> roles = const {}}) =>
    StageLighting(
      grade: StageGrade(),
      budget: ParticleBudget(),
      sprite: (_) => null,
      palette: () => const [],
      mood: EffectMood.cheerful,
      figures: () => const {},
      figureOf: (role) => roles[role] ?? FigureRef(role.value),
      lookOf: () => (look: StageLook.plain, scene: SceneLook.plain),
    );

Scene _scene(String id, Backdrop backdrop, {Backdrop? travelTile}) => Scene(
      id: id,
      backdrop: backdrop,
      travel: travelTile == null ? null : Travel(tile: travelTile, screens: 1),
    );

void main() {
  final sun =
      LayerLight(const FigureRef('sun'), LightWords('sun'), x: 0.8, y: 0.3);
  final lamp =
      PlateLight(const SpriteBox(0.1, 0.1, 0.2, 0.2), LightWords('lamp'));
  final moon =
      LayerLight(const FigureRef('moon'), LightWords('moon'), x: 0.2, y: 0.3);

  test('load reads every scene drawing\'s light sources once, tiles included',
      () async {
    final images = _Images({
      plate: [sun, lamp],
      tile: [moon],
    });
    final lighting = _lighting();
    final layers = await lighting.load([
      _scene('a', const ImageBackdrop(plate)),
      _scene('b', const ImageBackdrop(plate),
          travelTile: const ImageBackdrop(tile)),
      _scene('c', Backdrop.paper),
    ], images);

    expect(images.asked, {plate: 1, tile: 1});
    // The figures the light layers show, for the stage to load their sprites.
    expect(layers, {const FigureRef('sun'), const FigureRef('moon')});
    expect(lighting.layerLights(const ImageBackdrop(plate)), [sun]);
    expect(lighting.layerLights(const ImageBackdrop(tile)), [moon]);
    expect(lighting.layerLights(Backdrop.paper), isEmpty);
    expect(lighting.lights.lightsOf(plate), [sun, lamp]);
  });

  test('a failing read gives no light sources', () async {
    final images = _Images({
      plate: [lamp]
    });
    final lighting = _lighting();
    final layers = await lighting.load([
      _scene('a', const ImageBackdrop(broken)),
      _scene('b', const ImageBackdrop(plate)),
    ], images);

    expect(layers, isEmpty);
    expect(lighting.lights.lightsOf(broken), isEmpty);
    expect(lighting.layerLights(const ImageBackdrop(broken)), isEmpty);
    expect(lighting.lights.lightsOf(plate), [lamp]);
  });

  test('noteFigure keeps a figure\'s light words for the figure and its role',
      () {
    const wand = FigureRef('fig-wand');
    final lighting = _lighting(roles: {const RoleId('wizard'): wand});
    final magic = LightWords('magic', glow: const ['changing']);

    expect(lighting.figureLight(wand), isNull);
    lighting
      ..noteFigure(wand, magic)
      ..noteFigure(const FigureRef('stone'), null);

    expect(lighting.figureLight(wand), magic);
    expect(lighting.lights.figureLight(wand), magic);
    expect(lighting.lights.roleLight(const RoleId('wizard')), magic);
    expect(lighting.figureLight(const FigureRef('stone')), isNull);
  });

  test(
      'reduced motion and the catalog reach the lights and the steps, the style the steps',
      () {
    final lighting = _lighting()
      ..style = EffectStyle.crayon
      ..reduceMotion = true
      ..use(catalog);

    expect(lighting.steps.style, EffectStyle.crayon);
    expect(lighting.lights.reduceMotion, isTrue);
    expect(lighting.steps.reduceMotion, isTrue);
    expect(lighting.steps.catalog, same(catalog));
    // The lights read the steps' pools and shade.
    expect(lighting.lights.stepPools(), isEmpty);
    expect(lighting.lights.stepShade(), isNull);
  });
}
