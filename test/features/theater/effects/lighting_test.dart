// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart';
import 'package:kritzel_theater/features/theater/effects/domain/look_grade.dart';
import 'package:kritzel_theater/features/theater/weather/domain/scene_weather.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/directed_light.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/focus_marker.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/light_glow.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_grade.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_transition.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/weather_extras.dart';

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
      // A sun is its glow alone: no rays (owner, 2026-12-30).
      expect(sun.twinkleHz, 0);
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

  test('the grade shader declares the floats the grade writes, and no hatch',
      () {
    final source = File('shaders/stage_grade.frag').readAsStringSync();
    var floats = 0;
    for (final m
        in RegExp(r'^uniform (float|vec2|vec3|vec4) (\w+);', multiLine: true)
            .allMatches(source)) {
      floats += switch (m.group(1)) {
        'float' => 1,
        'vec2' => 2,
        'vec3' => 3,
        _ => 4,
      };
    }
    expect(floats, StageGrade.uniformFloats);
    expect(source, isNot(contains('uHatch')));
    expect(StageGrade().writeUniforms((_, __) {}, 2), StageGrade.uniformFloats);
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
    for (final kind in LightSourceKind.values) {
      testWithGame<FlameGame>('$kind glow fades in and out', newGame,
          (game) async {
        final glow =
            LightGlow(look: glowFor(kind, time: SkyTime.night), box: _box);
        await game.ensureAdd(glow);
        await run(game, 1.5);
        expect(glow.level, 1);
        renderOnce(game);
        glow.stop();
        await run(game, 1.5);
        expect(glow.isMounted, isFalse);
      });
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
          mask: mask);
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
      expect(data.getUint8(middle + 3), closeTo(0.34 * 255, 3));
      expect(data.getUint8(middle) / data.getUint8(middle + 3),
          closeTo(colour.r, 0.05));
    });

    /// A lamp's or a moon's glow at its full strength, as a plate light or with a cut-out.
    Future<LightGlow> lit(FlameGame game, LightSourceKind kind,
        {bool cutOut = false}) async {
      ui.Image? mask;
      if (cutOut) {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawCircle(const ui.Offset(20, 20), 18,
            ui.Paint()..color = const ui.Color(0xFFFFE080));
        mask = recorder.endRecording().toImageSync(40, 40);
      }
      final glow = LightGlow(
          look: glowFor(kind, time: SkyTime.night), box: _box, mask: mask);
      await game.ensureAdd(glow);
      await run(game, 1.5);
      return glow;
    }

    for (final cutOut in const [false, true]) {
      testWithGame<FlameGame>(
          'a lamp, a window and a moon draw only what every GPU blends directly '
          '(${cutOut ? 'a cut-out' : 'on the plate'})',
          newGame, (game) async {
        for (final kind in const [
          LightSourceKind.lamp,
          LightSourceKind.window,
          LightSourceKind.moon,
        ]) {
          final glow = await lit(game, kind, cutOut: cutOut);
          final canvas = _SpyCanvas();
          glow.render(canvas);
          expect(
              canvas.modes,
              [
                ui.BlendMode.srcOver,
                ui.BlendMode.modulate,
                ui.BlendMode.plus,
              ],
              reason: '$kind: BlendMode.screen copies the whole picture');
          expect(canvas.layers, 0, reason: '$kind: its blurs are drawn ahead');
          final first = canvas.images;
          final again = _SpyCanvas();
          glow.render(again);
          for (final (i, image) in again.images.indexed) {
            expect(identical(image, first[i]), isTrue, reason: '$kind $i');
          }
        }
      });
    }

    testWithGame<FlameGame>(
        'a cut-out light eases to a new strength, without a jump', newGame,
        (game) async {
      for (final kind in const [LightSourceKind.lamp, LightSourceKind.moon]) {
        final glow = await lit(game, kind, cutOut: true);
        final full = glow.look;
        // Just outside the shape, where its halo is bright.
        Future<int> halo() async {
          final recorder = ui.PictureRecorder();
          final canvas = ui.Canvas(recorder)
            ..translate(
                -_box.center.dx + 200, -_box.top + 200 + _box.height * 0.1);
          glow.render(canvas);
          final image = recorder.endRecording().toImageSync(400, 400);
          final data = (await image.toByteData())!;
          image.dispose();
          return data.getUint8((200 * 400 + 200) * 4 + 3);
        }

        for (final look in [shadedGlow(full, 0.8), full]) {
          final before = await halo();
          glow.look = look;
          final seen = [before];
          for (var i = 0; i < 180; i++) {
            game.update(1 / 60);
            if (i % 3 == 0) seen.add(await halo());
          }
          expect((seen.last - before).abs(), greaterThan(40),
              reason: '$kind: $seen');
          for (var i = 1; i < seen.length; i++) {
            expect((seen[i] - seen[i - 1]).abs(), lessThan(25),
                reason: '$kind: $seen');
          }
        }
        game.remove(glow);
        await run(game, 0.1);
      }
    });

    testWithGame<FlameGame>(
        'a lamp lightens like a screen and leaves a see-through layer alone',
        newGame, (game) async {
      final glow = await lit(game, LightSourceKind.lamp);
      Future<List<int>> at(ui.Offset place, ui.Color? under) async {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder)
          ..translate(-_box.center.dx + 200, -_box.center.dy + 200);
        if (under != null) canvas.drawPaint(ui.Paint()..color = under);
        glow.render(canvas);
        final image = recorder.endRecording().toImageSync(400, 400);
        final data = (await image.toByteData())!;
        image.dispose();
        final i =
            ((200 + place.dy).round() * 400 + (200 + place.dx).round()) * 4;
        return [for (var k = 0; k < 4; k++) data.getUint8(i + k)];
      }

      final night = await at(ui.Offset.zero, const ui.Color(0xFF2B3870));
      expect(night[0], greaterThan(200));
      expect(night[2], lessThan(night[0]), reason: 'warm, not white');
      // White paper stays white but for the halo's tone: no light is taken from it.
      final paper = await at(ui.Offset.zero, const ui.Color(0xFFFFFFFF));
      expect(paper[0], greaterThanOrEqualTo(253));
      // The corner of the light's picture, outside its circle.
      final r = glow.outerRadius * 0.6 * 0.95;
      expect((await at(ui.Offset(r, r), null))[3], lessThan(12));
    });

    testWithGame<FlameGame>(
        'the grade eases toward its rig and shade, flat without shaders',
        newGame, (game) async {
      final grade = StageGrade(children: [
        RectangleComponent(size: Vector2(100, 100)),
      ]);
      await game.ensureAdd(grade);
      expect(grade.active, isFalse);
      final night = rigOf(
          const TimeLook(
              sky: 0xFF2B3870,
              ground: 0xFF3A4A84,
              key: KeyLight(
                  colour: 0xFFC9D9FF, strength: 0.3, arc: 40, moon: true),
              isNight: true),
          const WeatherLook(saturation: 0.7, contrast: 1.1),
          strength: NightStrength.normal);
      grade
        ..rig = night
        ..shadeTarget = const ui.Rect.fromLTWH(600, 300, 200, 400)
        ..shadeDarknessTarget = 0.5
        ..pools = const [(at: ui.Offset(100, 100), radius: 120, strength: 0.8)]
        ..look =
            const LookGrade(level: 0.85, tint: 0xFFB7BFCB, tintAmount: 0.1);
      expect(grade.darknessTarget, night.darkness);
      await run(game, 0.6);
      expect(grade.darkness, inExclusiveRange(0, night.darkness));
      await run(game, 1);
      expect(grade.darkness, closeTo(night.darkness, 1e-9));
      expect(grade.shadeDarkness, closeTo(0.5, 1e-9));
      expect(grade.air.level, closeTo(0.85, 1e-9));
      expect(grade.air.saturation, closeTo(0.7, 1e-9));
      expect(grade.air.tint, closeTo(0.1, 1e-9));
      // The pool lights the dark as a white practical.
      expect(grade.practicals, hasLength(1));
      expect(grade.practicals.single.strength, closeTo(0.8, 1e-9));
      expect(grade.usesShader, isFalse);
      renderOnce(game);
      // With the pools set too, the grade writes as many floats as the shader declares.
      grade.pools = const [
        (at: ui.Offset(400, 300), radius: 120, strength: 0.7),
      ];
      expect(grade.writeUniforms((_, __) {}, 1), StageGrade.uniformFloats);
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

    testWithGame<FlameGame>('directed light', newGame, (game) async {
      final light = DirectedLight(
          origin: const ui.Offset(100, 60),
          target: const ui.Rect.fromLTWH(900, 400, 200, 360),
          colour: 0xFFFF7FC8);
      await game.ensureAdd(light);
      expect(light.direction, inExclusiveRange(0, math.pi / 2));
      await run(game, 1);
      renderOnce(game);
      light.stop();
      await run(game, 1);
      expect(light.isMounted, isFalse);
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
      final flashes = <double>[];
      final thunder = ThunderFlash(
          strength: LightStrength.strong,
          onShake: shakes.add,
          onFlash: flashes.add);
      await game.ensureAdd(thunder);
      await run(game, 0.05);
      expect(thunder.flash, greaterThan(0));
      expect(thunder.shown.channel, greaterThan(0));
      renderOnce(game);
      await run(game, thunder.seconds + 0.1);
      expect(thunder.isMounted, isFalse);
      expect(shakes.last, 0);
      expect(shakes.any((s) => s != 0), isTrue);
      expect(flashes.any((f) => f > 0.3), isTrue);
      expect(flashes.last, 0, reason: 'the grade gets its flash back to 0');
    });

    testWithGame<FlameGame>('golden shimmer', newGame, (game) async {
      final shimmer = GoldenShimmer();
      await game.ensureAdd(shimmer);
      await run(game, 2.1);
      renderOnce(game);
      shimmer.stop();
      await run(game, 2.1);
      expect(shimmer.isMounted, isFalse);
    });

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

/// Notes the blend modes, the images and the layers of what is drawn on it.
class _SpyCanvas implements ui.Canvas {
  final List<ui.BlendMode> modes = [];
  final List<ui.Image> images = [];
  int layers = 0;

  @override
  void drawImageRect(ui.Image image, ui.Rect src, ui.Rect dst, ui.Paint paint) {
    images.add(image);
    modes.add(paint.blendMode);
  }

  @override
  void saveLayer(ui.Rect? bounds, ui.Paint paint) => layers++;

  @override
  void noSuchMethod(Invocation invocation) {}
}
