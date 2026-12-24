// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/scene_weather.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/directed_light.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/directed_particles.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/focus_marker.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/light_glow.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_grade.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_transition.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/weather_extras.dart';

/// The lighting spike's rules and prototypes (plan lighting-spike, T2–T5): the pure rules, and
/// that each component plays, draws (on the fallback paths: the tests have no shader filters)
/// and ends.

Future<void> run(FlameGame game, double seconds) async {
  var left = seconds;
  while (left > 1e-9) {
    final dt = math.min(1 / 60, left);
    game.update(dt);
    left -= dt;
    await Future<void>.delayed(Duration.zero);
  }
}

void renderOnce(FlameGame game) {
  final recorder = ui.PictureRecorder();
  game.render(ui.Canvas(recorder));
  recorder.endRecording().dispose();
}

FlameGame newGame() => FlameGame();

const _box = ui.Rect.fromLTWH(1200, 40, 160, 160);

void main() {
  group('glow rules', () {
    test('stars are tight, the moon wider, the sun widest', () {
      final star = glowFor(LightSourceKind.star);
      final moon = glowFor(LightSourceKind.moon);
      final sun = glowFor(LightSourceKind.sun);
      expect(star.reach, lessThan(moon.reach));
      expect(moon.reach, lessThan(sun.reach));
      expect(star.twinkleHz, greaterThan(0));
      expect(sun.rays, isTrue);
    });

    test('a drawn sun glows stronger by day, a moon and the stars by night',
        () {
      double s(LightSourceKind k, SkyTime t) => glowFor(k, time: t).strength;
      expect(s(LightSourceKind.sun, SkyTime.day),
          greaterThan(s(LightSourceKind.sun, SkyTime.night)));
      expect(s(LightSourceKind.moon, SkyTime.night),
          greaterThan(s(LightSourceKind.moon, SkyTime.day)));
      expect(s(LightSourceKind.star, SkyTime.night),
          greaterThan(s(LightSourceKind.star, SkyTime.neutral)));
      expect(s(LightSourceKind.window, SkyTime.day), 0);
      expect(s(LightSourceKind.window, SkyTime.night), greaterThan(0));
    });

    test('strength steps order the glow, bad weather dims it', () {
      final soft = glowFor(LightSourceKind.lamp, strength: LightStrength.soft);
      final strong =
          glowFor(LightSourceKind.lamp, strength: LightStrength.strong);
      expect(soft.strength, lessThan(strong.strength));
      expect(soft.reach, lessThan(strong.reach));
      var last = 2.0;
      for (final w in StageWeather.values) {
        final g = glowFor(LightSourceKind.lamp, weather: w).strength;
        expect(g, lessThanOrEqualTo(last));
        last = g;
      }
      expect(StageWeather.thunder.stage, lessThan(StageWeather.clear.stage));
    });

    test('flames breathe slowly, never flicker', () {
      for (final k in LightSourceKind.values) {
        expect(glowFor(k).flickerHz, lessThanOrEqualTo(1));
      }
    });

    test('the weather of the playing effects: the dimmest wins', () {
      expect(StageWeather.of(const []), StageWeather.clear);
      expect(StageWeather.of(const [EffectKind.clouds, EffectKind.rain]),
          StageWeather.rain);
      expect(StageWeather.of(const [EffectKind.snow], thunder: true),
          StageWeather.thunder);
    });
  });

  group('corner sky', () {
    test('a sun by day and a moon by night, only when none is drawn', () {
      expect(cornerSky(time: SkyTime.day, drawn: const {}).sun, isTrue);
      expect(
          cornerSky(time: SkyTime.day, drawn: const {LightSourceKind.sun}).sun,
          isFalse);
      final night = cornerSky(time: SkyTime.night, drawn: const {});
      expect(night.moon, isTrue);
      expect(night.stars, greaterThan(0));
      final drawnMoon =
          cornerSky(time: SkyTime.night, drawn: const {LightSourceKind.moon});
      expect(drawnMoon.moon, isFalse);
      expect(drawnMoon.stars, greaterThan(0), reason: 'stars may be added');
      final neutral = cornerSky(time: SkyTime.neutral, drawn: const {});
      expect([neutral.sun, neutral.moon, neutral.stars], [false, false, 0]);
    });

    test('the body takes the other corner when a drawn light sits there', () {
      expect(cornerSky(time: SkyTime.night, drawn: const {}).right, isTrue);
      expect(
          cornerSky(time: SkyTime.night, drawn: const {}, busyRight: true)
              .right,
          isFalse);
      // By day the sun stands top left and moves only away from a drawn light there.
      expect(cornerSky(time: SkyTime.day, drawn: const {}).right, isFalse);
      expect(
          cornerSky(time: SkyTime.day, drawn: const {}, busyRight: true).right,
          isFalse);
      expect(
          cornerSky(time: SkyTime.day, drawn: const {}, busyLeft: true).right,
          isTrue);
    });
  });

  group('night by brightness', () {
    test('lighter colours darken more; curve 0 is the flat multiply', () {
      expect(nightFactor(1, 0.6), lessThan(nightFactor(0.2, 0.6)));
      expect(nightFactor(1, 0.6, curve: 0), closeTo(0.4, 1e-9));
      expect(nightFactor(0, 0.6, curve: 0), closeTo(0.4, 1e-9));
      expect(nightFactor(0, 0.6, curve: 1), 1);
      expect(nightFactor(1, 0.6, curve: 1), closeTo(0.4, 1e-9));
    });

    test('luminance of ARGB colours', () {
      expect(luminanceOf(0xFFFFFFFF), closeTo(1, 1e-9));
      expect(luminanceOf(0xFF000000), 0);
      expect(luminanceOf(0xFFFFFF00), greaterThan(luminanceOf(0xFF0000FF)));
    });
  });

  group('speaker and focus', () {
    test('a spotlight darkens more than a glow; motion not at all', () {
      final spot = speakerShade(ShadeCue.spotlight, LightStrength.normal);
      final glow = speakerShade(ShadeCue.glow, LightStrength.normal);
      expect(spot.darkness, greaterThan(glow.darkness));
      expect(speakerShade(ShadeCue.motion, LightStrength.strong).darkness, 0);
      expect(speakerShade(ShadeCue.spotlight, LightStrength.strong).darkness,
          greaterThan(spot.darkness));
      final narrator = speakerShade(ShadeCue.narrator, LightStrength.normal);
      expect(narrator.reach, 0, reason: 'the whole stage, evenly');
      expect(narrator.darkness, lessThan(spot.darkness));
    });

    test('a light source outside the speaker\'s light darkens with the stage',
        () {
      final sun = glowFor(LightSourceKind.sun, time: SkyTime.day);
      final dark = speakerShade(ShadeCue.spotlight, LightStrength.strong);
      final shaded = shadedGlow(sun, dark.darkness);
      expect(
          shaded.strength, closeTo(sun.strength * (1 - dark.darkness), 1e-9));
      expect(shaded.reach, sun.reach);
      expect(shadedGlow(sun, 0).strength, sun.strength);
    });
  });

  group('transitions', () {
    test('the start opens, the end closes, a scene change closes and opens',
        () {
      const look = defaultBetween;
      final d = look.pace.seconds;
      expect(coverAt(0, defaultStart, phase: 'start'), 1);
      expect(
          coverAt(defaultStart.pace.seconds, defaultStart, phase: 'start'), 0);
      expect(coverAt(0, defaultEnd, phase: 'end'), 0);
      expect(coverAt(defaultEnd.pace.seconds, defaultEnd, phase: 'end'), 1);
      expect(coverAt(0, look, phase: 'between'), 0);
      expect(coverAt(d / 2, look, phase: 'between'), 1);
      expect(coverAt(d, look, phase: 'between'), 0);
    });

    test('a cross-fade only joins scenes; paces are softly but not slowly', () {
      expect(TransitionKind.crossFade.start, isFalse);
      expect(TransitionKind.crossFade.between, isTrue);
      for (final p in TransitionPace.values) {
        expect(p.seconds, inInclusiveRange(0.5, 2.0));
      }
    });

    test('thunder: at most two flashes, no strobe, the shake ends', () {
      var flashes = 0;
      var lit = false;
      for (var t = 0.0; t < 2; t += 0.005) {
        final on = ThunderRules.flashAt(t, LightStrength.strong) > 0.05;
        if (on && !lit) flashes++;
        lit = on;
      }
      expect(flashes, lessThanOrEqualTo(2));
      expect(ThunderRules.flashSeconds + ThunderRules.flashGapSeconds,
          greaterThan(1 / 3),
          reason: 'under three flashes a second');
      expect(
          ThunderRules.shakeAt(
              ThunderRules.shakeSeconds + 0.01, LightStrength.strong),
          0);
    });
  });

  group('scene weather (revision 3)', () {
    test('sunny is brighter and more colourful with a golden shimmer', () {
      final sunny = airFor(SceneWeather.sunny);
      expect(sunny.saturation, greaterThan(1));
      expect(sunny.contrast, greaterThan(1));
      expect(sunny.level, greaterThan(1));
      expect(sunny.shimmer, greaterThan(0));
      final clear = airFor(SceneWeather.clear);
      expect((
        clear.contrast,
        clear.level,
        clear.fog,
        clear.shimmer,
        clear.tintAmount
      ), (
        1,
        1,
        0,
        0,
        0
      ), reason: 'clear only takes the mood\'s small colour shift');
    });

    test('cloudy is greyer, foggy has fog, storm is darkest with thunder', () {
      final cloudy = airFor(SceneWeather.cloudy);
      final foggy = airFor(SceneWeather.foggy);
      final stormy = airFor(SceneWeather.stormy);
      expect(cloudy.saturation, lessThan(1));
      expect(cloudy.fog, 0);
      expect(foggy.fog, greaterThan(0));
      expect(stormy.level, lessThan(airFor(SceneWeather.rainy).level));
      expect(stormy.thunder, isTrue);
      expect(stormy.streams, StageWeather.rain);
      expect(airFor(SceneWeather.snowy).streams, StageWeather.snow);
      for (final w in SceneWeather.values) {
        expect(airFor(w).glow, lessThanOrEqualTo(1.1));
      }
    });

    test('at night: no golden shimmer, clouds hide stars, the fog stays', () {
      final night = SkyTime.night;
      expect(airFor(SceneWeather.sunny, time: night).shimmer, 0);
      expect(airFor(SceneWeather.sunny, time: night).stars, greaterThan(1));
      expect(airFor(SceneWeather.cloudy, time: night).stars, lessThan(1));
      expect(airFor(SceneWeather.rainy, time: night).stars, 0);
      expect(airFor(SceneWeather.foggy, time: night).fog, greaterThan(0));
      expect(airFor(SceneWeather.rainy, time: night).level, 1,
          reason: 'the night grade darkens');
    });

    test(
        'neutral changes nothing; weather looks off keep only rain, snow and thunder',
        () {
      for (final mood in EffectMood.values) {
        final n = airFor(SceneWeather.neutral, mood: mood, time: SkyTime.night);
        expect(n.grades, isFalse);
        expect((n.fog, n.shimmer, n.glow, n.stars, n.streams),
            (0, 0, 1, 1, StageWeather.clear));
      }
      final off = airFor(SceneWeather.stormy, looks: false);
      expect(off.grades, isFalse);
      expect(off.glow, 1);
      expect(off.streams, StageWeather.rain);
      expect(off.thunder, isTrue);
      expect(airFor(SceneWeather.foggy, looks: false).fog, 0);
      expect(airFor(SceneWeather.sunny, looks: false).shimmer, 0);
    });

    test('the mood shifts the look and picks the defaults', () {
      expect(airFor(SceneWeather.foggy, mood: EffectMood.spookyButKind).fog,
          greaterThan(airFor(SceneWeather.foggy).fog));
      expect(moodLook(EffectMood.cheerful).weather, SceneWeather.sunny);
      expect(moodLook(EffectMood.spookyButKind).weather, SceneWeather.foggy);
      expect(moodLook(EffectMood.calm).glow, LightStrength.soft);
      expect(moodLook(EffectMood.exciting).particles,
          greaterThan(moodLook(EffectMood.calm).particles));
    });
  });

  group('components', () {
    for (final style in EffectStyle.values) {
      for (final kind in LightSourceKind.values) {
        testWithGame<FlameGame>('$kind glow ($style) fades in and out', newGame,
            (game) async {
          final glow = LightGlow(
              look: glowFor(kind, time: SkyTime.night),
              box: _box,
              style: style);
          await game.ensureAdd(glow);
          await run(game, 1.5);
          expect(glow.level, 1);
          renderOnce(game);
          glow.stop();
          await run(game, 1.5);
          expect(glow.isMounted, isFalse);
        });
      }
    }

    testWithGame<FlameGame>('a mask glow draws from the art', newGame,
        (game) async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawCircle(const ui.Offset(20, 20), 18,
          ui.Paint()..color = const ui.Color(0xFF000000));
      final mask = recorder.endRecording().toImageSync(40, 40);
      final glow = LightGlow(
          look: glowFor(LightSourceKind.sun, time: SkyTime.day),
          box: _box,
          mask: mask);
      await game.ensureAdd(glow);
      await run(game, 1.3);
      renderOnce(game);
    });

    testWithGame<FlameGame>(
        'a crayon glow with a mask releases its images once, even removed twice',
        newGame, (game) async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawCircle(const ui.Offset(20, 20), 18,
          ui.Paint()..color = const ui.Color(0xFF000000));
      final mask = recorder.endRecording().toImageSync(40, 40);
      final glow = LightGlow(
          look: glowFor(LightSourceKind.lamp, time: SkyTime.night),
          box: _box,
          mask: mask,
          style: EffectStyle.crayon);
      await game.ensureAdd(glow);
      await run(game, 1.3);
      renderOnce(game);
      glow.onRemove();
      expect(mask.debugDisposed, isTrue);
      expect(glow.onRemove, returnsNormally);
    });

    testWithGame<FlameGame>(
        'a soft glow is drawn once per colour, then only faded', newGame,
        (game) async {
      final glow = LightGlow(
          look: glowFor(LightSourceKind.sun, time: SkyTime.day), box: _box);
      await game.ensureAdd(glow);
      await run(game, 1.3);
      renderOnce(game);
      final first = glow.softHalo;
      expect(first, isNotNull);
      glow.look = shadedGlow(glow.look, 0.5);
      await run(game, 0.5);
      renderOnce(game);
      expect(identical(glow.softHalo, first), isTrue,
          reason: 'only the strength changed');
      glow.look = glowFor(LightSourceKind.lamp, time: SkyTime.night);
      renderOnce(game);
      // (The first image is disposed: compare identities only.)
      expect(identical(glow.softHalo, first), isFalse);
      // The halo's middle in the glow's colour, at its full strength.
      final data = (await glow.softHalo!.toByteData())!;
      final middle = (64 * 128 + 64) * 4;
      final colour = ui.Color(glow.look.colour);
      expect(data.getUint8(middle + 3), closeTo(0.45 * 255, 3));
      expect(data.getUint8(middle) / data.getUint8(middle + 3),
          closeTo(colour.r, 0.05));
    });

    testWithGame<FlameGame>(
        'the corner sky adds a moon and stars by night', newGame, (game) async {
      final sky = CornerSky(
          time: SkyTime.night,
          sky: cornerSky(time: SkyTime.night, drawn: const {}));
      await game.ensureAdd(sky);
      await run(game, 1.8);
      expect(sky.children.whereType<LightGlow>().length,
          1 + cornerSky(time: SkyTime.night, drawn: const {}).stars);
      expect(sky.bodyAt.dx, greaterThan(1400), reason: 'top right');
      renderOnce(game);
      sky.stop();
      await run(game, 2);
      expect(sky.isMounted, isFalse);
    });

    testWithGame<FlameGame>(
        'the grade eases toward its night and shade, flat without shaders',
        newGame, (game) async {
      final grade = StageGrade(children: [
        RectangleComponent(size: Vector2(100, 100)),
      ]);
      await game.ensureAdd(grade);
      expect(grade.active, isFalse);
      grade
        ..darknessTarget = 0.6
        ..shadeTarget = const ui.Rect.fromLTWH(600, 300, 200, 400)
        ..shadeDarknessTarget = 0.5
        ..pools = const [(at: ui.Offset(100, 100), radius: 120, strength: 0.8)]
        ..stageLevelTarget = 0.85
        ..saturationTarget = 0.7
        ..contrastTarget = 1.1
        ..tint = 0xFFB7BFCB
        ..tintTarget = 0.1;
      await run(game, 0.6);
      expect(grade.darkness, inExclusiveRange(0, 0.6));
      await run(game, 1);
      expect(grade.darkness, closeTo(0.6, 1e-9));
      expect(grade.shadeDarkness, closeTo(0.5, 1e-9));
      expect(grade.stageLevel, closeTo(0.85, 1e-9));
      expect(grade.air.saturation, closeTo(0.7, 1e-9));
      expect(grade.air.tint, closeTo(0.1, 1e-9));
      expect(grade.usesShader, isFalse);
      renderOnce(game);
      grade.shadeTarget = ui.Rect.zero; // the narrator: the whole stage
      renderOnce(game);
      grade.shadeTarget = null;
      await run(game, 0.5);
      expect(grade.shadeDarkness, 0);
    });

    testWithGame<FlameGame>(
        'the shade alone is an overlay: dark outside the lit ellipse, even for the narrator',
        newGame, (game) async {
      final grade = StageGrade()..shadeSeconds = 0;
      await game.ensureAdd(grade);
      grade
        ..shadeTarget = const ui.Rect.fromLTWH(600, 200, 400, 400)
        ..shadeDarknessTarget = 0.5
        ..shadeSoftness = 0.5;
      await run(game, 0.1);
      Future<ByteData> paint() async {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder)..scale(0.1);
        grade.paintShadeOverlay(
            canvas, const ui.Rect.fromLTWH(0, 0, 1600, 900));
        final image = await recorder.endRecording().toImage(160, 90);
        return (await image.toByteData())!;
      }

      int alphaAt(ByteData data, int x, int y) =>
          data.getUint8((y * 160 + x) * 4 + 3);
      var data = await paint();
      expect(alphaAt(data, 80, 40), lessThan(5), reason: 'lit in the ellipse');
      expect(alphaAt(data, 2, 2), closeTo(128, 4),
          reason: 'dark in the corner');
      expect(alphaAt(data, 80, 88), closeTo(128, 4), reason: 'dark below');
      // Between the ellipse and the end of its soft edge: partly dark.
      expect(alphaAt(data, 80 + 25, 40), inExclusiveRange(5, 124));
      grade.shadeTarget = ui.Rect.zero;
      await run(game, 0.1);
      data = await paint();
      expect(alphaAt(data, 80, 40), closeTo(128, 4));
      expect(alphaAt(data, 2, 2), closeTo(128, 4));
    });

    for (final style in EffectStyle.values) {
      testWithGame<FlameGame>('directed light ($style)', newGame, (game) async {
        final light = DirectedLight(
            origin: const ui.Offset(100, 60),
            target: const ui.Rect.fromLTWH(900, 400, 200, 360),
            colour: 0xFFFF7FC8,
            style: style);
        await game.ensureAdd(light);
        expect(light.direction, inExclusiveRange(0, math.pi / 2));
        await run(game, 1);
        renderOnce(game);
        light.stop();
        await run(game, 1);
        expect(light.isMounted, isFalse);
      });
    }

    for (final kind in DirectedKind.values) {
      for (final reduce in [false, true]) {
        testWithGame<FlameGame>(
            '$kind particles share the budget and end'
            '${reduce ? ' (reduced motion)' : ''}',
            newGame, (game) async {
          final budget = ParticleBudget();
          final p = DirectedParticles(
              kind: kind,
              from: const ui.Offset(300, 600),
              to: const ui.Offset(1200, 500),
              strength: LightStrength.strong,
              budget: budget,
              reduceMotion: reduce);
          await game.ensureAdd(p);
          var peak = 0;
          for (var i = 0; i < 60; i++) {
            await run(game, 0.1);
            peak = math.max(peak, budget.used);
            if (!p.isMounted) break;
            if (i == 3) renderOnce(game);
          }
          expect(peak, greaterThan(0));
          expect(peak, lessThanOrEqualTo(ParticleBudget.perEffect));
          await run(game, 4);
          expect(p.isMounted, isFalse);
          expect(budget.used, 0, reason: 'every particle given back');
        });
      }
    }

    testWithGame<FlameGame>('a full budget stops new particles', newGame,
        (game) async {
      final budget = ParticleBudget(total: 5);
      final p = DirectedParticles(
          kind: DirectedKind.impact,
          from: const ui.Offset(800, 450),
          budget: budget);
      await game.ensureAdd(p);
      await run(game, 0.05);
      expect(budget.used, 5);
    });

    for (final hint in FocusHint.values) {
      testWithGame<FlameGame>('focus $hint', newGame, (game) async {
        final focus = FocusMarker(
            target: const ui.Rect.fromLTWH(700, 400, 200, 300), hint: hint);
        await game.ensureAdd(focus);
        await run(game, 0.6);
        renderOnce(game);
        focus.stop();
        await run(game, 0.6);
        expect(focus.isMounted, isFalse);
      });
    }

    testWithGame<FlameGame>('thunder flashes, shakes and goes', newGame,
        (game) async {
      final shakes = <double>[];
      final thunder = ThunderFlash(
          strength: LightStrength.strong,
          onShake: shakes.add,
          bolt: const ui.Offset(900, 40));
      await game.ensureAdd(thunder);
      await run(game, 0.05);
      expect(thunder.flash, greaterThan(0));
      renderOnce(game);
      await run(game, ThunderFlash.seconds + 0.1);
      expect(thunder.isMounted, isFalse);
      expect(shakes.last, 0);
      expect(shakes.any((s) => s != 0), isTrue);
    });

    for (final style in EffectStyle.values) {
      testWithGame<FlameGame>('rainbow ($style)', newGame, (game) async {
        final rainbow = PaperRainbow(style: style);
        await game.ensureAdd(rainbow);
        await run(game, 2.1);
        expect(rainbow.level, 1);
        renderOnce(game);
      });

      testWithGame<FlameGame>('fog and golden shimmer in $style', newGame,
          (game) async {
        final fog = PaperFog(amount: 0.6, style: style);
        final veil = PaperFog(amount: 0.6, style: style, front: true);
        final shimmer = GoldenShimmer(style: style);
        await game.ensureAdd(fog);
        await game.ensureAdd(veil);
        await game.ensureAdd(shimmer);
        await run(game, 2.1);
        expect(fog.level, 1);
        renderOnce(game);
        fog.stop();
        shimmer.stop();
        await run(game, 2.1);
        expect(fog.isMounted, isFalse);
        expect(shimmer.isMounted, isFalse);
      });
    }

    for (final kind in TransitionKind.values) {
      testWithGame<FlameGame>('transition $kind between scenes', newGame,
          (game) async {
        var swapped = 0;
        final opacities = <double>[];
        final t = StageTransition(
            look: (
              kind: kind,
              pace: TransitionPace.quick,
              colour: TransitionColour.night,
              softness: TransitionSoftness.soft,
            ),
            phase: TransitionPhase.between,
            colour: 0xFF101020,
            onMiddle: () => swapped++,
            onCrossFade: opacities.add);
        await game.ensureAdd(t);
        await run(game, TransitionPace.quick.seconds / 2 + 0.05);
        expect(swapped, 1);
        if (kind != TransitionKind.crossFade) {
          expect(t.cover, greaterThan(0.8));
        }
        renderOnce(game);
        await run(game, TransitionPace.quick.seconds);
        expect(t.isMounted, isFalse);
        if (kind == TransitionKind.crossFade) expect(opacities.last, 0);
      });
    }

    testWithGame<FlameGame>('the show ends dark and stays', newGame,
        (game) async {
      var done = 0;
      final t = StageTransition(
          look: defaultEnd,
          phase: TransitionPhase.end,
          colour: 0xFF000000,
          onDone: () => done++);
      await game.ensureAdd(t);
      await run(game, defaultEnd.pace.seconds + 0.1);
      expect(t.isMounted, isTrue);
      expect(t.cover, 1);
      await run(game, 1);
      expect(t.cover, 1);
      expect(done, 1, reason: 'done once, not every frame after');
    });
  });
}
