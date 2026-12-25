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
import 'package:kritzel_theater/features/theater/effects/presentation/figure_effects.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/paper_particles.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_effects.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_light.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';

const _stage =
    ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);

const _particleKinds = [
  EffectKind.sparkle,
  EffectKind.rain,
  EffectKind.wind,
  EffectKind.clouds,
  EffectKind.snow,
];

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

  group('particles', () {
    for (final kind in _particleKinds) {
      for (final style in EffectStyle.values) {
        testWithGame<FlameGame>(
            '$kind ($style) builds, runs and removes itself', newGame,
            (game) async {
          final field = PaperParticles(
            look: EffectLook(
                kind: kind,
                intensity: 1,
                style: style,
                duration: kind == EffectKind.sparkle
                    ? null
                    : const Duration(seconds: 2)),
            recipe: recipeFor(kind, style),
            area: _stage,
          );
          await game.ensureAdd(field);
          await run(game, 0.5);
          renderOnce(game);
          expect(field.alive, greaterThan(0));
          expect(field.alive, lessThanOrEqualTo(ParticleBudget.perEffect));
          await run(game, 4);
          expect(field.isMounted, isFalse);
          expect(field.budget.used, 0);
        });
      }
    }

    testWithGame<FlameGame>(
        'a stream runs until stopped, then fades out', newGame, (game) async {
      final field = PaperParticles(
        look: EffectLook(kind: EffectKind.rain, intensity: 1),
        recipe: recipeFor(EffectKind.rain, EffectStyle.paper),
        area: _stage,
      );
      await game.ensureAdd(field);
      await run(game, 5);
      expect(field.isMounted, isTrue);
      expect(field.target, 140);
      expect(field.alive, greaterThan(field.target * 0.85));
      field.stop();
      await run(game, 0.5);
      expect(field.isMounted, isFalse);
    });

    testWithGame<FlameGame>('effects share the total cap', newGame,
        (game) async {
      final budget = ParticleBudget(total: 200);
      final rain = PaperParticles(
          look: EffectLook(kind: EffectKind.rain, intensity: 1),
          recipe: recipeFor(EffectKind.rain, EffectStyle.paper),
          area: _stage,
          budget: budget);
      final snow = PaperParticles(
          look: EffectLook(kind: EffectKind.snow, intensity: 1),
          recipe: recipeFor(EffectKind.snow, EffectStyle.paper),
          area: _stage,
          budget: budget);
      await game.ensureAddAll([rain, snow]);
      await run(game, 3);
      expect(budget.used, lessThanOrEqualTo(200));
      expect(rain.alive + snow.alive, budget.used);
    });

    testWithGame<FlameGame>(
        'under reduced motion a few cut-outs stand still', newGame,
        (game) async {
      final field = PaperParticles(
        look: EffectLook(kind: EffectKind.snow, intensity: 1),
        recipe: recipeFor(EffectKind.snow, EffectStyle.paper),
        area: _stage,
        reduceMotion: true,
      );
      await game.ensureAdd(field);
      await run(game, 0.2);
      renderOnce(game);
      expect(field.alive, PaperParticles.stillCount);
      final before = _transforms(field);
      await run(game, 1);
      renderOnce(game);
      expect(_transforms(field), before);
      expect(field.alive, PaperParticles.stillCount);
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
          // Without a shader program the crayon look falls back to the tint.
          expect(light.usesShader, isFalse);
          light.stop();
          await run(game, 3);
          expect(light.isMounted, isFalse);
        });
      }
    }

    for (final kind in [EffectKind.night, EffectKind.light]) {
      testWithGame<FlameGame>(
          '$kind in crayon style draws with the shader', newGame, (game) async {
        final program = await loadLightShader();
        expect(program, isNotNull);
        final light = StageLight(
            look: EffectLook(kind: kind, style: EffectStyle.crayon),
            program: program);
        await game.ensureAdd(light);
        await run(game, 1);
        expect(light.usesShader, isTrue);
        renderOnce(game);
        // The paper style and day never use it.
        expect(
            StageLight(look: EffectLook(kind: kind), program: program)
                .usesShader,
            isFalse);
        expect(
            StageLight(
                    look: EffectLook(
                        kind: EffectKind.day, style: EffectStyle.crayon),
                    program: program)
                .usesShader,
            isFalse);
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

/// What [field] draws now, as text (positions and sizes).
String _transforms(PaperParticles field) {
  final recorder = ui.PictureRecorder();
  field.render(ui.Canvas(recorder));
  recorder.endRecording().dispose();
  return field.debugTransforms.join(',');
}
