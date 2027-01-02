// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_variants.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/look_grade.dart';
import 'package:kritzel_theater/features/theater/effects/domain/look_style.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_sources.dart';
import 'package:kritzel_theater/features/theater/effects/domain/toolkit.dart';
import 'package:kritzel_theater/features/theater/weather/domain/weather_recipes.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/colour_wash.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/bow_ramps.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/light_bow.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_paper.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/stage_effects.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/magic_glow.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_grade.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/variant_recipes.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/weather_atlas.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/weather_extras.dart';

import 'image_draw_recorder.dart';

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

    test('colours round-trip through hue, saturation and value', () {
      for (final c in [0xFFFF0000, 0xFF33AA66, 0xFF6C6FD1, 0xFFFFFFFF]) {
        final (h, s, v) = argbHsv(c);
        expect(hsvArgb(h, s, v), c);
      }
      expect(saturateArgb(0xFFFF0000, 0) & 0xFF, closeTo(54, 1));
    });
  });

  group('times of day', () {
    test('the night strengths scale the night ambient, the floor holds', () {
      expect(
          NightStrength.soft.factor, greaterThan(NightStrength.normal.factor));
      expect(
          NightStrength.strong.factor, lessThan(NightStrength.normal.factor));
      const night = TimeLook(
          sky: 0xFF2B3870, ground: 0xFF3A4A84, isNight: true, order: 0);
      final soft =
          rigOf(night, WeatherLook.clear, strength: NightStrength.soft);
      final strong =
          rigOf(night, WeatherLook.clear, strength: NightStrength.strong);
      expect(soft.darkness, lessThan(strong.darkness));
      // A pencil-black night is lifted to the floor.
      const black =
          TimeLook(sky: 0xFF000000, ground: 0xFF000000, isNight: true);
      final lifted =
          rigOf(black, WeatherLook.clear, strength: NightStrength.strong);
      expect(
          lumaOf(lifted.sky), greaterThanOrEqualTo(minAmbientLuminance - 0.01));
      expect(
          rigOf(TimeLook.neutral, WeatherLook.clear,
                  strength: NightStrength.normal)
              .darkness,
          0);
      const spooky = LookGrade(level: 0.9, vignette: 0.5);
      expect(spooky.atNight(0).level, 0.9);
      expect(spooky.atNight(1).level, 1);
      expect(spooky.atNight(1).vignette, closeTo(0.15, 1e-9));
    });

    test('the glows of the time stay as they were', () {
      expect(timeGlow(const TimeLook(moon: 1.6), LightSourceKind.moon), 1.6);
      expect(timeGlow(const TimeLook(lamps: 0.5), LightSourceKind.candle), 0.5);
    });
  });

  group('looks and variants', () {
    test('the boring glow is tiny and pale', () {
      final sun = glowFor(LightSourceKind.sun, time: SkyTime.day);
      final boring =
          scaledGlow(sun, const GlowScale(reach: 0.2, core: 1, colour: 0.4));
      expect(boring.reach, closeTo(sun.reach * 0.2, 1e-9));
      expect(boring.core, closeTo(0.95, 1e-9));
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
      expect(const SkyBodiesLook(starSize: 9).clamped().starSize, 2.5);
      expect(const BowLook(pale: 1).clamped().pale, 0.9);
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
      final effects = StageEffects();
      final fields = [
        for (var i = 0; i < 3; i++)
          customLitLook(
              const ParticleSpec(
                  shape: ToolkitShape.heart, rate: 60, reach: 1600),
              effects,
              seed: i) as LitPaper,
      ];
      for (final f in fields) {
        await game.ensureAdd(f);
      }
      await run(game, 3);
      expect(
          effects.budget.used, lessThanOrEqualTo(ParticleBudget.defaultTotal));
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
      final field = customLitLook(
          const ParticleSpec(shape: ToolkitShape.sprite, rate: 10, burst: true),
          StageEffects(),
          sprite: (
            image: image,
            source: const ui.Rect.fromLTWH(0, 0, 64, 64)
          )) as LitPaper;
      await game.ensureAdd(field);
      await run(game, 0.5);
      expect(field.alive, 10);
      renderOnce(game);
    });

    test('clouds darken the sky by their shade; streams are lit recipes', () {
      expect(const CloudLook(shade: 0.06).skyBand, closeTo(0.178, 1e-3));
      expect(const CloudLook(shade: 0.3).skyBand, closeTo(0.49, 1e-3));
      expect(const CloudLook(shade: 0.5).skyBand, 0.5);
      final downpour = LitRecipes.rain(
          const StreamLook(count: 150, speed: 1.3, slant: 0.18, streak: 1.2));
      final rain = LitRecipes.rain(const StreamLook(count: 150, slant: 0.07));
      expect(downpour.count, 150);
      expect(downpour.speed.$1, greaterThan(rain.speed.$1));
      expect(downpour.slant, greaterThan(rain.slant));
    });

    testWithGame<FlameGame>(
        'the forked lightning strikes with forks, flashes and ends',
        FlameGame.new, (game) async {
      final shakes = <double>[];
      final thunder = ThunderFlash(
        lightning: const LightningLook(
            shape: BoltShape.forked, branches: 2, darkSky: 0.3, sharp: true),
        onShake: shakes.add,
      );
      await game.ensureAdd(thunder);
      await run(game, 0.05);
      expect(thunder.bolt!.forks, isNotEmpty);
      expect(thunder.bolt!.forks.length, lessThanOrEqualTo(6));
      expect(thunder.shown.forks, isTrue);
      expect(thunder.flash, greaterThan(0));
      // The baked bolt is drawn added, never through a colour matrix (fix lit-figure-blends:
      // Impeller drops the blend mode of an image drawn through one).
      final canvas = ImageDrawRecorder();
      thunder.render(canvas);
      expect(canvas.paints, isNotEmpty);
      expect(canvas.matrixWithBlend, isEmpty);
      expect(
          canvas.paints.map((p) => p.blendMode).toSet(), {ui.BlendMode.plus});
      renderOnce(game);
      await run(game, 0.3);
      renderOnce(game);
      await run(game, 2.5);
      expect(thunder.isMounted, isFalse);
      expect(shakes.last, 0);
    });

    testWithGame<FlameGame>(
        'the bolt reports its flash\'s peak even when slow frames step over it '
        '(a device test at 3 fps saw only the tail)',
        FlameGame.new, (game) async {
      final thunder = ThunderFlash(
          lightning: const LightningLook(shape: BoltShape.forked, branches: 2));
      await game.ensureAdd(thunder);
      // Frames 0.4 s apart, as on CI's emulators.
      var sampled = 0.0;
      for (var i = 0; i < 4 && thunder.isMounted; i++) {
        game.update(0.4);
        sampled = math.max(sampled, thunder.flash);
      }
      expect(sampled, lessThan(0.2), reason: 'the frames miss the peak');
      expect(thunder.struck, greaterThan(0.2));
      final brightest =
          thunder.strokes.map((s) => s.brightness).reduce(math.max);
      expect(thunder.struck, closeTo(brightest * thunder.peak, 0.01));
    });

    testWithGame<FlameGame>(
        'the sheet lightning has no bolt but flashes', FlameGame.new,
        (game) async {
      final thunder =
          ThunderFlash(lightning: const LightningLook(shape: BoltShape.none));
      await game.ensureAdd(thunder);
      await run(game, 0.04);
      expect(thunder.bolt, isNull);
      expect(thunder.flash, greaterThan(0));
      renderOnce(game);
    });

    testWithGame<FlameGame>(
        'the glowing rainbow, the magic glow and the colour wash draw',
        FlameGame.new, (game) async {
      final atlas = WeatherAtlas.build();
      addTearDown(atlas.dispose);
      final ramps = BowRamps();
      addTearDown(ramps.dispose);
      final rainbow = LightBow(
          look: const BowLook(glowStrip: 0.8, secondaryLean: true, pale: 0.2),
          atlas: atlas,
          ramps: ramps,
          rig: () => LightRig.asDrawn,
          picture: () => const ui.Rect.fromLTWH(0, 0, 1600, 900));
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
      expect(rainbow.strength, greaterThan(0.9));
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
        'the grade eases toward the looks\' grade and the rig', FlameGame.new,
        (game) async {
      const rig = LightRig(sky: 0xFFB0B8D0, ground: 0xFFC0C8D8);
      final grade = StageGrade()
        ..look = const LookGrade(warm: 1.3, split: 0.2, vignette: 0.4)
        ..rig = rig;
      await game.ensureAdd(grade);
      expect(grade.active, isFalse);
      await run(game, 0.1);
      expect(grade.looks.warm, inExclusiveRange(1, 1.3));
      expect(grade.active, isTrue);
      await run(game, 1);
      expect(grade.looks.vignette, 0.4);
      await run(game, 0.2);
      expect(grade.shownRig, rig);
      renderOnce(game);
    });
  });
}
