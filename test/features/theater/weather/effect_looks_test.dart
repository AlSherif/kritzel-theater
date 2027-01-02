// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/stage_detail.dart';
import 'package:kritzel_theater/features/theater/effects/domain/toolkit.dart';
import 'package:kritzel_theater/features/theater/weather/domain/material_looks.dart';
import 'package:kritzel_theater/features/theater/weather/domain/material_recipes.dart';
import 'package:kritzel_theater/features/theater/weather/domain/weather_recipes.dart';
import 'package:kritzel_theater/features/theater/particles/domain/lit_recipe.dart';
import 'package:kritzel_theater/features/theater/particles/domain/particle_light.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_field.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_paper.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_particles.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/materials.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/stage_effects.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/variant_recipes.dart';

/// The kinds that became light and the wind's lit paper (plan effect-looks, T2).

const _night = ParticleLight(sky: 0xFF2B3870, darkness: 0.85);
const _day = ParticleLight(sky: 0xFFDDE6F5, key: 0xFFFFF3E9, keyStrength: 0.16);

/// The materials that hit something.
final _hitting = [
  for (final m in EffectMaterial.values)
    if (materialLayers(m, EffectForm.impact).isNotEmpty) m,
];

void main() {
  test('fireflies, stars, dust, smoke and embers stay within the caps', () {
    for (final recipe in [
      LitRecipes.fireflies(count: 150),
      LitRecipes.risingStars(count: 150),
      for (final form in EffectForm.values)
        MaterialRecipes.dust(form, scale: 1.6),
      MaterialRecipes.smoke(),
      MaterialRecipes.smoke(burst: true),
      LitRecipes.embers(count: 30),
      MaterialRecipes.hotSparks(),
    ]) {
      var last = 1 << 30;
      for (final level in StageDetail.values) {
        final n = recipe.countAt(DetailBudget.of(level));
        expect(n, inInclusiveRange(1, ParticleBudget.perEffect));
        expect(n, lessThanOrEqualTo(last), reason: '${recipe.kind} at $level');
        last = n;
      }
    }
  });

  testWithFlameGame('wind blows lit paper and gives its pieces back',
      (game) async {
    final effects = StageEffects();
    await game.ensureAddAll([effects.back, effects.front]);
    final parts = effects.play(EffectLook(kind: EffectKind.wind));
    await game.ready();
    game.update(0.3);
    expect((parts.single as LitPaper).alive, greaterThan(0));
    effects.stop(EffectKind.wind);
    for (var i = 0; i < 20; i++) {
      game.update(0.05);
    }
    expect(parts.single.isMounted, isFalse);
    expect(effects.budget.used, 0);
    effects.dispose();
  });

  testWithFlameGame('every toolkit shape plays as light or lit paper',
      (game) async {
    final effects = StageEffects();
    await game.ensureAddAll([effects.back, effects.front]);
    for (final shape in ToolkitShape.values) {
      for (final source in ParticleSource.values) {
        final p = customLitLook(
            ParticleSpec(
                shape: shape,
                source: source,
                colours: const [0xFFFF6FA0],
                duration: 1),
            effects,
            seed: 1);
        await effects.front.ensureAdd(p);
        game.update(1 / 30);
        final lit = const {
          ToolkitShape.spark,
          ToolkitShape.flake,
          ToolkitShape.drop
        }.contains(shape);
        expect(p, lit ? isA<LitParticles>() : isA<LitPaper>(),
            reason: '$shape');
        expect((p as LitField).alive, greaterThan(0),
            reason: '$shape from $source');
        p.removeFromParent();
        await game.ready();
        expect(effects.budget.used, 0);
      }
    }
    // A figure as confetti: some copies keep the drawing's own colours.
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF3366CC), ui.BlendMode.src);
    final image = recorder.endRecording().toImageSync(20, 20);
    final copies = customLitLook(
        const ParticleSpec(shape: ToolkitShape.sprite, colours: [0xFF2E7D32]),
        effects,
        sprite: (image: image, source: const ui.Rect.fromLTWH(0, 0, 20, 20)));
    expect((copies as LitPaper).colours, [0xFFFFFFFF, 0xFF97BE99]);
    for (final (preset, kind) in [
      ('particles.fireflies', LitKind.fireflies),
      ('particles.risingStars', LitKind.risingStars),
    ]) {
      final p = customLitLook(
          const ParticleSpec(shape: ToolkitShape.dot), effects,
          preset: preset);
      expect((p as LitParticles).recipe.kind, kind);
    }
    // A figure at hand makes paper only of the shape `sprite`.
    for (final preset in [null, 'particles.fireflies']) {
      final p = customLitLook(
          const ParticleSpec(shape: ToolkitShape.spark), effects,
          preset: preset,
          sprite: (image: image, source: const ui.Rect.fromLTWH(0, 0, 20, 20)));
      expect(p, isA<LitParticles>());
    }
    image.dispose();
    effects.dispose();
  });

  testWithFlameGame(
      'the story\'s mood sets the pace of the wind, a magic stream, an impact '
      'and smoke; a duration stays in seconds', (game) async {
    final effects = StageEffects();
    await game.ensureAddAll([effects.back, effects.front]);
    double pace(EffectMood mood) =>
        (effects.play(EffectLook(kind: EffectKind.wind, mood: mood)).single
                as LitPaper)
            .pace;
    expect(pace(EffectMood.calm), 0.7);
    expect(pace(EffectMood.cheerful), 1);
    expect(pace(EffectMood.exciting), 1.4);

    // The same burst, played twice as fast for half the time, lies where the other lies.
    List<LitPaper> burst(double pace) => [
          effects.litPaper(MaterialRecipes.scraps(0.6),
              area: const ui.Rect.fromLTWH(800, 400, 10, 10),
              bounds: const ui.Rect.fromLTWH(0, 0, 1600, 900),
              pace: pace,
              duration: 0.4,
              seed: 7)
        ];
    final slow = burst(1).single, fast = burst(2).single;
    await game.ensureAddAll([slow, fast]);
    slow.update(0);
    fast.update(0);
    for (var i = 0; i < 10; i++) {
      slow.update(0.02);
      fast.update(0.01);
    }
    expect(fast.debugTransforms, slow.debugTransforms);
    expect(fast.stopping, isFalse);
    for (var i = 0; i < 28; i++) {
      fast.update(0.01);
    }
    expect(fast.stopping, isFalse, reason: '0.38 of its 0.4 seconds');
    for (var i = 0; i < 4; i++) {
      fast.update(0.01);
    }
    expect(fast.stopping, isTrue);

    final magic = effects
        .magic(const ui.Offset(200, 600), const ui.Offset(900, 500), pace: 1.4);
    await game.ensureAdd(magic);
    expect(magic.children.whereType<LitParticles>().single.pace, 1.4);
    for (final field in [
      for (final material in _hitting)
        materialBurst(effects, material, const ui.Offset(800, 700), pace: 1.4),
      smokeColumn(effects, const ui.Rect.fromLTWH(700, 600, 80, 40), pace: 1.4),
    ]) {
      await game.ensureAdd(field);
      for (final f in field.fields) {
        expect(
            switch (f) {
              final LitPaper p => p.pace,
              final LitParticles p => p.pace,
              _ => null,
            },
            1.4);
      }
    }
    effects.dispose();
  });

  testWithFlameGame(
      'a glow is drawn over by day, added at night, and blooms unless minimal',
      (game) async {
    for (final recipe in [
      LitRecipes.fireflies(),
      LitRecipes.risingStars(),
    ]) {
      for (final level in StageDetail.values) {
        for (final (light, blend) in [
          (_day, ui.BlendMode.srcOver),
          (_night, ui.BlendMode.plus)
        ]) {
          final effects = StageEffects()
            ..light = light
            ..detail = DetailBudget.of(level);
          final p = effects.lit(recipe,
              area: const ui.Rect.fromLTWH(600, 300, 300, 200), seed: 2);
          await game.ensureAdd(p);
          game.update(0.5);
          expect(p.blendMode, blend);
          final blooms = level == StageDetail.minimal ? 0 : 1;
          final cells = (blend == ui.BlendMode.srcOver ? 2 : 1) + blooms;
          expect(p.debugDrawn.single, p.alive * cells, reason: '$level $blend');
          p.removeFromParent();
          await game.ready();
          effects.dispose();
        }
      }
    }
  });

  testWithFlameGame('the magic stream runs along its curve, bursts and ends',
      (game) async {
    final effects = StageEffects();
    final m = effects.magic(
        const ui.Offset(300, 600), const ui.Offset(1100, 500),
        tint: const [0xFFFFD54A]);
    expect(m.at(0), const ui.Offset(300, 600));
    expect(m.at(1), const ui.Offset(1100, 500));
    expect(m.at(0.5).dy, lessThan(450), reason: 'it bulges upward');
    await game.ensureAdd(m);
    var most = 0;
    for (var i = 0; i < 60; i++) {
      game.update(1 / 60);
      await Future<void>.value();
      if (m.alive > most) most = m.alive;
    }
    expect(most, greaterThan(20));
    for (var i = 0; i < 180; i++) {
      game.update(1 / 60);
      await Future<void>.value();
    }
    expect(m.isMounted, isFalse);
    expect(effects.budget.used, 0);
    // Stopped at once it goes, too.
    final n = effects.magic(ui.Offset.zero, const ui.Offset(400, 400));
    await game.ensureAdd(n);
    game.update(0.2);
    n.stop();
    for (var i = 0; i < 30; i++) {
      game.update(0.05);
    }
    expect(n.isMounted, isFalse);
    // Under reduced motion: the still burst only.
    effects.reduceMotion = true;
    final still = effects.magic(ui.Offset.zero, const ui.Offset(400, 400));
    await game.ensureAdd(still);
    game.update(0.1);
    await game.ready();
    expect(still.children.whereType<LitParticles>(), hasLength(1));
    effects.dispose();
  });

  testWithFlameGame('an impact of every material plays and ends', (game) async {
    for (final material in _hitting) {
      for (final reduce in [false, true]) {
        final effects = StageEffects()..reduceMotion = reduce;
        final p = materialBurst(effects, material, const ui.Offset(800, 700));
        await game.ensureAdd(p);
        game.update(1 / 60);
        expect(p.alive, greaterThan(3), reason: '$material');
        for (var i = 0; i < 60; i++) {
          game.update(0.05);
          // A layer that starts later loads first.
          await Future<void>.value();
        }
        expect(p.isMounted, isFalse, reason: '$material, still: $reduce');
        expect(effects.budget.used, 0);
        effects.dispose();
      }
    }
  });
}
