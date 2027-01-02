// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_share.dart'
    show pointShare;
import 'package:kritzel_theater/features/theater/effects/effects.dart';
import 'package:kritzel_theater/features/theater/weather/domain/material_looks.dart';
import 'package:kritzel_theater/features/theater/particles/domain/lit_recipe.dart';
import 'package:kritzel_theater/features/theater/particles/domain/particle_light.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_field.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_paper.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_particles.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/material_pieces.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/materials.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/stage_effects.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/weather_atlas.dart';

import '../../../support/colour_distance.dart';

/// The cells of the materials' table (plan effect-forms, T4 and T5): how their pieces start,
/// move and end.
const _day = ParticleLight(sky: 0xFFDDE6F5, key: 0xFFFFF3E9, keyStrength: 0.16);
const _who = ui.Rect.fromLTWH(700, 405, 220, 315);

MaterialField _field(
        StageEffects effects, EffectMaterial material, EffectForm form,
        {double? directionDeg, ui.Rect? at, double? ground}) =>
    MaterialField(effects, material, form,
        place: () => at ?? _who,
        follows: at == null,
        ground: ground,
        directionDeg: directionDeg,
        strength: 1,
        seed: 7);

/// The pieces' places now.
List<ui.Offset> _pieces(MaterialField field) => [
      for (final f in field.fields)
        if (f is LitParticles)
          ...f.debugPuffs.map((p) => p.at)
        else if (f is LitPaper)
          ...f.debugPieces
    ];

Future<MaterialField> _play(FlameGame game, MaterialField field) async {
  await game.ensureAdd(field);
  await game.ready();
  return field;
}

void main() {
  test('the table has a cell for every pair but those of a renderer of its own',
      () {
    final empty = {
      for (final form in EffectForm.values)
        for (final material in EffectMaterial.values)
          if (materialLayers(material, form).isEmpty)
            '${form.name}:${material.name}'
    };
    expect(empty, {
      'lasting:fire',
      'burst:fire',
      'once:hearts',
      'lasting:stars',
      'once:sparkles',
      'burst:paper',
    });
  });

  test('a new cell keeps its share of the stage\'s particles', () {
    for (final form in EffectForm.values) {
      for (final material in EffectMaterial.values) {
        final layers = materialLayers(material, form, strength: 1);
        var all = 0;
        for (final l in layers) {
          final paper = l.paper?.count ?? 0, light = l.light?.count ?? 0;
          expect(paper, lessThanOrEqualTo(40), reason: '$form $material');
          all += paper + light;
        }
        // The old cells keep their numbers (sparks 64, a fire's trail).
        final most = switch ((form, material)) {
          (_, EffectMaterial.sparks) => 64,
          // Flames in the air or on the ground, never both, and a few embers.
          (EffectForm.trail, EffectMaterial.fire) => 40 + 42 + 9,
          // Many fine grains (owner, 2027-01-02: "maybe a few more particles").
          (EffectForm.once, EffectMaterial.snow) => 32,
          (_, EffectMaterial.snow) => 112,
          (EffectForm.lasting, _) => 40,
          (EffectForm.once, EffectMaterial.fire) => 30,
          (EffectForm.once, _) => 24,
          _ => 60,
        };
        expect(all, lessThanOrEqualTo(most), reason: '$form $material');
      }
    }
  });

  group('once', () {
    for (final material in EffectMaterial.values) {
      if (materialLayers(material, EffectForm.once).isEmpty) continue;
      testWithFlameGame(
          '$material: a few, started within the window, each to its end, '
          'over in 3.5 s', (game) async {
        final effects = StageEffects()..light = _day;
        for (final l in materialLayers(material, EffectForm.once)) {
          final window = l.light?.window ?? l.paper!.window;
          expect(window, onceWindow);
          expect(l.light?.burst ?? l.paper!.burst, isTrue);
        }
        final field =
            await _play(game, _field(effects, material, EffectForm.once));
        var most = 0, last = 0, clock = 0.0;
        while (clock < 3.5) {
          game.update(1 / 60);
          clock += 1 / 60;
          final n = field.alive;
          // None starts after the window.
          if (clock > onceWindow + 0.05) {
            expect(n, lessThanOrEqualTo(last), reason: 'at $clock');
          }
          // None is cut off: the field ends only when the last is gone.
          if (field.fields
              .whereType<LitField>()
              .any((f) => f.stopping && f.alive > 0)) {
            fail('cut off at $clock');
          }
          most = math.max(most, n);
          last = n;
        }
        expect(most, greaterThan(3));
        expect(field.alive, 0);
        for (var i = 0; i < 30; i++) {
          game.update(1 / 30);
          await Future<void>.value();
        }
        expect(field.isRemoved, isTrue);
        expect(effects.budget.used, 0);
        effects.dispose();
      });
    }

    test('moves as the staying cell does and never has more pieces', () {
      for (final material in EffectMaterial.values) {
        final stays = materialLayers(material, EffectForm.lasting);
        final once = materialLayers(material, EffectForm.once);
        // Fire's and water's have numbers of their own.
        if (stays.isEmpty || once.isEmpty || material == EffectMaterial.water) {
          continue;
        }
        expect(once.length, stays.length);
        for (final (i, l) in once.indexed) {
          final s = stays[i];
          expect(l.start, s.start, reason: '$material');
          expect(l.heading, s.heading, reason: '$material');
          if ((l.light, s.light) case (final a?, final b?)) {
            expect((
              a.speed,
              a.gravity,
              a.drag,
              a.sway,
              a.spread
            ), (
              b.speed,
              b.gravity,
              b.drag,
              b.sway,
              b.spread
            ), reason: '$material');
            expect(a.count, lessThan(b.count));
          }
          if ((l.paper, s.paper) case (final a?, final b?)) {
            expect((
              a.speed,
              a.gravity,
              a.drag,
              a.sway,
              a.spreadDeg
            ), (
              b.speed,
              b.gravity,
              b.drag,
              b.sway,
              b.spreadDeg
            ), reason: '$material');
            expect(a.count, lessThan(b.count));
          }
        }
      }
    });
  });

  for (final material in EffectMaterial.values) {
    testWithFlameGame(
        '$material: a burst spreads to all sides, an impact along its '
        'direction, or up and to both sides', (game) async {
      final effects = StageEffects()..light = _day;
      const at = ui.Offset(800, 450);
      const point = ui.Rect.fromLTWH(800, 450, 0, 0);
      // What lies on the ground is thrown up, not down.
      final low =
          material == EffectMaterial.dust || material == EffectMaterial.leaves;
      Future<List<ui.Offset>> thrown(EffectForm form, [double? deg]) async {
        final field = await _play(
            game,
            _field(effects, material, form,
                at: point, ground: 1000, directionDeg: deg));
        game.update(1 / 60);
        final from = _pieces(field);
        for (var i = 0; i < 8; i++) {
          game.update(1 / 60);
        }
        final to = _pieces(field);
        field.removeFromParent();
        await game.ready();
        return [
          for (var i = 0; i < math.min(from.length, to.length); i++)
            // Against where it started, for the wide starts.
            low || material == EffectMaterial.smoke
                ? to[i] - from[i]
                : to[i] - at
        ];
      }

      if (materialLayers(material, EffectForm.burst).isNotEmpty) {
        final ways = await thrown(EffectForm.burst);
        expect(ways.where((w) => w.dx < -8), isNotEmpty);
        expect(ways.where((w) => w.dx > 8), isNotEmpty);
        expect(ways.where((w) => w.dy < -4), isNotEmpty);
        // (Sparks burst upward, as before.)
        if (!low && material != EffectMaterial.sparks) {
          expect(ways.where((w) => w.dy > 8), isNotEmpty);
        }
      }
      final right = await thrown(EffectForm.impact, 0);
      expect(
          right.where((w) => w.dx > 1).length, greaterThan(right.length * 0.8));
      final free = await thrown(EffectForm.impact);
      expect(free.where((w) => w.dx < -4), isNotEmpty);
      expect(free.where((w) => w.dx > 4), isNotEmpty);
      expect(
          free.where((w) => w.dy < 12).length, greaterThan(free.length * 0.8));
      expect(effects.budget.used, 0);
      effects.dispose();
    });
  }

  testWithFlameGame('under reduced motion a few pieces stand still and fade',
      (game) async {
    final effects = StageEffects()
      ..light = _day
      ..reduceMotion = true;
    for (final material in EffectMaterial.values) {
      for (final form in EffectForm.values) {
        final layers = materialLayers(material, form);
        if (form == EffectForm.trail || layers.isEmpty) continue;
        final field = await _play(game, _field(effects, material, form));
        for (var i = 0; i < 12; i++) {
          game.update(1 / 60);
        }
        final before = _pieces(field);
        game.update(1 / 60);
        final why = '$form $material';
        expect(field.alive, inInclusiveRange(1, 8 * layers.length),
            reason: why);
        expect(_pieces(field).toSet().containsAll(before.take(3)), isTrue,
            reason: why);
        field.stop();
        for (var i = 0; i < 30; i++) {
          game.update(1 / 30);
          await Future<void>.value();
        }
        expect(field.isRemoved, isTrue, reason: why);
      }
    }
    expect(effects.budget.used, 0);
    effects.dispose();
  });

  group('water, snow and bubbles', () {
    testWithFlameGame(
        'a drop leaves its ring on the ground of who or the place, at full only',
        (game) async {
      for (final (at, ground, line) in [
        (null, null, _who.bottom),
        (const ui.Rect.fromLTWH(300, 500, 0, 0), 640.0, 640.0),
      ]) {
        for (final level in StageDetail.values) {
          final effects = StageEffects()
            ..light = _day
            ..detail = DetailBudget.of(level);
          final field = await _play(
              game,
              _field(effects, EffectMaterial.water, EffectForm.lasting,
                  at: at, ground: ground));
          final drops = field.fields.single as LitParticles;
          final rings = <double>{};
          for (var i = 0; i < 180; i++) {
            game.update(1 / 60);
            if (drops.splashes == 0) continue;
            rings.addAll(drops.debugRings.map((p) => p.dy));
            expect(drops.debugPuffs.every((p) => p.at.dy <= line + 40), isTrue);
          }
          if (level == StageDetail.full) {
            expect(rings, isNotEmpty);
            for (final y in rings) {
              expect(y, closeTo(line, 8.5));
            }
          } else {
            expect(rings, isEmpty);
          }
          field.removeFromParent();
          await game.ready();
          effects.dispose();
        }
      }
    });

    testWithFlameGame('a bubble pops inside the picture', (game) async {
      final effects = StageEffects()..light = _day;
      final field = await _play(
          game, _field(effects, EffectMaterial.bubbles, EffectForm.lasting));
      final bubbles = field.fields.single as LitParticles;
      final pops = <ui.Offset>[];
      for (var i = 0; i < 300; i++) {
        game.update(1 / 60);
        final cells = bubbles.debugRects(0), at = bubbles.debugTransforms(0);
        for (var n = 0; n < cells.length; n += 4) {
          if (cells[n + 1] == 92) pops.add(ui.Offset(at[n + 2], at[n + 3]));
        }
      }
      expect(pops, isNotEmpty);
      const picture =
          ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);
      expect(pops.every(picture.contains), isTrue);
      field.removeFromParent();
      await game.ready();
      effects.dispose();
    });

    test('by day each stands out from light paper', () {
      const paper = 0xFFFBF7EA;
      final shown = <WeatherSprite, int>{};
      void put(WeatherSprite sprite, double x, double y, double angle,
              double scale, int colour, double alpha) =>
          shown.putIfAbsent(sprite, () => colour);
      putDrop(put, _day, x: 0, y: 0, vx: 0, vy: 90, size: 20, alpha: 1);
      putRing(put, _day, x: 0, y: 0, width: 60, k: 0, alpha: 1);
      putClump(put, _day, x: 0, y: 0, size: 20, angle: 0, alpha: 1);
      for (var pick = 0; pick < 10; pick++) {
        putBubble(put, _day,
            x: 0,
            y: 0,
            size: 40,
            age: 1,
            life: 2,
            own: rimOf(pick),
            angle: 0,
            pops: true,
            alpha: 1);
        expect(colourDistance(shown.remove(WeatherSprite.bubble)!, paper),
            greaterThanOrEqualTo(25));
      }
      expect(shown.keys, {
        WeatherSprite.drop,
        WeatherSprite.sharpDisc,
        WeatherSprite.splash0,
        WeatherSprite.clump,
      });
      for (final s in [
        WeatherSprite.drop,
        WeatherSprite.splash0,
        WeatherSprite.clump
      ]) {
        expect(colourDistance(shown[s]!, paper), greaterThanOrEqualTo(25),
            reason: '$s');
      }
    });

    test('snow is white with a thin cool shade, never a grey cloud', () {
      for (final form in EffectForm.values) {
        final recipe = materialLayers(EffectMaterial.snow, form).single.light!;
        expect(recipe.kind, LitKind.clump, reason: '$form');
        final sizes = recipe.layers.map((l) => l.size);
        expect(
            sizes.reduce(math.max) / sizes.reduce(math.min), greaterThan(2.5),
            reason: '$form: flakes of several sizes');
      }
      for (final size in [5.0, 12.0, 26.0]) {
        final drawn = <(double, int)>[];
        putClump(
            (sprite, x, y, angle, scale, colour, alpha) =>
                drawn.add((scale * 26, colour)),
            _day,
            x: 0,
            y: 0,
            size: size,
            angle: 0,
            alpha: 1);
        final [(shade, cool), (body, white)] = drawn;
        expect(body, size);
        expect(shade - body, lessThanOrEqualTo(4.5), reason: 'a thin shade');
        expect(colourDistance(white, 0xFFFFFFFF), lessThan(12));
        final (hue, saturation) = hueAndSaturation(cool);
        expect(hue, inInclusiveRange(200, 225));
        expect(saturation, greaterThan(0.25), reason: 'cool, not grey');
      }
    });

    testWithFlameGame('a flake that melts already doesn\'t grow as it lands',
        (game) async {
      final effects = StageEffects()
        ..light = _day
        ..detail = DetailBudget.of(StageDetail.full);
      var landed = 0;
      for (final up in [0.0, 60.0, 120.0]) {
        final field = await _play(
            game,
            _field(effects, EffectMaterial.snow, EffectForm.burst,
                at: _who.bottomCenter - ui.Offset(0, up) & ui.Size.zero,
                ground: _who.bottom));
        final snow = field.fields.single as LitParticles;
        // How much of each is left; a flake is known by its size.
        final left = <double, double>{};
        for (var i = 0; i < 120; i++) {
          game.update(1 / 60);
          for (final p in snow.debugPuffs) {
            final now = math.min(1.0, (1 - p.age / p.life) / 0.25);
            expect(now, lessThanOrEqualTo((left[p.size] ?? 1) + 1e-6));
            left[p.size] = now;
            if (p.way == ui.Offset.zero && now < 1) landed++;
          }
        }
        field.removeFromParent();
        await game.ready();
      }
      expect(landed, greaterThan(0));
      effects.dispose();
    });

    testWithFlameGame(
        'thrown snow comes down and lies on the ground for a moment, with a few '
        'glints at full only', (game) async {
      for (final level in StageDetail.values) {
        final effects = StageEffects()
          ..light = _day
          ..detail = DetailBudget.of(level);
        final field = await _play(
            game,
            _field(effects, EffectMaterial.snow, EffectForm.impact,
                at: _who.bottomCenter & ui.Size.zero));
        final snow = field.fields.single as LitParticles;
        var lying = 0, glints = 0;
        final atRest = <ui.Offset, int>{};
        for (var i = 0; i < 90; i++) {
          game.update(1 / 60);
          lying = 0;
          for (final p in snow.debugPuffs) {
            if (p.way != ui.Offset.zero) continue;
            lying++;
            expect(p.at.dy, closeTo(_who.bottom, 12));
            atRest.update(p.at, (n) => n + 1, ifAbsent: () => 1);
          }
          glints = math.max(
              glints,
              [
                for (var l = 0; l < snow.layers; l++)
                  snow.debugColours(l).where((c) => c & 0xFFFFFF == 0x4FA3EE)
              ].expand((c) => c).length);
        }
        expect(atRest.length, greaterThan(snow.target ~/ 4), reason: '$level');
        expect(atRest.values.reduce(math.max), greaterThan(20));
        if (level == StageDetail.full) {
          expect(glints, inInclusiveRange(1, 20));
        } else {
          expect(glints, 0);
        }
        expect(lying, lessThanOrEqualTo(snow.target));
        field.removeFromParent();
        await game.ready();
        expect(effects.budget.used, 0);
        effects.dispose();
      }
    });

    test('a tint colours drops, rings, bubbles and clumps', () {
      const red = 0xFFD03030;
      int hue(void Function(PutPiece put) draw) {
        late final int first;
        var n = 0;
        draw((sprite, x, y, angle, scale, colour, alpha) {
          if (n++ == 0) first = colour;
        });
        return first;
      }

      for (final (name, draw) in <(String, void Function(PutPiece, int))>[
        (
          'drop',
          (put, own) => putDrop(put, _day,
              own: own, x: 0, y: 0, vx: 0, vy: 90, size: 20, alpha: 1)
        ),
        (
          'ring',
          (put, own) => putRing(put, _day,
              own: own, x: 0, y: 0, width: 60, k: 0, alpha: 1)
        ),
        (
          'clump',
          (put, own) => putClump(put, _day,
              own: own, x: 0, y: 0, size: 20, angle: 0, alpha: 1)
        ),
      ]) {
        final colour = hue((put) => draw(put, red));
        expect((colour >> 16) & 0xFF, greaterThan((colour & 0xFF) + 60),
            reason: name);
      }
    });

    test('their sprites fill free cells: no cell overlaps another', () async {
      final rects = WeatherAtlas.rects.entries.toList();
      const mine = {
        WeatherSprite.bubble,
        WeatherSprite.pop0,
        WeatherSprite.pop1,
        WeatherSprite.clump,
        WeatherSprite.drop,
      };
      for (final a in rects) {
        if (!mine.contains(a.key)) continue;
        expect(
            (ui.Offset.zero & WeatherAtlas.size).intersect(a.value), a.value);
        for (final b in rects) {
          if (a.key == b.key) continue;
          expect(a.value.overlaps(b.value), isFalse,
              reason: '${a.key} ${b.key}');
        }
      }
      // Each has its drawing, and none spills over its cell's edge.
      final atlas = WeatherAtlas.build();
      final data = (await atlas.image.toByteData())!;
      for (final sprite in mine) {
        final r = WeatherAtlas.rects[sprite]!;
        var inside = 0, edge = 0;
        for (var y = r.top.toInt(); y < r.bottom; y++) {
          for (var x = r.left.toInt(); x < r.right; x++) {
            final a = _alpha(data, x, y);
            inside = math.max(inside, a);
            if (x == r.left ||
                y == r.top ||
                x == r.right - 1 ||
                y == r.bottom - 1) {
              edge = math.max(edge, a);
            }
          }
        }
        expect(inside, greaterThan(150), reason: '$sprite');
        expect(edge, 0, reason: '$sprite');
      }
      atlas.dispose();
    });
  });

  test(
      'stars and sparkles light the stage pale and faint, fire and sparks warm',
      () {
    for (final form in EffectForm.values) {
      for (final material in [EffectMaterial.stars, EffectMaterial.sparkles]) {
        // In their own gold, and in one a story asks for.
        for (final asked in [null, 0xFFFFC020]) {
          final shine = materialShine(material, form, asked)!;
          expect(shine & 0xFF, greaterThan(0xB0), reason: '$material $form');
        }
        // A light takes a share of the dark: a third of it at most in the middle.
        expect(pointShare(0, materialGlow(material, form)!.strongest),
            lessThan(0.37));
      }
      expect(materialShine(EffectMaterial.sparks, form, null), 0xFFFFB262);
      expect(
          materialShine(EffectMaterial.sparks, form, 0xFF3060FF), 0xFF3060FF);
      expect(materialShine(EffectMaterial.fire, form, null), isNull);
      expect(materialShine(EffectMaterial.hearts, form, null), isNull);
    }
  });
}

int _alpha(ByteData data, int x, int y) =>
    data.getUint8((y * WeatherAtlas.size.width.toInt() + x) * 4 + 3);
