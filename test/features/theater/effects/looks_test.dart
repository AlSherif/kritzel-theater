// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_variants.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/look_grade.dart';
import 'package:kritzel_theater/features/theater/effects/domain/look_style.dart';
import 'package:kritzel_theater/features/theater/effects/domain/scene_time.dart';
import 'package:kritzel_theater/features/theater/effects/domain/toolkit.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/colour_wash.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/light_glow.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/magic_glow.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/paper_particles.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_grade.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/variant_recipes.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/weather_extras.dart';

/// The looks spike's rules and prototypes (plan looks-spike, T1–T3): the grades and how they
/// stack, the darker night and the times of day, the glows' scaling, the effect variants' ranges
/// and the toolkit's; and that each new component plays, draws (on the fallback paths: the
/// tests have no shader filters) and ends.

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

void main() {
  group('grades', () {
    test('combine multiplies the factors and holds the saturation above grey',
        () {
      const winter = LookGrade(saturation: 0.8, cool: 1.3, level: 0.95);
      const boring = LookGrade(saturation: 0.5);
      final c = LookGrade.combine([winter, boring]);
      // 0.8 × 0.5 = 0.4 is held at the floor: never plain grey.
      expect(c.saturation, LookGrade.saturationRange.min);
      expect(c.cool, closeTo(1.3, 1e-9));
      expect(c.level, closeTo(0.95, 1e-9));
    });

    test('tints mix by their amounts and cover like stacked filters', () {
      const warm = LookGrade(tint: 0xFFFF0000, tintAmount: 0.2);
      const cold = LookGrade(tint: 0xFF0000FF, tintAmount: 0.2);
      final c = LookGrade.combine([warm, cold]);
      expect(c.tintAmount, closeTo(1 - 0.8 * 0.8, 1e-9));
      expect((c.tint >> 16) & 0xFF, closeTo(128, 1));
      expect(c.tint & 0xFF, closeTo(128, 1));
      expect(LookGrade.combine([]).grades, isFalse);
    });

    test('the strongest vignette wins and the tint is capped', () {
      final c = LookGrade.combine(const [
        LookGrade(vignette: 0.3, vignetteColour: 0xFF110022),
        LookGrade(vignette: 0.5, vignetteColour: 0xFF220000),
        LookGrade(tintAmount: 0.4, tint: 0xFF00FF00),
        LookGrade(tintAmount: 0.4, tint: 0xFF00FF00),
      ]);
      expect(c.vignette, 0.5);
      expect(c.vignetteColour, 0xFF220000);
      expect(c.tintAmount, LookGrade.maxTint);
    });

    test('scaled moves a grade toward or past its definition', () {
      const g = LookGrade(saturation: 1.2, tintAmount: 0.2, vignette: 0.2);
      expect(g.scaled(0).grades, isFalse);
      expect(g.scaled(1.5).saturation, closeTo(1.3, 1e-9));
      expect(g.scaled(0.5).tintAmount, closeTo(0.1, 1e-9));
    });

    test('the sky grade fades out softly toward its height', () {
      const sky = SkyGrade(amount: 0.5, height: 0.5, softness: 0.6);
      expect(sky.weightAt(0), 0.5);
      expect(sky.weightAt(0.2), 0.5);
      expect(sky.weightAt(0.35), inExclusiveRange(0, 0.5));
      expect(sky.weightAt(0.5), 0);
      expect(SkyGrade.none.weightAt(0), 0);
    });

    test('colours round-trip through hue, saturation and value', () {
      for (final c in [0xFFFF0000, 0xFF33AA66, 0xFF6C6FD1, 0xFFFFFFFF]) {
        final (h, s, v) = argbHsv(c);
        expect(hsvArgb(h, s, v), c);
      }
      expect(saturateArgb(0xFFFF0000, 0) & 0xFF, closeTo(54, 1));
    });
  });

  group('times of day', () {
    test('every night step is darker than the lighting spike\'s', () {
      // The lighting spike's darkness: 0.35 + 0.4 · strength (0.47, 0.59, 0.71).
      final old = [0.47, 0.59, 0.71];
      for (final (i, n) in NightStrength.values.indexed) {
        expect(n.darkness, greaterThan(old[i] + 0.1));
      }
      expect(NightStrength.normal.darkness,
          greaterThan(NightStrength.soft.darkness));
    });

    test('the darkness follows the time\'s share and stays under the cap', () {
      const night = TimeLook(night: 1);
      const dusk = TimeLook(night: 0.2);
      expect(sceneDarkness(night, NightStrength.normal), 0.78);
      const spooky = LookGrade(level: 0.9, vignette: 0.5);
      expect(spooky.atNight(0).level, 0.9);
      expect(spooky.atNight(1).level, 1);
      expect(spooky.atNight(1).vignette, closeTo(0.15, 1e-9));
      expect(nightTone(0xFF28345E, NightStrength.soft), 0xFF222C50);
      expect(nightTone(0xFF28345E, NightStrength.strong), 0xFF12172A);
      // A pencil sheet's nearly black colour is lifted to the strength's floor.
      double lum(int c) =>
          (0.2126 * ((c >> 16) & 0xFF) +
              0.7152 * ((c >> 8) & 0xFF) +
              0.0722 * (c & 0xFF)) /
          255;
      for (final n in NightStrength.values) {
        expect(lum(nightTone(0xFF0A0A14, n)), closeTo(n.floor, 0.01));
        expect(lum(nightTone(0xFF000000, n)), greaterThanOrEqualTo(n.floor));
      }
      expect(sceneDarkness(dusk, NightStrength.normal), closeTo(0.156, 1e-9));
      expect(sceneDarkness(night, NightStrength.strong, moodDarken: 1),
          maxNightDarkness);
      expect(sceneDarkness(TimeLook.neutral, NightStrength.strong), 0);
      expect(SceneTime.moonlitNight.sky, SkyTime.night);
      expect(SceneTime.sunset.sky, SkyTime.day);
    });

    test('the low sun stands on its side, or over the drawn sun', () {
      const sunrise = TimeLook(
          light:
              TimeLight(strength: 0.6, side: TimeLightSide.left, height: 0.4));
      const sunset =
          TimeLook(light: TimeLight(strength: 0.6, side: TimeLightSide.right));
      expect(lowSunAt(sunrise), (x: 0.07, y: 0.4));
      expect(lowSunAt(sunset)!.x, 0.93);
      expect(lowSunAt(sunset, drawnSun: (x: 0.8, y: 0.2)), (x: 0.8, y: 0.2));
      expect(lowSunAt(TimeLook.neutral), isNull);
      expect(timeGlow(const TimeLook(moon: 1.6), LightSourceKind.moon), 1.6);
      expect(timeGlow(const TimeLook(lamps: 0.5), LightSourceKind.candle), 0.5);
    });
  });

  group('looks and variants', () {
    test('the boring glow is tiny, pale and without rays', () {
      final sun = glowFor(LightSourceKind.sun, time: SkyTime.day);
      final boring = scaledGlow(
          sun, const GlowScale(reach: 0.2, core: 1, colour: 0.4, rays: 0));
      expect(boring.reach, closeTo(sun.reach * 0.2, 1e-9));
      expect(boring.core, closeTo(0.95, 1e-9));
      expect(boring.rays, isFalse);
      final (_, sBoring, _) = argbHsv(boring.colour);
      final (_, sSun, _) = argbHsv(sun.colour);
      expect(sBoring, lessThan(sSun));
      final two = const GlowScale(strength: 0.5, core: 0.3)
          .then(const GlowScale(strength: 0.5, core: 0.8));
      expect(two.strength, 0.25);
      expect(two.core, 0.8);
    });

    test(
        'the writer\'s variant wins, then the mood\'s, the season\'s, the weather\'s',
        () {
      const mood = LookStyle(variants: {'lightning': 'lightning.forked'});
      const season = LookStyle(variants: {'clouds': 'clouds.snow'});
      expect(
          variantFor('lightning',
              chosen: 'lightning.sheet',
              mood: mood,
              fallback: 'lightning.diagonal'),
          'lightning.sheet');
      expect(
          variantFor('lightning', mood: mood, fallback: 'lightning.diagonal'),
          'lightning.forked');
      expect(
          variantFor('clouds',
              mood: mood,
              season: season,
              weather: const {'clouds': 'clouds.storm'},
              fallback: 'clouds.fluffy'),
          'clouds.snow');
      expect(
          variantFor('clouds',
              chosen: 'lightning.forked', fallback: 'clouds.fluffy'),
          'clouds.fluffy');
    });

    test('a lightning never flashes more than twice nor faster than the spike',
        () {
      const scary = LightningLook(
          shape: BoltShape.diagonal, flashes: 5, flash: 2, sharp: true);
      final c = scary.clamped();
      expect(c.flashes, ThunderRules.flashes);
      expect(c.flash, 0.95);
      var peaks = 0;
      var last = 0.0;
      var rising = false;
      for (var t = 0.0; t < 3; t += 0.005) {
        final f = c.flashAt(t, LightStrength.strong);
        expect(f, lessThanOrEqualTo(0.95));
        if (f > last) rising = true;
        if (f < last && rising) {
          peaks++;
          rising = false;
        }
        last = f;
      }
      expect(peaks, 2);
      expect(
          c.flashAt(ThunderRules.flashSeconds + 0.1, LightStrength.strong), 0);
      // The sharp flash peaks earlier than the soft one.
      expect(c.flashAt(0.02, LightStrength.normal),
          greaterThan(LightningLook.lame.flashAt(0.02, LightStrength.normal)));
    });

    test('variants hold their ranges', () {
      expect(const CloudLook(count: 99, speed: 0).clamped().count, 16);
      expect(const CloudLook(speed: 0).clamped().speed, 2);
      // A too-large or inverted size is clamped, never thrown.
      expect(const CloudLook(size: (800, 900)).clamped().size, (600, 700));
      expect(const CloudLook(size: (30, 40)).clamped().size, (60, 60));
      expect(
          const SkyBodiesLook(glow: 0.5, sunGlow: 1.2, moonGlow: 3)
              .clamped()
              .glowOf(sun: false),
          1);
      expect(const StreamLook(count: 900).clamped().count,
          ParticleBudget.perEffect);
      expect(const SkyBodiesLook(droop: 3).clamped().droop, 1);
      expect(const RainbowLook(pale: 1).clamped().pale, 0.9);
      expect(
          const MagicGlowLook(colours: [], cycleHz: 3).clamped().cycleHz, 0.5);
    });

    test('a changing magic glow walks around its colours by hue', () {
      const look = MagicGlowLook(
          colours: [0xFFFF0000, 0xFF00FF00, 0xFF0000FF], cycleHz: 0.5);
      expect(look.colourAt(0), 0xFFFF0000);
      expect(look.colourAt(2), 0xFF00FF00);
      final (h, _, _) = argbHsv(look.colourAt(1));
      expect(h, closeTo(60, 1));
      expect(
          const MagicGlowLook(colours: [0xFF123456]).colourAt(5), 0xFF123456);
    });
  });

  group('toolkit', () {
    test('a colour wash keeps 2–5 colours and a readable strength', () {
      final one =
          const ColourWashSpec(colours: [0xFFFF0000], strength: 2).clamped();
      expect(one.colours, [0xFFFF0000, 0xFFFF0000]);
      expect(one.strength, ColourWashSpec.maxStrength(WashBlend.tint));
      final many = const ColourWashSpec(
              colours: [1, 2, 3, 4, 5, 6, 7], blend: WashBlend.shade, speed: 99)
          .clamped();
      expect(many.colours, hasLength(5));
      expect(many.speed, 12);
      const pulse = ColourWashSpec(
          colours: [0xFFFF0000, 0xFF0000FF],
          motion: WashMotion.pulse,
          strength: 0.4,
          speed: 6);
      for (var t = 0.0; t < 20; t += 0.5) {
        expect(pulse.strengthAt(t),
            inInclusiveRange(0.4 * 0.55 - 1e-9, 0.4 + 1e-9));
      }
      expect(const ColourWashSpec(colours: [1, 2]).shiftAt(10), 0);
    });

    test('custom particles hold their ranges and the per-effect cap', () {
      final wild = const ParticleSpec(
          shape: ToolkitShape.sprite,
          rate: 500,
          speed: 5000,
          size: 400,
          reach: 99999,
          colours: [1, 2, 3, 4, 5, 6]).clamped();
      expect(wild.speed, ParticleSpec.speedRange.max);
      expect(wild.rate, ParticleSpec.rateRange.max);
      expect(wild.size, ParticleSpec.maxSpriteSize);
      expect(wild.colours, hasLength(5));
      expect(wild.alive, lessThanOrEqualTo(ParticleBudget.perEffect));
      expect(const ParticleSpec(speed: 100, reach: 300).life, 3);
      expect(const ParticleSpec(lifetime: 99).clamped().life, 10);
      expect(const ParticleSpec(rate: 10, burst: true).alive, 10);
    });

    test('custom particles fly toward their target', () {
      const spec = ParticleSpec(at: (x: 0.2, y: 0.5), toward: (x: 0.8, y: 0.5));
      expect(spec.heading(), closeTo(0, 1e-9));
      expect(const ParticleSpec(source: ParticleSource.edgeTop).heading(), 90);
      expect(const ParticleSpec(directionDeg: 135).heading(), 135);
    });
  });

  group('components', () {
    testWithGame<FlameGame>(
        'custom particles stay within the shared budget', FlameGame.new,
        (game) async {
      final budget = ParticleBudget();
      final fields = [
        for (var i = 0; i < 3; i++)
          customParticles(
              const ParticleSpec(
                  shape: ToolkitShape.heart, rate: 60, reach: 1600),
              budget: budget,
              seed: i),
      ];
      for (final f in fields) {
        await game.ensureAdd(f);
      }
      await run(game, 3);
      expect(budget.used, lessThanOrEqualTo(ParticleBudget.defaultTotal));
      for (final f in fields) {
        expect(f.alive, lessThanOrEqualTo(ParticleBudget.perEffect));
      }
      renderOnce(game);
    });

    testWithGame<FlameGame>(
        'a sprite becomes the particles\' cut-out', FlameGame.new,
        (game) async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawCircle(const ui.Offset(32, 32), 30,
          ui.Paint()..color = const ui.Color(0xFFFF8800));
      final image = await recorder.endRecording().toImage(64, 64);
      final budget = ParticleBudget();
      final field = customParticles(
          const ParticleSpec(shape: ToolkitShape.sprite, rate: 10, burst: true),
          budget: budget,
          sprite: (image: image, source: const ui.Rect.fromLTWH(0, 0, 64, 64)));
      await game.ensureAdd(field);
      await run(game, 0.5);
      expect(field.alive, 10);
      renderOnce(game);
    });

    test('cloud and stream variants are recipes of the one renderer', () {
      final storm = cloudRecipe(const CloudLook(speed: 90, count: 10));
      expect(storm.velocity.$1, 90);
      expect(storm.count, 10);
      final grey = cloudRecipe(const CloudLook(speed: 6));
      expect(grey.life.$1, greaterThan(storm.life.$1));
      final downpour = streamRecipe(
          EffectKind.rain,
          const StreamLook(count: 150, speed: 1.5, slantDeg: 20),
          EffectStyle.paper);
      expect(downpour.velocity.$1, greaterThan(0));
      expect(downpour.count, 150);
      final base = recipeFor(EffectKind.rain, EffectStyle.paper);
      expect(downpour.life.$1, lessThan(base.life.$1));
    });

    testWithGame<FlameGame>(
        'the variant lightning plays, darkens the sky and ends', FlameGame.new,
        (game) async {
      final shakes = <double>[];
      final thunder = ThunderFlash(
        lightning: const LightningLook(
            shape: BoltShape.forked, branches: 2, darkSky: 0.3, sharp: true),
        bolt: const ui.Offset(1000, 20),
        onShake: shakes.add,
      );
      await game.ensureAdd(thunder);
      await run(game, 0.05);
      expect(thunder.darkSky, greaterThan(0));
      expect(thunder.flash, greaterThan(0));
      renderOnce(game);
      await run(game, 0.3);
      renderOnce(game);
      await run(game, 2.5);
      expect(thunder.isMounted, isFalse);
      expect(shakes.last, 0);
    });

    testWithGame<FlameGame>(
        'the sheet lightning has no bolt but flashes', FlameGame.new,
        (game) async {
      final thunder = ThunderFlash(
          lightning: const LightningLook(shape: BoltShape.none),
          bolt: const ui.Offset(900, 20));
      await game.ensureAdd(thunder);
      await run(game, 0.04);
      expect(thunder.flash, greaterThan(0));
      renderOnce(game);
    });

    testWithGame<FlameGame>(
        'the glowing rainbow, the magic glow and the colour wash draw',
        FlameGame.new, (game) async {
      final rainbow = PaperRainbow(
          look: const RainbowLook(glow: 0.8, twoArcs: true, pale: 0.2));
      final magic = MagicGlow(
          look: const MagicGlowLook(
              colours: [0xFFFF7FC8, 0xFF7FC8FF], cycleHz: 0.25, sparkles: 1),
          box: const ui.Rect.fromLTWH(800, 500, 200, 360));
      final wash = ColourWash(
          spec: const ColourWashSpec(
              colours: [0xFFFF7A3D, 0xFFFFC46B, 0xFFB06CC9],
              region: WashRegion.sky,
              motion: WashMotion.cycle,
              speed: 12));
      final target = ColourWash(
          spec: const ColourWashSpec(
              colours: [0xFF7FC8FF, 0xFFFFFFFF],
              region: WashRegion.target,
              target: (x: 0.5, y: 0.6),
              blend: WashBlend.glow));
      await game.ensureAdd(rainbow);
      await game.ensureAdd(magic);
      await game.ensureAdd(wash);
      await game.ensureAdd(target);
      await run(game, 2.2);
      expect(rainbow.level, 1);
      expect(magic.colourNow, isNot(0xFFFF7FC8));
      expect(wash.coloursAt(2.5), isNot(wash.spec.colours));
      renderOnce(game);
      rainbow.stop();
      magic.stop();
      wash.stop();
      target.stop();
      await run(game, 2.2);
      expect(wash.isMounted, isFalse);
    });

    testWithGame<FlameGame>(
        'the corner sky takes the boring look: small bodies, drooping rays',
        FlameGame.new, (game) async {
      final sky = CornerSky(
        time: SkyTime.day,
        sky: (sun: true, moon: false, stars: 0, right: false),
        bodies: const SkyBodiesLook(sunScale: 0.6, rays: 5, droop: 1),
        glowScale: const GlowScale(reach: 0.2, core: 1, colour: 0.4),
        bodyPosition: const ui.Offset(120, 420),
      );
      await game.ensureAdd(sky);
      await run(game, 1.8);
      expect(sky.bodyAt, const ui.Offset(120, 420));
      expect(sky.bodyDrawn, closeTo(CornerSky.bodySize * 0.6, 1e-9));
      final glow = sky.children.whereType<LightGlow>().single;
      expect(glow.look.rayCount, 5);
      expect(glow.look.droop, 1);
      renderOnce(game);
    });

    testWithGame<FlameGame>(
        'the grade eases toward the looks\' grade and the sky grade',
        FlameGame.new, (game) async {
      final grade = StageGrade()
        ..look = const LookGrade(warm: 1.3, split: 0.2, vignette: 0.4)
        ..sky = const SkyGrade(colour: 0xFFFF9A5A, amount: 0.4);
      await game.ensureAdd(grade);
      expect(grade.active, isFalse);
      await run(game, 0.1);
      expect(grade.looks.warm, inExclusiveRange(1, 1.3));
      expect(grade.active, isTrue);
      await run(game, 1);
      expect(grade.looks.vignette, 0.4);
      expect(grade.looks.sky, 0.4);
      renderOnce(game);
    });
  });
}
