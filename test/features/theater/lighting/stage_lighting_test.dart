// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show
        AudienceLimits,
        BowLook,
        EffectMood,
        EffectStyle,
        ParticleBudget,
        StageDetail,
        StageGrade,
        StageLook;
import 'package:kritzel_theater/features/theater/looks/looks.dart'
    show DefinitionAxis, LookCatalog, LookFile;
import 'package:kritzel_theater/features/theater/scene_look/presentation/scene_look_layer.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/lighting/presentation/stage_lighting.dart';

import '../stage/scene_looks_test.dart' show catalog;
import 'package:kritzel_theater/features/theater/weather/weather.dart'
    show StageEffects;

/// The stage's lighting wiring (review "Lighting & looks", F6): what `StageLighting` reads
/// before the show and what it passes on to the drawn lights and the lighting steps.

const plate = DrawingRef('plate');
const tile = DrawingRef('tile');
const broken = DrawingRef('broken');

class _Images implements TheaterImages {
  _Images(this.sources, {this.settings = const {}});

  final Map<DrawingRef, List<StageLightSource>> sources;
  final Map<DrawingRef, List<String>> settings;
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
  Future<List<String>> setting(DrawingRef drawing) async {
    if (drawing == broken) throw StateError('unreadable');
    return settings[drawing] ?? const [];
  }
}

StageLighting _lighting(
        {Map<RoleId, FigureRef> roles = const {}, StageGrade? grade}) =>
    StageLighting(
      grade: grade ?? StageGrade(),
      budget: ParticleBudget(),
      sprite: (_) => null,
      palette: () => const [],
      mood: EffectMood.cheerful,
      figures: () => const {},
      figureOf: (role) => roles[role] ?? FigureRef(role.value),
      lookOf: () => (look: StageLook.plain, scene: SceneLook.plain),
    );

Scene _scene(String id, Backdrop backdrop,
        {Backdrop? travelTile, String time = 'day'}) =>
    Scene(
      id: id,
      backdrop: backdrop,
      travel: travelTile == null ? null : Travel(tile: travelTile, screens: 1),
      look: SceneLook(time: LookId(time)),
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

  group('the room decision (review "Lights & stage" H1)', () {
    const kitchen = DrawingRef('kitchen');
    const meadow = DrawingRef('meadow');
    const igloo = DrawingRef('igloo');
    final images = _Images(const {}, settings: {
      kitchen: ['A cosy kitchen'],
      meadow: ['a sunny meadow'],
      igloo: ['an igloo'],
    });

    Future<StageGrade> playOn(Scene scene, {LookCatalog? catalog}) async {
      final grade = StageGrade();
      final lighting = _lighting(grade: grade);
      if (catalog != null) lighting.use(catalog);
      await lighting.load([scene], images, settings: images);
      lighting.begin(scene);
      return grade;
    }

    test('a kitchen at evening plays indoors, a meadow outdoors', () async {
      expect(
          (await playOn(
                  _scene('a', const ImageBackdrop(kitchen), time: 'evening')))
              .indoors,
          isTrue);
      expect(
          (await playOn(
                  _scene('b', const ImageBackdrop(meadow), time: 'evening')))
              .indoors,
          isFalse);
    });

    test('a dark room keeps its own rig', () async {
      expect(
          (await playOn(
                  _scene('a', const ImageBackdrop(kitchen), time: 'darkRoom')))
              .indoors,
          isFalse);
    });

    test('a paper scene and a failing read play outdoors', () async {
      expect((await playOn(_scene('a', Backdrop.paper))).indoors, isFalse);
      expect((await playOn(_scene('b', const ImageBackdrop(broken)))).indoors,
          isFalse);
    });

    test('without settings no word is read: outdoors', () async {
      final grade = StageGrade();
      final lighting = _lighting(grade: grade);
      final scene = _scene('a', const ImageBackdrop(kitchen));
      await lighting.load([scene], images);
      lighting.begin(scene);
      expect(grade.indoors, isFalse);
    });

    test('the catalog\'s room words apply after use', () async {
      final scene = _scene('a', const ImageBackdrop(igloo));
      expect((await playOn(scene)).indoors, isFalse);
      final igloos = LookCatalog.merge([
        [
          LookFile(
              name: 'toolkit',
              version: 2,
              definitions: const [],
              indoorWords: const ['igloo']),
        ]
      ]);
      expect((await playOn(scene, catalog: igloos)).indoors, isTrue);
    });
  });

  testWidgets(
      'SceneLookLayer.use builds every rainbow ramp before the show (review H1)',
      (tester) async {
    final effects = StageEffects();
    addTearDown(effects.dispose);
    SceneLookLayer(grade: StageGrade(), effects: effects, onShake: (_) {})
        .use(catalog, limits: AudienceLimits.youngChildren);
    final built = effects.atlas.rampCount;
    expect(built, greaterThan(0));

    // Every bow a scene may ask for, at every level: nothing new is built.
    final variants = catalog.variantIds('rainbow');
    final bows = [
      for (final id in variants)
        catalog.rainbowOf(catalog.variant('rainbow', id)),
      if (variants.isEmpty) BowLook.bright,
    ];
    final afterRain = {
      for (final id in catalog.ids(DefinitionAxis.weather))
        if (catalog.weather(id, night: false).afterRain case final a?) a,
    };
    expect(afterRain, isNotEmpty);
    for (final bow in [
      ...bows,
      for (final bow in bows)
        for (final a in afterRain) bow.byItself(a),
    ]) {
      for (final level in StageDetail.values) {
        for (final moon in [false, true]) {
          for (final second in [false, true]) {
            effects.atlas.ramp(bow, level, moon: moon, second: second);
          }
        }
      }
    }
    expect(effects.atlas.rampCount, built);
  });
}
