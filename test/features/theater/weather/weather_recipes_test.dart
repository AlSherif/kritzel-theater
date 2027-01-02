// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_variants.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart';
import 'package:kritzel_theater/features/theater/effects/domain/stage_detail.dart';
import 'package:kritzel_theater/features/theater/weather/domain/material_recipes.dart';
import 'package:kritzel_theater/features/theater/weather/domain/weather_recipes.dart';
import 'package:kritzel_theater/features/theater/particles/domain/lit_recipe.dart';
import 'package:kritzel_theater/features/theater/particles/domain/particle_light.dart';

/// The weather renderers' recipes (plan weather-renderers, T1): counts per detail level within
/// ADR-0022's caps, the layers, and the rain's colour from a rig; pure.
void main() {
  const rain = StreamLook(count: 150, slant: 0.07);
  const snow = StreamLook(count: 140, speed: 1.1, size: 1.2);
  final recipes = {
    'rain': LitRecipes.rain(rain),
    'downpour':
        LitRecipes.rain(const StreamLook(count: 150, speed: 1.3, slant: 0.18)),
    'hail': LitRecipes.hail(const StreamLook(count: 90, speed: 1.3)),
    'snow': LitRecipes.snow(snow),
    'sparks': MaterialRecipes.hotSparks(),
    'sparkle': LitRecipes.sparkle(),
    'fog': LitRecipes.fog(0.6),
  };

  test('every recipe\'s count at each level stays within the caps', () {
    for (final MapEntry(:key, value: recipe) in recipes.entries) {
      var last = 1 << 30;
      for (final level in StageDetail.values) {
        final n = recipe.countAt(DetailBudget.of(level));
        expect(n, lessThanOrEqualTo(ParticleBudget.perEffect), reason: key);
        expect(n, lessThanOrEqualTo(last), reason: '$key: fewer at $level');
        last = n;
      }
      // Two effects together stay within the stage's 300.
      expect(recipe.countAt(DetailBudget.full) * 2,
          lessThanOrEqualTo(ParticleBudget.defaultTotal));
    }
    expect([
      for (final l in StageDetail.values)
        recipes['rain']!.countAt(DetailBudget.of(l))
    ], [
      150,
      90,
      53
    ]);
    expect([
      for (final l in StageDetail.values)
        recipes['snow']!.countAt(DetailBudget.of(l))
    ], [
      140,
      84,
      49
    ]);
    expect([
      for (final l in StageDetail.values)
        recipes['sparks']!.countAt(DetailBudget.of(l))
    ], [
      64,
      38,
      22
    ]);
    expect([
      for (final l in StageDetail.values)
        recipes['fog']!.countAt(DetailBudget.of(l))
    ], [
      3,
      3,
      0
    ], reason: 'the recipe: 3, 3, 0 drifts (the veil stays at minimal)');
  });

  test('glints and splashes only at the full level', () {
    final r = recipes['rain']!;
    expect(r.glintsAt(DetailBudget.full), isTrue);
    expect(r.splashesAt(DetailBudget.full), isTrue);
    for (final level in [StageDetail.lean, StageDetail.minimal]) {
      expect(r.glintsAt(DetailBudget.of(level)), isFalse);
      expect(r.splashesAt(DetailBudget.of(level)), isFalse);
      expect(recipes['snow']!.glintsAt(DetailBudget.of(level)), isFalse);
    }
  });

  test(
      'three depth layers: the far one behind the figures, the near one larger',
      () {
    for (final key in ['rain', 'snow']) {
      final r = recipes[key]!;
      expect(r.layers, hasLength(3));
      expect(r.layers.first.behind, isTrue);
      expect(r.layers.skip(1).every((l) => !l.behind), isTrue);
      expect(r.layers.fold<double>(0, (a, l) => a + l.share), closeTo(1, 1e-9));
      expect(r.layers.last.size, greaterThan(r.layers[1].size));
      final behind = r.part(behind: true), front = r.part(behind: false);
      expect(behind.layers, hasLength(1));
      expect(front.layers, hasLength(2));
      expect(behind.count + front.count, r.count);
    }
    expect(recipes['sparks']!.blend, LitBlend.glow);
    expect(recipes['rain']!.blend, LitBlend.screen);
    expect(recipes['hail']!.bounce, greaterThan(0));
  });

  test('a streak is as long as the drop is fast; a downpour slants more', () {
    final r = recipes['rain']!, d = recipes['downpour']!;
    expect(r.streak, LitRecipes.exposure);
    expect(r.speed.$1 * r.streak, closeTo(1150 * 0.85 * 0.028, 1e-9));
    expect(d.slant, greaterThan(r.slant));
    expect(d.speed.$2, greaterThan(r.speed.$2));
    expect(const StreamLook(slantDeg: 45).slope, closeTo(1, 1e-9),
        reason: 'without slant the degrees give the slope');
  });

  group('ParticleLight', () {
    test('the rain\'s colour comes from the rig\'s sky, lifted toward white',
        () {
      const day = LightRig(sky: 0xFFB2BCCB, ground: 0xFFB2BCCB);
      const night = LightRig(sky: 0xFF2B3870, ground: 0xFF3A4A84);
      final dayRain = ParticleLight.of(day).rain;
      final nightRain = ParticleLight.of(night).rain;
      int luma(int c) => ((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF);
      expect(luma(dayRain), greaterThan(luma(0xFFB2BCCB)), reason: 'lifted');
      expect(luma(nightRain), lessThan(luma(dayRain)),
          reason: 'the night\'s sky');
      expect((nightRain & 0xFF) > ((nightRain >> 16) & 0xFF), isTrue,
          reason: 'a blue night gives blue rain');
      final flashed = ParticleLight.of(night, flash: 1).rain;
      expect(luma(flashed), greaterThan(luma(nightRain)), reason: 'lightning');
      expect(luma(ParticleLight.of(night).snow), greaterThan(luma(nightRain)));
    });

    test(
        'the sparkle on a flake takes the key\'s colour, cool white without one',
        () {
      const warm = LightRig(
          sky: 0xFFEAF0F8,
          ground: 0xFFEAF0F8,
          key: KeyLight(colour: 0xFFFFB46D, strength: 0.3, arc: 40));
      expect(ParticleLight.of(warm).sparkle, isNot(0xFFE1EBFF));
      expect(ParticleLight.asDrawn.sparkle, 0xFFE1EBFF);
    });
  });

  test('a spark cools from white to red', () {
    expect(sparkColourAt(0), 0xFFFFFAEB);
    final end = sparkColourAt(1);
    expect((end >> 16) & 0xFF, greaterThan((end >> 8) & 0xFF));
    expect((end >> 8) & 0xFF, lessThan(100));
  });
}
