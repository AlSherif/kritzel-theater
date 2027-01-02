// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/weather/domain/material_looks.dart';
import 'package:kritzel_theater/features/theater/weather/domain/material_recipes.dart';
import 'package:kritzel_theater/features/theater/weather/domain/weather_recipes.dart';
import 'package:kritzel_theater/features/theater/particles/domain/lit_recipe.dart';
import 'package:kritzel_theater/features/theater/particles/domain/particle_light.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_field.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_particles.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/materials.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/stage_effects.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/trail.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/weather_atlas.dart';

import '../../../support/colour_distance.dart';

/// Dust that isn't smoke, and sparks by day (plan effect-forms, T3). The owner, 2027-01-01: "the
/// dust should be a bit more yellow, beige, brownish and it should be more like multiple tiny
/// clouds that disperse faster to differentiate it from the smoke."
const _paper = 0xFFFBF7EA;
const _lights = {
  'day': ParticleLight(sky: 0xFFDDE6F5, key: 0xFFFFF3E9, keyStrength: 0.16),
  'night': ParticleLight(sky: 0xFF2B3870, darkness: 0.85),
  'moon': ParticleLight(
      sky: 0xFF3A4A86, key: 0xFFC4D8FF, keyStrength: 0.3, darkness: 0.6),
};

/// Who it plays on: a figure of the normal height.
const _who = ui.Rect.fromLTWH(700, 405, 220, 315);
const double _ground = 720;

/// What a run of [material] in [form] showed: the puffs' size and place at birth, the distance
/// to the nearest other puff then, how high the highest one came and the most alive at once.
typedef _Run = ({
  double size,
  double longest,
  double top,
  int most,
  double nearest,
  double lowest,
  List<ui.Offset> last,
});

Future<_Run> _run(
    FlameGame game, EffectMaterial material, EffectForm form) async {
  final effects = StageEffects()..light = _lights['day']!;
  final thrown = form == EffectForm.burst || form == EffectForm.impact;
  var x = 0.0;
  final field = form == EffectForm.trail
      ? Trail(effects,
          material: material,
          figure: () => (
                box: _who.shift(ui.Offset(x - 400, 0)),
                foot: ui.Offset(x, _ground)
              ),
          seed: 5)
      : MaterialField(effects, material, form,
          place: () => thrown
              ? ui.Rect.fromCenter(
                  center: material == EffectMaterial.dust
                      ? _who.bottomCenter
                      : _who.center,
                  width: 0,
                  height: 0)
              : _who,
          follows: !thrown,
          seed: 5);
  await game.ensureAdd(field);
  await game.ready();
  final lit = switch (field) {
    final MaterialField f => f.fields.first as LitParticles,
    _ => field.children.whereType<LitParticles>().first,
  };
  final recipe = lit.recipe;
  final start =
      thrown && material != EffectMaterial.dust ? _who.center.dy : _ground;
  var top = 0.0, most = 0, nearest = double.infinity;
  // How far above the ground one starts at most, and the last ones of a lot.
  var lowest = 0.0;
  var last = <ui.Offset>[];
  for (var i = 0; i < 960; i++) {
    x += 1.25;
    game.update(1 / 240);
    final now = lit.debugPuffs;
    most = math.max(most, now.length);
    if (now.isNotEmpty && now.length <= 4) {
      last = [for (final p in now) p.at];
    }
    for (final (n, p) in now.indexed) {
      top = math.max(top, start - p.at.dy);
      if (p.age > 1 / 230) continue;
      lowest = math.max(lowest, (p.at - p.way * p.age).dy - start);
      lowest = math.max(lowest, start - (p.at - p.way * p.age).dy);
      for (final (m, q) in now.indexed) {
        if (m == n) continue;
        // Where both were as this one started.
        final apart = (p.at - p.way * p.age) - (q.at - q.way * p.age);
        nearest = math.min(nearest, apart.distance / math.max(p.size, q.size));
      }
    }
  }
  (field as LitField).stop();
  for (var i = 0; i < 90 && field.isMounted; i++) {
    game.update(1 / 30);
    await Future<void>.value();
  }
  expect(effects.budget.used, 0);
  effects.dispose();
  return (
    size: (recipe.size.$1 + recipe.size.$2) / 2,
    longest: recipe.longest,
    top: top,
    most: most,
    nearest: nearest,
    lowest: lowest,
    last: last,
  );
}

void main() {
  group('dust is not smoke', () {
    for (final form in EffectForm.values) {
      if (materialLayers(EffectMaterial.smoke, form).isEmpty) continue;
      testWithFlameGame(
          '$form: many tiny puffs, apart from each other, low and soon gone',
          (game) async {
        final dust = await _run(game, EffectMaterial.dust, form);
        final smoke = await _run(game, EffectMaterial.smoke, form);
        expect(dust.size, lessThanOrEqualTo(smoke.size * 0.45));
        // What is thrown stays long enough to be seen, and still goes before the smoke.
        final thrown = form == EffectForm.burst || form == EffectForm.impact;
        expect(dust.longest,
            lessThanOrEqualTo(smoke.longest * (thrown ? 0.85 : 0.5)));
        if (thrown) expect(dust.longest, inInclusiveRange(0.8, 1.1));
        expect(dust.most, greaterThan(smoke.most));
        expect(dust.top, lessThanOrEqualTo(60));
        final share =
            form == EffectForm.lasting || form == EffectForm.once ? 1 / 3 : 0.5;
        expect(dust.top, lessThanOrEqualTo(smoke.top * share));
        expect(dust.nearest, greaterThan(1.19));
        // It comes up from the ground line, and the last clouds linger there (owner, 2027-01-02:
        // "Dust should also come up from the floor and linger a bit near the floor").
        expect(dust.lowest, lessThanOrEqualTo(20));
        if (form != EffectForm.lasting) {
          expect(dust.last, isNotEmpty);
          for (final p in dust.last) {
            // No lower than where they start.
            expect(_ground - p.dy, inInclusiveRange(-20, 32));
          }
        }
      });
    }

    for (final MapEntry(key: name, value: light) in _lights.entries) {
      test('its colours by $name', () {
        const look = MaterialRecipes.dustLook;
        final smoke = PuffLook.smoke.colours.single;
        for (final own in look.colours) {
          for (final (part, dust, other) in [
            ('body', light.puff(own, look), light.puff(smoke)),
            ('edge', light.puffEdge(own, look), light.puffEdge(smoke)),
          ]) {
            final why = '$part of ${own.toRadixString(16)}';
            expect(colourDistance(dust, other), greaterThanOrEqualTo(25),
                reason: why);
            final (hue, saturation) = hueAndSaturation(dust);
            expect(hue, inInclusiveRange(25, 50), reason: why);
            expect(saturation, greaterThanOrEqualTo(0.35), reason: why);
            if (name == 'day') {
              expect(colourDistance(dust, _paper), greaterThanOrEqualTo(30),
                  reason: why);
            }
          }
        }
      });
    }
  });

  test('the rim of a little cloud shows on paper and on grass', () {
    const look = MaterialRecipes.dustLook;
    final day = _lights['day']!;
    final rim = day.puff(look.rim!, look);
    for (final ground in [_paper, 0xFF78C850, 0xFFFF8C3A]) {
      expect(colourDistance(rim, ground), greaterThanOrEqualTo(40),
          reason: ground.toRadixString(16));
    }
    for (final own in look.colours) {
      expect(ui.Color(rim).computeLuminance(),
          lessThan(ui.Color(day.puff(own, look)).computeLuminance()));
    }
  });

  testWithFlameGame(
      'a magic sparkle is coloured on light paper, added light in the dark, and '
      'hangs where it starts', (game) async {
    for (final MapEntry(key: name, value: light) in _lights.entries) {
      final field = LitParticles(
          recipe: LitRecipes.sparkle(),
          area: _who,
          atlas: WeatherAtlas.build(),
          tint: sparkleColours,
          light: () => light,
          seed: 3);
      await game.ensureAdd(field);
      game.update(0.5);
      final cells = field.debugRects(0).length ~/ 4;
      final day = name == 'day';
      expect(field.blendMode, day ? ui.BlendMode.srcOver : ui.BlendMode.plus,
          reason: name);
      expect(cells, field.alive * (day ? 2 : 1), reason: name);
      expect(
          field.debugPuffs
              .every((p) => _who.inflate(25).contains(p.at) && p.way.dy <= 0),
          isTrue,
          reason: name);
      field.removeFromParent();
      await game.ready();
    }
  });

  group('sparks by day', () {
    test('are bright yellow with a pale core in a thin golden rim, not orange',
        () {
      for (var age = 0.0; age <= 0.7; age += 0.05) {
        final drawn = over(sparkCasing, _paper, sparkCasingAt(age));
        expect(colourDistance(drawn, _paper), greaterThanOrEqualTo(40),
            reason: 'at $age');
      }
      // Owner, 2027-01-02: "The sparks are too orange by day."
      for (final colour in [
        sparkCasing,
        daySparkCore,
        for (var age = 0.0; age <= 0.8; age += 0.1) daySparkColourAt(age),
      ]) {
        expect(hueAndSaturation(colour).$1, inInclusiveRange(40, 62),
            reason: colour.toRadixString(16));
      }
      expect(hueAndSaturation(daySparkColourAt(0)).$2, greaterThan(0.6),
          reason: 'yellow, not white');
      expect(colourDistance(daySparkCore, 0xFFFFFFFF), lessThan(10));
    });

    testWithFlameGame(
        'the material sparks have it by day only, the sparks inside fire never',
        (game) async {
      for (final (recipe, light, cells) in [
        for (final form in [EffectForm.burst, EffectForm.impact])
          (materialLayers(EffectMaterial.sparks, form).single.light!, 'day', 5),
        (
          materialLayers(EffectMaterial.sparks, EffectForm.burst).single.light!,
          'night',
          1
        ),
        (MaterialRecipes.hotSparks(), 'day', 1),
      ]) {
        final effects = StageEffects()..light = _lights[light]!;
        final p = effects.lit(recipe,
            area: const ui.Rect.fromLTWH(790, 390, 20, 20),
            from: const ui.Offset(800, 400),
            bounds: const ui.Rect.fromLTWH(0, 0, 1600, 900),
            seed: 3);
        await game.ensureAdd(p);
        game.update(0.1);
        expect(p.debugDrawn.single, p.alive * cells);
        expect(
            p
                .debugColours(0)
                .any((c) => c & 0xFFFFFF == sparkCasing & 0xFFFFFF),
            cells == 5);
        p.removeFromParent();
        await game.ready();
        effects.dispose();
      }
      expect(
          materialLayers(EffectMaterial.sparks, EffectForm.trail)
              .single
              .light!
              .casing,
          isTrue);
    });
  });
}
