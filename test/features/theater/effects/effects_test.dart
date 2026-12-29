// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_palette.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_variants.dart';
import 'package:kritzel_theater/features/theater/effects/domain/stage_detail.dart';
import 'package:kritzel_theater/features/theater/weather/domain/weather_recipes.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/lit_particles.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/figure_effects.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/paper_particles.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/stage_effects.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_light.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/weather_atlas.dart';

const _stage =
    ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);

const _figureKinds = [
  EffectKind.bow,
  EffectKind.stretch,
  EffectKind.squash,
  EffectKind.tilt,
  EffectKind.shake,
  EffectKind.wobble,
  EffectKind.hop,
  EffectKind.fallOver,
  EffectKind.grow,
  EffectKind.shrink,
  EffectKind.spin,
];

/// Advances [game] by [seconds] in 60 fps frames.
Future<void> run(FlameGame game, double seconds) async {
  var left = seconds;
  while (left > 1e-9) {
    final dt = math.min(1 / 60, left);
    game.update(dt);
    left -= dt;
    await Future<void>.delayed(Duration.zero);
  }
}

/// Draws [game] once into a picture (exercises every render path).
void renderOnce(FlameGame game) {
  final recorder = ui.PictureRecorder();
  game.render(ui.Canvas(recorder));
  recorder.endRecording().dispose();
}

FlameGame newGame() => FlameGame();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('palette', () {
    final drawing = [
      (argb: 0xFF2E7D32, share: 0.5), // green
      (argb: 0xFF1E3A8A, share: 0.3), // dark blue
      (argb: 0xFFF9A825, share: 0.2), // yellow
    ];

    test('a sparkle takes the drawing\'s lightest strong colour and gold', () {
      final palette = effectPalette(EffectKind.sparkle, drawing);
      expect(palette, contains(FallbackColours.gold));
      expect(palette.first, isNot(FallbackColours.gold));
    });

    test('night leans toward the drawing\'s blue, rain takes it', () {
      final night = effectPalette(EffectKind.night, drawing).first;
      expect(night & 0xFF, greaterThan((night >> 16) & 0xFF)); // blue over red
      expect(effectPalette(EffectKind.rain, drawing).first,
          isNot(FallbackColours.rainBlue));
    });

    test('paper (no colours) gets the fallback palette', () {
      expect(effectPalette(EffectKind.rain, const []).first,
          FallbackColours.rainBlue);
      expect(effectPalette(EffectKind.night, const []).first,
          FallbackColours.nightBlue);
      expect(effectPalette(EffectKind.wind, const []), FallbackColours.leaves);
    });

    test('a spooky mood darkens every colour', () {
      final cheerful = effectPalette(EffectKind.day, const []);
      final spooky = effectPalette(EffectKind.day, const [],
          mood: EffectMood.spookyButKind);
      int sum(int argb) =>
          ((argb >> 16) & 0xFF) + ((argb >> 8) & 0xFF) + (argb & 0xFF);
      for (var i = 0; i < cheerful.length; i++) {
        expect(sum(spooky[i]), lessThan(sum(cheerful[i])));
      }
    });
  });

  group('lit particles (plan weather-renderers)', () {
    // The weathers of the plan's acceptance: (name, kind, recipe).
    final weathers = <(String, EffectKind, LitRecipe)>[
      (
        'rain',
        EffectKind.rain,
        LitRecipes.rain(const StreamLook(count: 150, slant: 0.07))
      ),
      (
        'drizzle',
        EffectKind.rain,
        LitRecipes.rain(const StreamLook(
            count: 90, speed: 0.6, streak: 0.7, slant: 0.04, splash: false))
      ),
      (
        'downpour',
        EffectKind.rain,
        LitRecipes.rain(const StreamLook(
            count: 150, speed: 1.3, streak: 1.2, slant: 0.18, glint: 0.03))
      ),
      (
        'storm rain',
        EffectKind.rain,
        LitRecipes.rain(
            const StreamLook(count: 150, speed: 1.4, streak: 1.3, slant: 0.34))
      ),
      (
        'hail',
        EffectKind.rain,
        LitRecipes.hail(const StreamLook(count: 90, slant: 0.08))
      ),
      ('snow', EffectKind.snow, LitRecipes.snow(const StreamLook(count: 140))),
      (
        'flurry',
        EffectKind.snow,
        LitRecipes.snow(const StreamLook(count: 60, speed: 1.3, sway: 1.6))
      ),
    ];

    for (final (name, kind, recipe) in weathers) {
      for (final detail in const [
        DetailBudget.full,
        DetailBudget.lean,
        DetailBudget.minimal
      ]) {
        testWithGame<FlameGame>(
            '$name at ${detail.level.name}: counts, layers and the cap',
            newGame, (game) async {
          final effects = StageEffects()..detail = detail;
          await game.ensureAddAll([effects.back, effects.front]);
          final added = effects.play(EffectLook(kind: kind, intensity: 1),
              recipe: recipe, tint: 0);
          await run(game, 3);
          renderOnce(game);
          final fields = added.whereType<LitParticles>().toList();
          expect(fields, isNotEmpty);
          final want = recipe.countAt(detail);
          final targets = fields.fold<int>(0, (n, f) => n + f.target);
          expect(targets, closeTo(want, 1),
              reason: 'the parts add up to the count (each part rounds)');
          expect(want, lessThanOrEqualTo(ParticleBudget.perEffect));
          final alive = fields.fold<int>(0, (n, f) => n + f.alive);
          expect(alive, greaterThan(want * 0.5));
          expect(alive, lessThanOrEqualTo(targets));
          expect(effects.budget.used, alive);
          // The far layer falls behind the figures (rain and snow have three layers).
          final behind = recipe.layers.any((l) => l.behind);
          expect(effects.back.children.whereType<LitParticles>().isNotEmpty,
              behind);
          // Splashes only at the full level.
          final splashes = fields.fold<int>(0, (n, f) => n + f.splashes);
          if (detail.level != StageDetail.full || !recipe.splash) {
            expect(splashes, 0);
          }
          effects.stop(kind);
          await run(game, 0.5);
          expect(fields.every((f) => !f.isMounted), isTrue);
          expect(effects.budget.used, 0);
        });
      }
    }

    test('rain counts follow the detail level: 150, 90, 53', () {
      final rain = LitRecipes.rain(const StreamLook(count: 150));
      expect([
        for (final d in const [
          DetailBudget.full,
          DetailBudget.lean,
          DetailBudget.minimal
        ])
          rain.countAt(d)
      ], [
        150,
        90,
        53
      ]);
    });

    testWithGame<FlameGame>(
        'a rain splashes where it lands at full detail', newGame, (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      final added = effects.play(EffectLook(kind: EffectKind.rain),
          recipe: LitRecipes.rain(const StreamLook(count: 150, slant: 0.07)),
          tint: 0);
      var most = 0;
      for (var i = 0; i < 20; i++) {
        await run(game, 0.1);
        most = math.max(
            most,
            added
                .whereType<LitParticles>()
                .fold<int>(0, (n, f) => n + f.splashes));
      }
      expect(most, greaterThan(0));
    });

    testWithGame<FlameGame>(
        'the rain takes the rig\'s sky and the flash', newGame, (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      effects.light = const ParticleLight(sky: 0xFF203060, darkness: 0.9);
      final added = effects.play(EffectLook(kind: EffectKind.rain),
          recipe: LitRecipes.rain(const StreamLook(count: 150)), tint: 0);
      await run(game, 0.5);
      final near = added.whereType<LitParticles>().last;
      final dark = near.debugColours(0).first & 0xFFFFFF;
      var flash = 0.0;
      effects.flash = () => flash;
      flash = 0.8;
      await run(game, 0.05);
      final lit = near.debugColours(0).first & 0xFFFFFF;
      int sum(int c) => ((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF);
      expect(sum(lit), greaterThan(sum(dark)));
    });

    test(
        'no lit field draws with an advanced blend (screen through drawRawAtlas '
        'drew nothing on the Android emulator\'s Impeller)', () {
      final atlas = WeatherAtlas.build();
      addTearDown(atlas.dispose);
      const look = StreamLook(count: 150);
      for (final recipe in [
        LitRecipes.rain(look),
        LitRecipes.hail(look),
        LitRecipes.snow(look),
        LitRecipes.sparks(),
        LitRecipes.sparkle(),
        LitRecipes.fog(1),
      ]) {
        final field = LitParticles(
            recipe: recipe,
            area: _stage,
            atlas: atlas,
            light: () => const ParticleLight());
        expect(field.blendMode,
            isIn(const [ui.BlendMode.plus, ui.BlendMode.srcOver]),
            reason: recipe.kind.name);
      }
    });

    for (final factor in [1.0, 3.0]) {
      testWithGame<FlameGame>(
          'a rain streak (exposure × $factor) is drawn as wide as its size, as long as its '
          'exposure and starts clear (too thin to see on a device before)',
          newGame, (game) async {
        final effects = StageEffects();
        await game.ensureAddAll([effects.back, effects.front]);
        final recipe = LitRecipes.rain(StreamLook(count: 150, streak: factor));
        final added = effects.play(
            EffectLook(kind: EffectKind.rain, intensity: 1),
            recipe: recipe,
            tint: 0);
        await run(game, 0.5);
        // The front part's first layer is the middle one (size 1, speed 1).
        final middle = added.whereType<LitParticles>().last;
        final t = middle.debugTransforms(0);
        final rects = middle.debugRects(0);
        expect(t, isNotEmpty);
        final exposure = LitRecipes.exposure * factor;
        var streaks = 0;
        for (var k = 0; k < t.length ~/ 4; k++) {
          final r = ui.Rect.fromLTRB(rects[k * 4], rects[k * 4 + 1],
              rects[k * 4 + 2], rects[k * 4 + 3]);
          final cells = WeatherAtlas.streakCells
              .where((c) => c.left == r.left && c.bottom == r.bottom);
          if (cells.isEmpty) continue; // a splash
          streaks++;
          final scale =
              math.sqrt(t[k * 4] * t[k * 4] + t[k * 4 + 1] * t[k * 4 + 1]);
          final width = scale * r.width * WeatherAtlas.streakCore;
          final length = scale * r.height;
          // Wider than its size only where the longest streak would fall short.
          expect(width,
              factor == 1 ? closeTo(1.5, 0.01) : greaterThanOrEqualTo(1.49));
          // (± a little for the slant, which makes a drop a bit faster than its fall)
          expect(
              length,
              inInclusiveRange(
                  LitRecipes.rainSpeed * 0.85 * exposure * 0.97 - 1,
                  LitRecipes.rainSpeed * 1.15 * exposure * 1.03 + 1));
          // The cut keeps at least half of its cell's fade.
          expect(r.height, greaterThanOrEqualTo(cells.single.height / 2));
        }
        expect(streaks, greaterThan(0));
      });
    }

    testWithGame<FlameGame>(
        'the crayon style draws the weather the same as paper', newGame,
        (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      final paper = effects
          .play(EffectLook(kind: EffectKind.snow, style: EffectStyle.paper));
      final crayon = effects
          .play(EffectLook(kind: EffectKind.snow, style: EffectStyle.crayon));
      expect(paper.map((c) => c.runtimeType), crayon.map((c) => c.runtimeType));
      expect(crayon.whereType<PaperParticles>(), isEmpty);
    });

    testWithGame<FlameGame>('clouds draw nothing but count as playing', newGame,
        (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      final added = effects.play(EffectLook(kind: EffectKind.clouds));
      await run(game, 0.5);
      expect(added.whereType<PositionComponent>(), isEmpty);
      expect(effects.particles, 0);
      expect(effects.playing, {EffectKind.clouds});
    });

    testWithGame<FlameGame>('effects share the total cap', newGame,
        (game) async {
      final effects = StageEffects(budget: ParticleBudget(total: 200));
      await game.ensureAddAll([effects.back, effects.front]);
      final rain = effects.play(EffectLook(kind: EffectKind.rain), tint: 0);
      final snow = effects.play(EffectLook(kind: EffectKind.snow), tint: 0);
      await run(game, 3);
      int alive(List<Component> added) =>
          added.whereType<LitParticles>().fold(0, (n, f) => n + f.alive);
      expect(effects.budget.used, lessThanOrEqualTo(200));
      expect(alive(rain) + alive(snow), effects.budget.used);
    });

    testWithGame<FlameGame>(
        'under reduced motion a few particles stand still', newGame,
        (game) async {
      final effects = StageEffects()..reduceMotion = true;
      await game.ensureAddAll([effects.back, effects.front]);
      final added = effects.play(EffectLook(kind: EffectKind.snow), tint: 0);
      await run(game, 0.5);
      renderOnce(game);
      final fields = added.whereType<LitParticles>().toList();
      for (final f in fields) {
        expect(f.alive, lessThanOrEqualTo(LitParticles.stillCount));
      }
      final before = [for (final f in fields) f.debugTransforms(0).join(',')];
      await run(game, 1);
      renderOnce(game);
      expect([for (final f in fields) f.debugTransforms(0).join(',')], before);
    });

    testWithGame<FlameGame>(
        'a sparkle bursts as light and ends by itself', newGame, (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      final added = effects.play(EffectLook(kind: EffectKind.sparkle));
      final field = added.single as LitParticles;
      expect(field.blendMode, ui.BlendMode.plus);
      await run(game, 0.3);
      renderOnce(game);
      expect(field.alive, greaterThan(0));
      expect(effects.bursting, isTrue);
      await run(game, 3);
      expect(field.isMounted, isFalse);
      expect(effects.budget.used, 0);
    });

    testWithGame<FlameGame>('wind keeps its paper leaves', newGame,
        (game) async {
      final field = PaperParticles(
        look: EffectLook(
            kind: EffectKind.wind,
            intensity: 1,
            duration: const Duration(seconds: 2)),
        recipe: recipeFor(EffectKind.wind, EffectStyle.paper),
        area: _stage,
      );
      await game.ensureAdd(field);
      await run(game, 0.5);
      renderOnce(game);
      expect(field.alive, greaterThan(0));
      await run(game, 4);
      expect(field.isMounted, isFalse);
    });
  });

  group('lights', () {
    for (final kind in [EffectKind.night, EffectKind.day, EffectKind.light]) {
      for (final style in EffectStyle.values) {
        testWithGame<FlameGame>('$kind ($style) fades in and out', newGame,
            (game) async {
          final look = EffectLook(kind: kind, style: style);
          final light = StageLight(look: look);
          await game.ensureAdd(light);
          await run(game, 3);
          renderOnce(game);
          expect(light.level, 1);
          light.stop();
          await run(game, 3);
          expect(light.isMounted, isFalse);
        });
      }
    }

    for (final kind in [EffectKind.night, EffectKind.light]) {
      testWidgets(
          '$kind draws the same flat tint in crayon style as in paper (plan '
          'lights-quick-wins: no hatching shader)', (tester) async {
        Future<List<int>> pixels(EffectStyle style) async {
          final light = StageLight(look: EffectLook(kind: kind, style: style))
            ..level = 1;
          final recorder = ui.PictureRecorder();
          light.render(ui.Canvas(recorder));
          final image = await tester
              .runAsync(() => recorder.endRecording().toImage(160, 90));
          final bytes = await tester.runAsync(() => image!.toByteData());
          image!.dispose();
          return bytes!.buffer.asUint8List().toList();
        }

        final paper = await pixels(EffectStyle.paper);
        expect(await pixels(EffectStyle.crayon), paper);
        expect(paper.any((b) => b != 0), isTrue);
      });
    }

    test('a stronger or spookier night is darker', () {
      double dark(double intensity, EffectMood mood) => StageLight(
              look: EffectLook(
                  kind: EffectKind.night, intensity: intensity, mood: mood))
          .darkness;
      expect(dark(1, EffectMood.calm), greaterThan(dark(0.2, EffectMood.calm)));
      expect(dark(0.6, EffectMood.spookyButKind),
          greaterThan(dark(0.6, EffectMood.cheerful)));
    });
  });

  group('rules', () {
    test(
        'a light replaces every light, weather its own kind, a sparkle nothing',
        () {
      const lights = {EffectKind.night, EffectKind.day, EffectKind.light};
      for (final light in lights) {
        expect(replacedBy(light), lights);
      }
      for (final weather in [
        EffectKind.rain,
        EffectKind.wind,
        EffectKind.clouds,
        EffectKind.snow,
      ]) {
        expect(replacedBy(weather), {weather});
      }
      expect(replacedBy(EffectKind.sparkle), isEmpty);
      expect(() => replacedBy(EffectKind.bow), throwsArgumentError);
    });

    test('the budget lends up to its total and takes back what is given', () {
      final budget = ParticleBudget(total: 2);
      expect(
          [budget.take(), budget.take(), budget.take()], [true, true, false]);
      budget.give(5);
      expect(budget.used, 0);
      expect(ParticleBudget.defaultTotal, 300);
      expect(ParticleBudget.perEffect, 150);
    });
  });

  group('stage effects', () {
    testWithGame<FlameGame>('a new light replaces the old one', newGame,
        (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      final night = effects.play(EffectLook(kind: EffectKind.night));
      await run(game, 2);
      effects.play(EffectLook(kind: EffectKind.day));
      await run(game, 0.1);
      expect(night.whereType<Fading>().every((c) => c.stopping), isTrue);
      expect(effects.playing, {EffectKind.day});
      await run(game, 3);
      expect(night.every((c) => !c.isMounted), isTrue);
    });

    testWithGame<FlameGame>(
        'a night and a day add no sun, moon or stars (lights-quick-wins)',
        newGame, (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      for (final kind in [EffectKind.night, EffectKind.day]) {
        effects.play(EffectLook(kind: kind));
        effects.play(EffectLook(kind: kind), light: false);
        await run(game, 0.1);
        expect(effects.back.children, isEmpty, reason: '$kind');
        expect(effects.playing, {kind});
      }
    });

    testWithGame<FlameGame>(
        'a lasting effect with a duration ends as a whole', newGame,
        (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      final rain = effects.play(EffectLook(
          kind: EffectKind.rain, duration: const Duration(seconds: 2)));
      final night = effects.play(EffectLook(
          kind: EffectKind.night, duration: const Duration(seconds: 2)));
      await run(game, 1);
      expect(effects.playing, {EffectKind.rain, EffectKind.night});
      await run(game, 1.2);
      expect(effects.playing, isEmpty);
      expect([...rain, ...night].whereType<Fading>().every((c) => c.stopping),
          isTrue);
      await run(game, 4);
      expect([...rain, ...night].every((c) => !c.isMounted), isTrue);
    });

    testWithGame<FlameGame>(
        'a replaced effect is not ended by the old duration', newGame,
        (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      effects.play(EffectLook(
          kind: EffectKind.night, duration: const Duration(seconds: 1)));
      await run(game, 0.5);
      effects.play(EffectLook(kind: EffectKind.night));
      await run(game, 1);
      expect(effects.playing, {EffectKind.night});
    });

    testWithGame<FlameGame>(
        'weather stacks; the same kind replaces itself', newGame, (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      final first = effects.play(EffectLook(kind: EffectKind.rain));
      effects.play(EffectLook(kind: EffectKind.wind));
      await run(game, 1);
      effects.play(EffectLook(kind: EffectKind.rain));
      await run(game, 0.1);
      expect(effects.playing, {EffectKind.rain, EffectKind.wind});
      await run(game, 2);
      expect(first.every((c) => !c.isMounted), isTrue);
    });

    testWithGame<FlameGame>(
        'the worst combination stays under the total cap and stops', newGame,
        (game) async {
      final effects = StageEffects();
      await game.ensureAddAll([effects.back, effects.front]);
      for (final kind in [
        EffectKind.night,
        EffectKind.rain,
        EffectKind.snow,
        EffectKind.wind,
        EffectKind.clouds,
        EffectKind.sparkle,
      ]) {
        effects.play(EffectLook(kind: kind, intensity: 1));
      }
      for (var i = 0; i < 60; i++) {
        await run(game, 0.1);
        expect(
            effects.particles, lessThanOrEqualTo(ParticleBudget.defaultTotal));
      }
      renderOnce(game);
      effects.stopAll();
      await run(game, 3);
      expect(effects.front.children, isEmpty);
      expect(effects.back.children, isEmpty);
      expect(effects.particles, 0);
    });
  });

  group('figure effects', () {
    final art = Vector2(200, 300);
    FigureEffectLayer layer() =>
        FigureEffectLayer(artSize: art, position: Vector2(800, 700), children: [
          RectangleComponent(size: art, anchor: Anchor.bottomCenter),
        ]);

    for (final kind in _figureKinds) {
      testWithGame<FlameGame>('$kind runs to its end', newGame, (game) async {
        final figure = layer();
        await game.ensureAdd(figure);
        var done = false;
        figure
            .play(EffectLook(kind: kind, intensity: 1))
            .then((_) => done = true);
        await run(
            game, FigureEffectLayer.secondsOf(EffectLook(kind: kind)) / 2);
        expect(done, isFalse);
        expect(figure.atRest, isFalse, reason: 'moves halfway');
        await run(game, 3);
        expect(done, isTrue);
        expect(figure.atRest, !kind.keepsPose);
      });
    }

    testWithGame<FlameGame>('a bow turns about the feet', newGame,
        (game) async {
      final figure = layer();
      await game.ensureAdd(figure);
      figure.play(EffectLook(kind: EffectKind.bow, intensity: 1));
      await run(game, 0.6);
      expect(figure.pose.angle, greaterThan(0.3));
      final feet = figure.positionOf(Vector2.zero());
      expect(feet.x, closeTo(800, 1e-6));
      expect(feet.y, closeTo(700, 1e-6));
    });

    testWithGame<FlameGame>(
        'a fall over to the left lies on its side about the left foot', newGame,
        (game) async {
      final figure = layer();
      await game.ensureAdd(figure);
      await _play(game, figure,
          EffectLook(kind: EffectKind.fallOver, directionDeg: 180));
      expect(figure.pose.angle, closeTo(-math.pi / 2, 1e-6));
      final leftFoot = figure.positionOf(Vector2(-100, 0));
      expect(leftFoot.x, closeTo(700, 1e-6));
      expect(leftFoot.y, closeTo(700, 1e-6));
      // Getting up.
      final up = figure.reset();
      await run(game, 1);
      await up;
      expect(figure.atRest, isTrue);
      expect(figure.position, Vector2(800, 700));
    });

    testWithGame<FlameGame>(
        'a one-shot after a kept pose blends from it instead of jumping',
        newGame, (game) async {
      final figure = FigureEffectLayer(
          artSize: Vector2(200, 300), position: Vector2(800, 700));
      await game.ensureAdd(figure);
      await _play(game, figure, EffectLook(kind: EffectKind.fallOver));
      final fallen = figure.pose.angle;
      expect(fallen.abs(), greaterThan(1.4));
      final done = figure.play(EffectLook(kind: EffectKind.shake));
      game.update(1 / 60);
      // Still nearly fallen in the first frame, not snapped upright.
      expect(figure.pose.angle.abs(), greaterThan(fallen.abs() * 0.8));
      for (var i = 0; i < 120 && figure.playing != null; i++) {
        game.update(1 / 60);
      }
      await done;
      expect(figure.atRest, isTrue);
    });

    testWithGame<FlameGame>('a wide figure falls over onto its back', newGame,
        (game) async {
      final figure = FigureEffectLayer(
          artSize: Vector2(300, 200), position: Vector2(800, 700));
      await game.ensureAdd(figure);
      await _play(game, figure, EffectLook(kind: EffectKind.fallOver));
      expect(figure.pose.angle, closeTo(math.pi, 1e-6));
      // Upside down in its own box: the middle stays, the feet are up.
      final middle = figure.positionOf(Vector2(0, -100));
      expect(middle.x, closeTo(800, 1e-6));
      expect(middle.y, closeTo(600, 1e-6));
      expect(figure.positionOf(Vector2.zero()).y, closeTo(500, 1e-6));
    });

    testWithGame<FlameGame>(
        'under reduced motion one-shots don\'t move, poses are taken at once',
        newGame, (game) async {
      final figure = layer()..reduceMotion = true;
      await game.ensureAdd(figure);
      var done = false;
      figure.play(EffectLook(kind: EffectKind.shake)).then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isTrue);
      expect(figure.atRest, isTrue);
      await _play(
          game, figure, EffectLook(kind: EffectKind.grow, intensity: 1));
      expect(figure.pose.sx, closeTo(1.5, 1e-9));
    });

    testWithGame<FlameGame>('a new effect ends the running one', newGame,
        (game) async {
      final figure = layer();
      await game.ensureAdd(figure);
      var first = false;
      figure
          .play(EffectLook(kind: EffectKind.wobble))
          .then((_) => first = true);
      await run(game, 0.3);
      figure.play(EffectLook(kind: EffectKind.hop));
      await Future<void>.delayed(Duration.zero);
      expect(first, isTrue);
      expect(figure.playing, EffectKind.hop);
    });

    test('a sparkle is not a figure effect', () {
      expect(() => layer().play(EffectLook(kind: EffectKind.sparkle)),
          throwsArgumentError);
    });
  });
}

Future<void> _play(
    FlameGame game, FigureEffectLayer figure, EffectLook look) async {
  final done = figure.play(look);
  await run(game, FigureEffectLayer.secondsOf(look) + 0.1);
  await done;
}
