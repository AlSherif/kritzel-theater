// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    hide ParticleSource, ParticleSpec, WashBlend, WashMotion, WashRegion;
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/lighting/presentation/stage_shadows.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import '../stage/scene_looks_test.dart' show catalog;
import '../stage/theater_game_test.dart' show Tracked, advance, pngBytes;
import 'stage_lights_test.dart' show LightImages;

/// The figures' cast shadows on the stage (plan shadows, T4): real ones from the low sun, a
/// light effect from a point and a drawn lamp in the dark; mild ones on a clear day (plan
/// lights-quick-wins, in place of the corner sun) and on a sunny day; none on a cloudy day; `shadow:none` and `shadow:cast` per role; the baked
/// silhouettes made once and released once.

const fox = RoleId('fox');
const owl = RoleId('owl');
const room = DrawingRef('room');

final shadowCast = [
  const CastMember(id: fox, name: 'Fox', figure: FigureRef('fig-fox')),
  const CastMember(id: owl, name: 'Owl', figure: FigureRef('fig-owl')),
  const CastMember(
      id: RoleId('frog'), name: 'Frog', figure: FigureRef('fig-frog')),
];

Scene shadowScene(String id, SceneLook look,
        {List<TimelineStep> timeline = const [],
        Backdrop backdrop = const ImageBackdrop(room)}) =>
    Scene(
      id: id,
      transition: const Cut(),
      backdrop: backdrop,
      look: look,
      onStage: const [
        Placement(role: fox, at: StagePoint(0.25, 0.85)),
        Placement(role: owl, at: StagePoint(0.8, 0.85)),
      ],
      timeline: timeline,
    );

/// A lamp painted on the room's plate, left, at head height.
final lamp = <StageLightSource>[
  PlateLight(const SpriteBox(0.13, 0.42, 0.2, 0.55), LightWords('lamp')),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List png;
  setUpAll(() async => png = await pngBytes(160, 90));

  Future<TheaterGame> stage(List<Scene> scenes,
          {List<StageLightSource> sources = const []}) =>
      initializeGame(() => TheaterGame(
            cast: shadowCast,
            scenes: scenes,
            images: LightImages(png, sources: {room: sources}),
          )..useLooks(catalog, limits: AudienceLimits.asWritten));

  Future<StageShadows> play(TheaterGame game, Scene scene) async {
    await game.beginScene(0, scene);
    await advance(game, const Duration(milliseconds: 1500));
    return game.shadows;
  }

  FigureShadow? of(StageShadows s, RoleId role) =>
      s.shadows.where((x) => x.role == role).firstOrNull;

  test('a sunset gives each figure a long shadow away from the low sun',
      () async {
    final scene = shadowScene(
        'a',
        SceneLook(
            time: const LookId('sunset'), weather: const LookId('clear')));
    final game = await stage([scene]);
    final s = await play(game, scene);
    expect(s.shadows, hasLength(2));
    for (final x in s.shadows) {
      expect(x.shadow.mild, isFalse);
      expect(x.light!.kind, CastLightKind.key);
      // The sunset's sun stands right: the shadows lie toward the left.
      expect(x.shadow.shear, lessThan(0));
      expect(x.shadow.squash, greaterThan(ShadowTuning.squashNormal));
    }
  });

  test(
      'a dark room with a light from a point: the near figure casts, the far one not',
      () async {
    final scene = shadowScene('a', SceneLook(time: const LookId('darkRoom')),
        timeline: const [
          StageEffectStep(EffectId('light:lamp'),
              source: PointTarget(StagePoint(0.15, 0.55)), strength: 0.8),
        ]);
    final game = await stage([scene]);
    await game.beginScene(0, scene);
    game.effect(scene.timeline.single as StageEffectStep);
    await advance(game, const Duration(milliseconds: 1500));
    final s = game.shadows;
    expect(of(s, fox), isNotNull);
    expect(of(s, fox)!.shadow.mild, isFalse);
    expect(of(s, fox)!.shadow.shear, greaterThan(0));
    expect(of(s, owl), isNull);
  });

  test('a dark room with a drawn lamp: the figure near it casts a real shadow',
      () async {
    final scene = shadowScene('a', SceneLook(time: const LookId('darkRoom')));
    final game = await stage([scene], sources: lamp);
    final s = await play(game, scene);
    expect(of(s, fox)?.light?.kind, CastLightKind.point);
    expect(of(s, fox)!.shadow.shear, greaterThan(0));
    expect(of(s, owl), isNull);
  });

  test(
      'a clear and a sunny day: the noon key\'s short shadow under the feet; snow a mild '
      'one; a cloudy, foggy, rainy or stormy day and a night none', () async {
    final clear = shadowScene('a', SceneLook(weather: const LookId('clear')));
    final sunny = shadowScene('b', SceneLook(weather: const LookId('sunny')));
    final snowy = shadowScene('s', SceneLook(weather: const LookId('snowy')));
    final dull = [
      for (final w in ['cloudy', 'foggy', 'rainy', 'stormy'])
        shadowScene(w, SceneLook(weather: LookId(w))),
    ];
    final night = shadowScene('n', SceneLook(time: LookIds.night));
    final game = await stage([clear, sunny, snowy, ...dull, night]);
    var s = await play(game, clear);
    // No sun is drawn and none is added (plan lights-quick-wins): the key overhead (plan
    // light-rig), the shadows straight under the feet and short.
    expect(game.lights.descendants().whereType<LightGlow>(), isEmpty);
    expect(s.shadows, hasLength(2));
    for (final x in s.shadows) {
      expect(x.light!.kind, CastLightKind.key);
      expect(x.shadow.shear.abs(), lessThan(1e-9));
      expect(x.shadow.squash, closeTo(ShadowTuning.contactSquash, 1e-9));
      expect(x.shadow.dx, 0);
    }
    s = await play(game, sunny);
    expect(s.shadows, hasLength(2));
    expect(s.shadows.every((x) => x.light!.kind == CastLightKind.key), isTrue);
    s = await play(game, snowy);
    expect(s.shadows, hasLength(2));
    expect(s.shadows.every((x) => x.shadow.mild), isTrue, reason: 'soft');
    for (final scene in dull) {
      s = await play(game, scene);
      expect(s.shadows, isEmpty, reason: scene.id);
    }
    s = await play(game, night);
    expect(s.shadows, isEmpty);
  });

  test('shadow:none on one role removes only its shadow; an end brings it back',
      () async {
    final scene = shadowScene('a', SceneLook(time: const LookId('sunset')));
    final game = await stage([scene]);
    var s = await play(game, scene);
    expect(s.shadows, hasLength(2));
    game.effect(const StageEffectStep(EffectId('shadow:none'), target: fox));
    await advance(game, const Duration(milliseconds: 100));
    s = game.shadows;
    expect(of(s, fox), isNull);
    expect(of(s, owl), isNotNull);
    game.effect(const StageEffectEnd(effect: EffectId('shadow:none')));
    await advance(game, const Duration(milliseconds: 100));
    expect(of(game.shadows, fox), isNotNull);
    // shadow:none without a target: no figure casts; a cast on one wins for it.
    game.effect(const StageEffectStep(EffectId('shadow:none')));
    game.effect(const StageEffectStep(EffectId('shadow:cast'), target: owl));
    await advance(game, const Duration(milliseconds: 100));
    expect(of(game.shadows, fox), isNull);
    expect(of(game.shadows, owl), isNotNull);
    game.effect(const StageEffectEnd(category: 'shadow'));
    await advance(game, const Duration(milliseconds: 100));
    expect(game.shadows.shadows, hasLength(2));
  });

  test('shadow:cast from the sky gives contact shadows on a cloudy day',
      () async {
    final scene = shadowScene('a', SceneLook(weather: const LookId('cloudy')));
    final game = await stage([scene]);
    var s = await play(game, scene);
    expect(s.shadows, isEmpty);
    game.effect(const StageEffectStep(EffectId('shadow:cast'),
        source: AmbientSource.sky));
    await advance(game, const Duration(milliseconds: 100));
    s = game.shadows;
    expect(s.shadows, hasLength(2));
    for (final x in s.shadows) {
      expect(x.shadow.light, -1);
      expect(x.shadow.squash, ShadowTuning.contactSquash);
    }
  });

  test(
      'a transformation bakes the new figure once and releases the old image once',
      () async {
    final scene = shadowScene('a', SceneLook(time: const LookId('sunset')));
    final game = await stage([scene]);
    final s = await play(game, scene);
    expect(s.silhouettes, hasLength(2));
    final before = ShadowSilhouette.baked;
    final old = [...s.silhouettes];
    await advance(game, const Duration(milliseconds: 500));
    expect(ShadowSilhouette.baked, before, reason: 'no bake per frame');
    final done = game.animate(const TransformStep(fox, FigureRef('fig-frog'),
        look: TransformLook.none));
    await advance(game, const Duration(seconds: 2));
    await done;
    expect(ShadowSilhouette.baked, before + 1);
    expect(old.where((x) => x.disposed), hasLength(1));
    expect(s.silhouettes, hasLength(2));
    // A new scene releases them all; the layer's removal twice releases nothing twice.
    final held = [...s.silhouettes];
    s.endScene();
    expect(held.every((x) => x.disposed), isTrue);
    s.onRemove();
    s.onRemove();
  });

  group('looming and passing (T5)', () {
    const frog = RoleId('frog');

    test(
        'a looming shadow of a role off stage shows its sprite and ends with an end',
        () async {
      final scene = shadowScene('a', SceneLook(weather: const LookId('cloudy')),
          timeline: const [
            EnterStep(frog, StagePoint(0.5, 0.85), from: StageDirection.right)
          ]);
      final game = await stage([scene]);
      await play(game, scene);
      game.effect(
          const StageEffectStep(EffectId('shadow:looming:huge'), target: frog));
      await advance(game, const Duration(milliseconds: 1300));
      final loom = game.shadows.looming.single;
      expect(loom.level, closeTo(1, 1e-9));
      final at = loom.at();
      // The sprite's 16:9 shape, huge, on the side the frog will enter from.
      expect(at.height, closeTo(StageGeometry.figureHeight * 2.6, 1e-6));
      expect(at.width / at.height, closeTo(160 / 90, 1e-6));
      expect(at.x, greaterThan(StageGeometry.width / 2));
      game.effect(const StageEffectEnd(effect: EffectId('shadow:looming')));
      await advance(game, const Duration(milliseconds: 100));
      expect(game.shadows.looming, isEmpty);
      await advance(game, const Duration(seconds: 1));
      expect(loom.silhouette.disposed, isTrue);
    });

    test('a third looming shadow ends the oldest', () async {
      final scene =
          shadowScene('a', SceneLook(weather: const LookId('cloudy')));
      final game = await stage([scene]);
      await play(game, scene);
      for (final role in [fox, owl, frog]) {
        game.effect(
            StageEffectStep(const EffectId('shadow:looming'), target: role));
        await advance(game, const Duration(milliseconds: 50));
      }
      expect(game.shadows.looming, hasLength(StageShadows.maxLooming));
      expect(game.effectPlayer.playing,
          containsAll(['shadow:looming@role:owl', 'shadow:looming@role:frog']));
    });

    test('a passing bird crosses from the left in 2.5 s and is gone', () async {
      final scene =
          shadowScene('a', SceneLook(weather: const LookId('cloudy')));
      final game = await stage([scene]);
      await play(game, scene);
      final step = Tracked(
          game.effect(const StageEffectStep(EffectId('shadow:passing:bird'))));
      await advance(game, const Duration(milliseconds: 500));
      final bird = game.shadows.passing.single;
      expect(bird.flap, isTrue);
      final x0 = bird.x;
      await advance(game, const Duration(milliseconds: 500));
      expect(bird.x, greaterThan(x0));
      await advance(game, const Duration(milliseconds: 1600));
      expect(step.done, isTrue);
      expect(game.shadows.passing, isEmpty);
      expect(bird.silhouette.disposed, isTrue);
    });

    test('under reduced motion nothing moves; an unknown shape plays as a blob',
        () async {
      final scene =
          shadowScene('a', SceneLook(weather: const LookId('cloudy')));
      final game = await stage([scene]);
      game.reduceMotion = true;
      await play(game, scene);
      final step = StageEffectStep(const EffectId('shadow:passing'),
          settings: EffectSettings(const {'shape': 'dragon'}));
      game.effect(step);
      game.effect(
          const StageEffectStep(EffectId('shadow:looming'), target: fox));
      await advance(game, const Duration(milliseconds: 300));
      final blob = game.shadows.passing.single;
      expect(blob.size, shapeSize('blob'));
      expect(blob.x, StageGeometry.width / 2);
      await advance(game, const Duration(milliseconds: 500));
      expect(blob.x, StageGeometry.width / 2);
      expect(game.shadows.looming.single.growth, 1);
      // The unknown shape stays in the step.
      expect(step.settings.word('shape'), 'dragon');
    });
  });

  group('detail levels (plan lit-figures-and-shadows, T2)', () {
    const hare = RoleId('hare'), mole = RoleId('mole'), frog = RoleId('frog');
    final five = [
      ...shadowCast,
      const CastMember(id: hare, name: 'Hare', figure: FigureRef('fig-hare')),
      const CastMember(id: mole, name: 'Mole', figure: FigureRef('fig-mole')),
    ];
    // The sunset's key stands right (arc 175): the leftmost figure is furthest from it.
    final sunset = Scene(
      id: 'five',
      transition: const Cut(),
      backdrop: const ImageBackdrop(room),
      look: SceneLook(
          time: const LookId('sunset'), weather: const LookId('clear')),
      onStage: const [
        Placement(role: mole, at: StagePoint(0.1, 0.85)),
        Placement(role: fox, at: StagePoint(0.3, 0.85)),
        Placement(role: owl, at: StagePoint(0.5, 0.85)),
        Placement(role: frog, at: StagePoint(0.7, 0.85)),
        Placement(role: hare, at: StagePoint(0.9, 0.85)),
      ],
    );

    Future<TheaterGame> fiveOnStage(StageDetail level) async {
      final game = await initializeGame(() => TheaterGame(
            cast: five,
            scenes: [sunset],
            images: LightImages(png),
          )
            ..useLooks(catalog, limits: AudienceLimits.asWritten)
            ..detail = level);
      await game.beginScene(0, sunset);
      await advance(game, const Duration(milliseconds: 1500));
      return game;
    }

    test('full: five silhouettes, no oval', () async {
      final game = await fiveOnStage(StageDetail.full);
      expect(game.shadows.shadows, hasLength(5));
      expect(game.shadows.ovals, isEmpty);
      expect(game.shadows.silhouettes, hasLength(5));
      for (final s in game.shadows.silhouettes) {
        expect(math.max(s.image.width, s.image.height),
            greaterThan(ShadowSilhouette.maxSide));
      }
    });

    test(
        'lean: the four nearest the key keep half-size silhouettes, '
        'the furthest an oval', () async {
      final game = await fiveOnStage(StageDetail.lean);
      expect(game.shadows.shadows, hasLength(5));
      expect(game.shadows.ovals, {mole});
      expect(game.shadows.silhouettes, hasLength(4));
      for (final s in game.shadows.silhouettes) {
        // Half of the full bake's longest side, plus the blur's margin.
        expect(s.image.height, lessThan(ShadowSilhouette.maxSide ~/ 2 + 30));
      }
    });

    test('minimal: every shadow an oval, no silhouette baked', () async {
      final before = ShadowSilhouette.baked;
      final game = await fiveOnStage(StageDetail.minimal);
      expect(game.shadows.shadows, hasLength(5));
      expect(game.shadows.ovals, {mole, fox, owl, frog, hare});
      expect(game.shadows.silhouettes, isEmpty);
      // Only the one shared oval was baked.
      expect(ShadowSilhouette.baked - before, lessThanOrEqualTo(1));
    });

    test(
        'lean: a figure keeps its silhouette until another stands clearly '
        'nearer the light (no swapping while two walk past each other)',
        () async {
      final game = await fiveOnStage(StageDetail.lean);
      expect(game.shadows.ovals, {mole});
      final m = game.figures[mole]!, x = StageGeometry.width;
      // Just past the fox (at 0.3): nearer the key, but within the margin.
      m.position.x = x * 0.33;
      await advance(game, const Duration(milliseconds: 100));
      expect(game.shadows.ovals, {mole});
      // Clearly nearer than the fox: they swap.
      m.position.x = x * 0.45;
      await advance(game, const Duration(milliseconds: 100));
      expect(game.shadows.ovals, {fox});
      // The fox steps just past the mole: it stays an oval.
      game.figures[fox]!.position.x = x * 0.47;
      await advance(game, const Duration(milliseconds: 100));
      expect(game.shadows.ovals, {fox});
    });

    test('a new bake size releases the silhouettes; the same level keeps them',
        () async {
      final game = await fiveOnStage(StageDetail.full);
      final held = [...game.shadows.silhouettes];
      game.detail = StageDetail.full;
      expect(held.any((s) => s.disposed), isFalse);
      game.detail = StageDetail.lean;
      expect(held.every((s) => s.disposed), isTrue);
      await advance(game, const Duration(milliseconds: 100));
      expect(game.shadows.silhouettes, hasLength(4));
    });
  });

  test(
      "a key's shadow is drawn in the ambient's colour, a lamp's dark "
      '(plan lit-figures-and-shadows, T2)', () async {
    final sunset = shadowScene(
        'a',
        SceneLook(
            time: const LookId('sunset'), weather: const LookId('clear')));
    final game = await stage([sunset]);
    final s = await play(game, sunset);
    final paint = s.paintOf(fox)!;
    final tint = paint.tint!;
    // Blue keeps more than red at sunset; at least as dark as the black shadow was.
    expect(tint & 0xFF, greaterThan((tint >> 16) & 0xFF));
    expect(paint.alpha, greaterThanOrEqualTo(of(s, fox)!.shadow.alpha));
    expect(paint.alpha, lessThanOrEqualTo(1));

    final dark = shadowScene('b', SceneLook(time: const LookId('darkRoom')));
    final lit = await stage([dark], sources: lamp);
    final d = await play(lit, dark);
    expect(of(d, fox)?.light?.kind, CastLightKind.point);
    expect(d.paintOf(fox)!.tint, isNull);
  });
}
