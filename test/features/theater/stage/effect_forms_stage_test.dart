// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    hide WashBlend, WashRegion;
import 'package:kritzel_theater/features/theater/effects/effects.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/stage_readouts.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/weather/weather.dart';
import 'package:kritzel_theater/features/theater/particles/particles.dart';

import 'scene_looks_test.dart' show catalog, lookGame;
import 'theater_game_test.dart' show advance, fox;

/// Every material in every form on the stage, by its two words (plan effect-forms, T4 and T5).

Scene _scene(String id, {LookId time = LookIds.night}) => Scene(
      id: id,
      transition: const Cut(),
      look: SceneLook(time: time, weather: LookIds.clear),
      onStage: const [Placement(role: fox, at: StagePoint(0.4, 0.8))],
      timeline: const [WaitStep(Duration(milliseconds: 100))],
    );

Iterable<LitField> _fields(TheaterGame game) =>
    game.descendants().whereType<LitField>();

int _alive(TheaterGame game) => game.effects.budget.used;

StageEffectStep _step(EffectMaterial material, EffectForm form,
        {RoleId? target, StagePoint? at, double? direction}) =>
    StageEffectStep(EffectId('${form.name}:${material.name}'),
        target: target, at: at, direction: direction);

Future<void> _clear(TheaterGame game) async {
  await game.effect(const StageEffectEnd());
  await advance(game, const Duration(milliseconds: 4500));
  expect(_fields(game), isEmpty);
  expect(game.lightingSteps.effectPracticals, isEmpty);
  expect(_alive(game), 0);
}

void main() {
  test('the definitions and the stage know the same materials and forms', () {
    expect(catalog.effectMaterials.map((m) => m.id),
        unorderedEquals(EffectMaterial.values.map((m) => m.name)));
    expect(catalog.effectForms.map((f) => f.id),
        unorderedEquals(EffectForm.values.map((f) => f.name)));
  });

  for (final form in EffectForm.values) {
    testWithGame<TheaterGame>(
        'every material ${form.name} plays on who, lights at most as it may, and ends',
        lookGame, (game) async {
      game.useLooks(catalog, limits: AudienceLimits.youngChildren);
      await game.beginScene(0, _scene('a'));
      game.update(0.1);
      for (final material in EffectMaterial.values) {
        final why = '${form.name}:${material.name}';
        final glow = materialGlow(material, form);
        game.figures[fox]!.position.x = 640;
        if (form == EffectForm.trail) {
          game
            ..animate(FigureEffectStep(fox, EffectId(why),
                duration: const Duration(milliseconds: 50)))
            ..animate(const MoveStep(fox, StagePoint(0.8, 0.8),
                duration: Duration(milliseconds: 900)));
        } else {
          game.effect(_step(material, form, target: fox));
        }
        var most = 0, strongest = 0.0;
        for (var i = 0; i < 20; i++) {
          await advance(game, const Duration(milliseconds: 50));
          most = math.max(most, _alive(game));
          for (final p in game.lightingSteps.effectPracticals) {
            strongest = math.max(strongest, p.practical.strength);
          }
        }
        expect(most, greaterThan(3), reason: why);
        expect(most, lessThanOrEqualTo(ParticleBudget.perEffect), reason: why);
        expect(strongest > 0, glow != null, reason: why);
        if (form.index case 1 || 2 || 3) {
          expect(strongest, lessThanOrEqualTo(0.6), reason: why);
        }
        if (glow != null && material != EffectMaterial.fire) {
          expect(strongest, lessThanOrEqualTo(glow.strongest), reason: why);
        }
        if (form == EffectForm.lasting || form == EffectForm.trail) {
          expect(game.effectPlayer.playing, hasLength(1), reason: why);
        } else if (material != EffectMaterial.hearts &&
            material != EffectMaterial.paper) {
          // (`magic:hearts` and `magic:confetti` keep being ended by the story.)
          expect(game.effectPlayer.playing, isEmpty, reason: why);
          await advance(game, const Duration(milliseconds: 3500));
          expect(_fields(game), isEmpty, reason: why);
          expect(_alive(game), 0, reason: why);
        }
        expect(game.effectPlayer.unknownMaterials, isEmpty);
        await _clear(game);
      }
    });
  }

  testWithGame<TheaterGame>(
      'a staying material follows who walks and ends with who leaves', lookGame,
      (game) async {
    await game.beginScene(0, _scene('a'));
    game.update(0.1);
    for (final material in EffectMaterial.values) {
      // Flames have their own test; the rising stars stay where they began.
      if (material == EffectMaterial.fire || material == EffectMaterial.stars) {
        continue;
      }
      final why = material.name;
      game.effect(_step(material, EffectForm.lasting, target: fox));
      await advance(game, const Duration(milliseconds: 600));
      game.figures[fox]!.position.x += 700;
      await advance(game, const Duration(milliseconds: 50));
      final field = game.descendants().whereType<MaterialField>().single;
      final now = {
        for (final f in field.fields.whereType<LitParticles>())
          ...f.debugPuffs.map((p) => p.at.dx),
        for (final f in field.fields.whereType<LitPaper>())
          for (var i = 0; i < f.debugDrawn; i++) f.debugTransforms[i * 4 + 2],
      };
      await advance(game, const Duration(milliseconds: 600));
      final after = {
        for (final f in field.fields.whereType<LitParticles>())
          ...f.debugPuffs.map((p) => p.at.dx),
        for (final f in field.fields.whereType<LitPaper>())
          for (var i = 0; i < f.debugDrawn; i++) f.debugTransforms[i * 4 + 2],
      };
      // What was in the air stays behind, what comes now starts about who.
      expect(now.where((x) => x < 1100), isNotEmpty, reason: why);
      expect(after.where((x) => x > 1100).length,
          greaterThan(now.where((x) => x > 1100).length),
          reason: why);
      game.figures[fox]!.position.x -= 700;
      await _clear(game);
    }
    for (final material in [EffectMaterial.hearts, EffectMaterial.sparkles]) {
      game.effect(_step(material, EffectForm.lasting, target: fox));
    }
    await advance(game, const Duration(seconds: 1));
    expect(_alive(game), greaterThan(10));
    game.animate(const ExitStep(fox, toward: StageDirection.right));
    await advance(game, const Duration(seconds: 7));
    expect(game.figures[fox], isNull);
    expect(_alive(game), 0);
    expect(game.lightingSteps.effectPracticals, isEmpty);
  });

  testWithGame<TheaterGame>(
      'without who a material plays at its place; the light ones fill the stage; '
      'a place outside the picture harms nothing',
      lookGame, (game) async {
    await game.beginScene(0, _scene('a', time: LookIds.day));
    game.update(0.1);
    for (final material in EffectMaterial.values) {
      for (final form in EffectForm.values) {
        if (form == EffectForm.trail) continue;
        game.effect(_step(material, form, at: const StagePoint(0.9, 0.3)));
        await advance(game, const Duration(milliseconds: 400));
        expect(_alive(game), greaterThan(0), reason: '$material $form');
        game.effect(const StageEffectEnd());
      }
      await _clear(game);
      for (final form in [EffectForm.lasting, EffectForm.burst]) {
        game.effect(_step(material, form, at: const StagePoint(1.7, -0.6)));
        await advance(game, const Duration(milliseconds: 300));
      }
      await _clear(game);
    }
    game.effect(_step(EffectMaterial.bubbles, EffectForm.lasting));
    await advance(game, const Duration(milliseconds: 2500));
    final wide = [
      for (final f in game.descendants().whereType<LitParticles>())
        for (final p in f.debugPuffs) p.at.dx
    ];
    expect(wide.reduce(math.max) - wide.reduce(math.min), greaterThan(900));
    await _clear(game);
  });

  testWithGame<TheaterGame>(
      'three materials that stay, a trail and bursts share the stage\'s cap at '
      'every level',
      lookGame, (game) async {
    for (final level in StageDetail.values) {
      game.detail = level;
      await game.beginScene(0, _scene('s${level.name}'));
      game.update(0.1);
      game
        ..effect(_step(EffectMaterial.snow, EffectForm.lasting, target: fox))
        ..effect(_step(EffectMaterial.water, EffectForm.lasting,
            at: const StagePoint(0.7, 0.8)))
        ..effect(_step(EffectMaterial.bubbles, EffectForm.lasting))
        ..effect(const StageEffectStep(EffectId('weather:rain')))
        ..effect(_step(EffectMaterial.stars, EffectForm.trail, target: fox));
      expect(game.effectPlayer.playing, hasLength(5));
      game.animate(const MoveStep(fox, StagePoint(0.8, 0.8),
          duration: Duration(milliseconds: 900)));
      for (var i = 0; i < 20; i++) {
        if (i == 8) {
          game.effect(_step(EffectMaterial.water, EffectForm.burst));
        }
        await advance(game, const Duration(milliseconds: 60));
        expect(_alive(game), lessThanOrEqualTo(ParticleBudget.defaultTotal));
      }
      await _clear(game);
    }
  });

  testWithGame<TheaterGame>(
      'a material plays from plain values without a step, and looks as by its step',
      lookGame, (game) async {
    await game.beginScene(0, _scene('a'));
    game.update(0.1);
    Future<List<(int, String)>> shown(void Function() play) async {
      play();
      await advance(game, const Duration(milliseconds: 300));
      final field = game.descendants().whereType<MaterialField>().single;
      final all = [
        for (final f in field.fields)
          switch (f) {
            final LitParticles f => (
                f.target,
                '${f.recipe.size} ${f.directionDeg}'
              ),
            final LitPaper f => (
                f.target,
                '${f.recipe.size} ${f.directionDeg}'
              ),
            _ => (0, ''),
          }
      ];
      await _clear(game);
      return all;
    }

    for (final (material, form) in [
      (EffectMaterial.dust, EffectForm.impact),
      (EffectMaterial.snow, EffectForm.impact),
      (EffectMaterial.hearts, EffectForm.burst),
      (EffectMaterial.leaves, EffectForm.once),
    ]) {
      final byStep = await shown(() => game.effect(StageEffectStep(
          EffectId('${form.name}:${material.name}'),
          target: fox,
          strength: 0.8,
          direction: 0,
          settings: EffectSettings({'size': 'big'}))));
      final plain = await shown(() => game.effectPlayer.materials.play(
          material, form,
          who: fox, strength: 0.8, directionDeg: 0, size: 1.6));
      expect(plain, byStep, reason: '$material $form');
    }
    // As weak as a light figure's landing.
    game.effectPlayer.materials.play(EffectMaterial.dust, EffectForm.impact,
        at: const Offset(400, 700), strength: 0, size: 0.4);
    await advance(game, const Duration(milliseconds: 100));
    expect(_alive(game), inInclusiveRange(1, 20));
    await _clear(game);
  });

  testWithGame<TheaterGame>(
      'what ends by itself leaves the light of what stays at the same place',
      lookGame, (game) async {
    await game.beginScene(0, _scene('a'));
    game.update(0.1);
    for (final form in [EffectForm.once, EffectForm.impact, EffectForm.burst]) {
      game.effect(_step(EffectMaterial.fire, EffectForm.lasting, target: fox));
      await advance(game, const Duration(milliseconds: 600));
      expect(game.lightingSteps.effectPracticals, hasLength(1));
      game.effect(_step(EffectMaterial.fire, form, target: fox));
      await advance(game, const Duration(seconds: 4));
      // The short one is gone with its light, the flames still burn and shine.
      expect(_fields(game).where((f) => !f.stopping), isNotEmpty);
      expect(game.lightingSteps.effectPracticals, hasLength(1),
          reason: form.name);
      await _clear(game);
    }
  });

  testWithGame<TheaterGame>(
      'a trail that replaces another keeps its own light', lookGame,
      (game) async {
    for (final material in EffectMaterial.values) {
      if (materialGlow(material, EffectForm.trail) == null) continue;
      await game.beginScene(0, _scene(material.name));
      game.update(0.1);
      game.effect(_step(material, EffectForm.trail, target: fox));
      game.animate(const MoveStep(fox, StagePoint(0.9, 0.8),
          duration: Duration(milliseconds: 2000)));
      await advance(game, const Duration(milliseconds: 500));
      expect(game.lightingSteps.effectPracticals, hasLength(1),
          reason: material.name);
      game.effect(_step(material, EffectForm.trail, target: fox));
      await advance(game, const Duration(milliseconds: 1000));
      expect(
          game.lightingSteps.effectPracticals
              .map((p) => p.practical.strength)
              .fold(0.0, math.max),
          greaterThan(
              materialGlow(material, EffectForm.trail)!.strongest * 0.5),
          reason: material.name);
      await _clear(game);
    }
  });

  testWithGame<TheaterGame>(
      'dust thrown at a point in the air starts there, and snow thrown there '
      'does not lie in the air',
      lookGame, (game) async {
    await game.beginScene(0, _scene('a'));
    game.update(0.1);
    const at = StagePoint(0.8, 0.3);
    for (final form in [EffectForm.burst, EffectForm.impact]) {
      game.effect(_step(EffectMaterial.dust, form, at: at));
      await advance(game, const Duration(milliseconds: 100));
      final dust = game.descendants().whereType<LitParticles>().single;
      for (final p in dust.debugPuffs) {
        expect(p.at.dy, closeTo(at.y * StageGeometry.height, 80),
            reason: form.name);
      }
      await _clear(game);
      for (final direction in [null, 90.0]) {
        game.effect(
            _step(EffectMaterial.snow, form, at: at, direction: direction));
        await advance(game, const Duration(milliseconds: 50));
        final snow = game.descendants().whereType<LitParticles>().single;
        expect(snow.debugPuffs, isNotEmpty);
        for (var i = 0; i < 40; i++) {
          await advance(game, const Duration(milliseconds: 33));
          for (final p in snow.debugPuffs) {
            if (p.way != Offset.zero) continue;
            expect(p.at.dy, greaterThan(StageGeometry.height * 0.8),
                reason: '${form.name} $direction');
          }
        }
        await _clear(game);
      }
    }
  });

  testWithGame<TheaterGame>('a big trail has bigger pieces', lookGame,
      (game) async {
    await game.beginScene(0, _scene('a'));
    game.update(0.1);
    Future<double> size(double times) async {
      final stop = game.effectPlayer.materials
          .play(EffectMaterial.dust, EffectForm.trail, who: fox, size: times)!;
      await advance(game, const Duration(milliseconds: 100));
      final field = game.descendants().whereType<LitParticles>().first;
      final widest = field.recipe.size.$2;
      stop();
      await _clear(game);
      return widest;
    }

    expect(await size(1.6), closeTo(await size(1) * 1.6, 0.01));
  });

  testWithGame<TheaterGame>(
      'the readout counts the sparks and the light takes the step\'s colour',
      lookGame, (game) async {
    await game.beginScene(0, _scene('a'));
    game.update(0.1);
    game.effect(_step(EffectMaterial.sparks, EffectForm.burst, target: fox));
    await advance(game, const Duration(milliseconds: 200));
    expect(game.weatherState.sparks, greaterThan(0));
    await _clear(game);
    game.effect(const StageEffectStep(EffectIds.magicSparkle,
        target: fox, colour: 0xFF3060FF));
    await advance(game, const Duration(milliseconds: 200));
    expect(
        game.lightingSteps.effectPracticals.map((p) => p.practical.colour),
        // In a pale tone of it: a sparkle only shimmers.
        contains(materialShine(
            EffectMaterial.sparkles, EffectForm.once, 0xFF3060FF)));
    await _clear(game);
  });
}
