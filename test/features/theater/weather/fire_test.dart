// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/effects/domain/stage_detail.dart';
import 'package:kritzel_theater/features/theater/weather/domain/material_looks.dart';
import 'package:kritzel_theater/features/theater/weather/domain/fire.dart';
import 'package:kritzel_theater/features/theater/particles/domain/lit_recipe.dart';
import 'package:kritzel_theater/features/theater/particles/domain/particle_light.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/fire.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/lit_particles.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/materials.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/stage_effects.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/trail.dart';

/// Fire in its three forms and the trail behind a moving figure (plan effect-looks, T3).

const _night = ParticleLight(sky: 0xFF2B3870, darkness: 0.85);
const _day = ParticleLight(sky: 0xFFDDE6F5, key: 0xFFFFF3E9, keyStrength: 0.16);
const _spot = ui.Rect.fromLTWH(700, 650, 120, 40);

Set<LitKind> _kinds(Component c) =>
    {for (final f in c.children.whereType<LitParticles>()) f.recipe.kind};

void main() {
  test('every recipe stays within the caps and thins out by level', () {
    for (final recipe in [
      for (final size in FireSize.values) ...[
        flameTongues(flameHeight * size.scale),
        FireBreath.tongues(500, size.scale),
        FireBurst.tongues(size.scale),
      ],
      for (final material in EffectMaterial.values)
        for (final scale in [0.1, 1.0, 5.0])
          for (final layer
              in materialLayers(material, EffectForm.trail, scale: scale))
            if (layer.light case final light?) light,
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

  test('a flame cools from yellow to red, its core stays paler', () {
    int green(int c) => (c >> 8) & 0xFF;
    var last = 256;
    for (var age = 0.0; age <= 1; age += 0.1) {
      final g = green(flameColourAt(age));
      expect(g, lessThanOrEqualTo(last));
      expect(green(flameColourAt(age, core: true)), greaterThan(g));
      last = g;
    }
  });

  test('a breath and a burst light up at once and are dark at their end', () {
    for (final (light, length) in [
      (FireBreath.light, FireBreath.length),
      (FireBurst.light, FireBurst.length),
    ]) {
      expect(light(0), 0);
      expect(light(0.12), greaterThan(0.8));
      expect(light(length), 0);
      expect(light(length + 1), 0);
    }
  });

  testWithFlameGame('flames: what each detail level draws, by day and at night',
      (game) async {
    for (final light in [_day, _night]) {
      for (final (level, kinds) in [
        (StageDetail.full, {LitKind.flame, LitKind.ember}),
        (StageDetail.lean, {LitKind.flame}),
        (StageDetail.minimal, {LitKind.flame}),
      ]) {
        final effects = StageEffects()
          ..light = light
          ..detail = DetailBudget.of(level);
        final fire = Fire.flames(effects, place: () => _spot, seed: 3);
        await game.ensureAdd(fire);
        for (var i = 0; i < 30; i++) {
          game.update(1 / 30);
        }
        expect(_kinds(fire), kinds, reason: '$level');
        expect(fire.alive, greaterThan(0));
        final glow = fire.glow!;
        expect(glow.strength, 1);
        expect(_spot.left < glow.x && glow.x < _spot.right, isTrue);
        final recorder = ui.PictureRecorder();
        fire.renderTree(ui.Canvas(recorder));
        recorder.endRecording().dispose();
        fire.removeFromParent();
        await game.ready();
        expect(effects.budget.used, 0);
        effects.dispose();
      }
    }
  });

  testWithFlameGame(
      'flames follow their figure, hold still without a frame '
      'and go out when stopped', (game) async {
    final effects = StageEffects();
    ui.Rect? box = const ui.Rect.fromLTWH(300, 300, 200, 400);
    final fire = Fire.flames(effects,
        place: () => box, figure: true, sparks: true, smoke: true, seed: 1);
    await game.ensureAdd(fire);
    game.update(0.5);
    expect(_kinds(fire), {LitKind.flame, LitKind.ember, LitKind.smoke});
    final before = (fire.alive, fire.glow);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect((fire.alive, fire.glow), before, reason: 'only a frame moves it');
    box = box.translate(400, 0);
    game.update(1 / 60);
    expect(fire.glow!.x, closeTo(before.$2!.x + 400, 1e-6));
    // The figure leaves: no light and no new flames; it comes back burning.
    box = null;
    for (var i = 0; i < 240; i++) {
      game.update(1 / 60);
    }
    expect(fire.glow, isNull);
    expect(fire.alive, 0);
    box = const ui.Rect.fromLTWH(900, 300, 200, 400);
    game.update(0.5);
    expect(fire.glow, isNotNull);
    expect(fire.alive, greaterThan(0));
    fire.stop();
    for (var i = 0; i < 240 && fire.isMounted; i++) {
      game.update(1 / 60);
      await Future<void>.value();
    }
    expect(fire.isMounted, isFalse);
    expect(effects.budget.used, 0);
    effects.dispose();
  });

  testWithFlameGame('a breath lands in sparks, a burst leaves smoke; both end',
      (game) async {
    for (final reduced in [false, true]) {
      final effects = StageEffects()..reduceMotion = reduced;
      for (final (fire, late) in [
        (
          Fire.breath(effects,
              from: const ui.Offset(300, 500), to: const ui.Offset(900, 500)),
          LitKind.sparks
        ),
        (Fire.burst(effects, const ui.Offset(800, 500)), LitKind.smoke),
      ]) {
        await game.ensureAdd(fire);
        final seen = <LitKind>{};
        final first = _kinds(fire);
        for (var i = 0; i < 400 && fire.isMounted; i++) {
          game.update(1 / 60);
          await Future<void>.value();
          seen.addAll(_kinds(fire));
        }
        expect(first, contains(LitKind.flame));
        expect(first, isNot(contains(late)));
        expect(seen, contains(late), reason: '$late, reduced: $reduced');
        expect(fire.isMounted, isFalse);
        expect(effects.budget.used, 0);
      }
      effects.dispose();
    }
  });

  testWithFlameGame('the last tongues of a breath fly on to the target',
      (game) async {
    final effects = StageEffects();
    final fire = Fire.breath(effects,
        from: const ui.Offset(300, 500), to: const ui.Offset(900, 500));
    await game.ensureAdd(fire);
    final flames = fire.children
        .whereType<LitParticles>()
        .firstWhere((f) => f.recipe.kind == LitKind.flame);
    for (var i = 0; i < 66; i++) {
      game.update(1 / 60);
    }
    // 1.1 s: past the end, and past the flames' short fade.
    expect(flames.alive, greaterThan(0));
    fire.removeFromParent();
    await game.ready();
    effects.dispose();
  });

  testWithFlameGame('sparks fly back from a breath and all round from a burst',
      (game) async {
    final effects = StageEffects();
    Future<List<ui.Offset>> sparks(Fire fire) async {
      await game.ensureAdd(fire);
      LitParticles? field;
      for (var i = 0; i < 60 && field == null; i++) {
        game.update(1 / 60);
        await game.ready();
        field = fire.children
            .whereType<LitParticles>()
            .where((f) => f.recipe.kind == LitKind.sparks)
            .firstOrNull;
      }
      for (var i = 0; i < 6; i++) {
        game.update(1 / 60);
      }
      final t = field!.debugTransforms(0);
      fire.removeFromParent();
      await game.ready();
      return [
        for (var i = 0; i < t.length; i += 4) ui.Offset(t[i + 2], t[i + 3])
      ];
    }

    final back = await sparks(Fire.breath(effects,
        from: const ui.Offset(300, 500), to: const ui.Offset(900, 500)));
    expect(back.where((o) => o.dx < 900).length, greaterThan(back.length * 0.7),
        reason: 'back toward the figure');
    final round = await sparks(Fire.burst(effects, const ui.Offset(800, 500)));
    expect(round.where((o) => o.dy > 530), isNotEmpty, reason: 'also down');
    effects.dispose();
  });

  testWithFlameGame('flames and a trail stopped while they load still end',
      (game) async {
    final effects = StageEffects();
    for (final (c, stop) in [
      () {
        final f = Fire.flames(effects, place: () => _spot, smoke: true);
        return (f as Component, f.stop);
      }(),
      () {
        final t = Trail(effects,
            material: EffectMaterial.fire,
            figure: () => (box: _spot, foot: _spot.bottomCenter));
        return (t as Component, t.stop);
      }(),
    ]) {
      final added = game.ensureAdd(c);
      stop();
      await added;
      for (var i = 0; i < 90; i++) {
        game.update(1 / 60);
        await Future<void>.value();
      }
      expect(c.isMounted, isFalse, reason: '$c');
      expect(effects.budget.used, 0);
    }
    effects.dispose();
  });

  testWithFlameGame('still smoke at a place stays under reduced motion',
      (game) async {
    final effects = StageEffects()..reduceMotion = true;
    final smoke = smokeColumn(effects, _spot);
    await game.ensureAdd(smoke);
    for (var i = 0; i < 600; i++) {
      game.update(1 / 60);
    }
    final field = smoke.fields.single as LitParticles;
    expect(field.debugColours(0).map((c) => (c >> 24) & 0xFF),
        anyElement(greaterThan(60)));
    smoke.removeFromParent();
    await game.ready();
    effects.dispose();
  });

  group('the trail', () {
    testWithFlameGame('is left only while the figure moves; a jump is no move',
        (game) async {
      for (final material in [
        EffectMaterial.dust,
        EffectMaterial.smoke,
        EffectMaterial.sparks,
        EffectMaterial.fire,
      ]) {
        final effects = StageEffects();
        var x = 300.0;
        final trail = Trail(effects,
            material: material,
            figure: () => (
                  box: ui.Rect.fromLTWH(x - 100, 400, 200, 300),
                  foot: ui.Offset(x, 700)
                ));
        await game.ensureAdd(trail);
        void run(int frames, double step) {
          for (var i = 0; i < frames; i++) {
            x += step;
            game.update(1 / 60);
          }
        }

        run(30, 0);
        expect(trail.alive, 0, reason: '$material: it stands');
        expect(trail.glow, isNull);
        x += 600;
        run(10, 0);
        expect(trail.alive, 0, reason: '$material: it jumped');
        run(30, 6);
        expect(trail.moving, isTrue);
        expect(trail.alive, greaterThan(0), reason: '$material: it moves');
        expect(trail.glow!.x, lessThan(x), reason: 'behind it');
        final held = trail.alive;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(trail.alive, held, reason: 'the pause holds it');
        run(200, 0);
        expect(trail.alive, 0, reason: '$material: it stands again');
        trail.removeFromParent();
        await game.ready();
        expect(effects.budget.used, 0);
        effects.dispose();
      }
    });

    testWithFlameGame(
        'its light fades in and out and glides when the figure turns round',
        (game) async {
      final effects = StageEffects();
      var x = 300.0;
      final trail = Trail(effects,
          material: EffectMaterial.fire,
          figure: () => (
                box: ui.Rect.fromLTWH(x - 100, 400, 200, 300),
                foot: ui.Offset(x, 700)
              ));
      await game.ensureAdd(trail);
      var strength = 0.0;
      double? at;
      void run(int frames, double step) {
        for (var i = 0; i < frames; i++) {
          x += step;
          game.update(1 / 60);
          final glow = trail.glow;
          final now = glow?.strength ?? 0;
          expect((now - strength).abs(), lessThan(0.1), reason: 'no snap');
          strength = now;
          if (glow != null && at != null) {
            expect((glow.x - at!).abs(), lessThan(40), reason: 'no jump');
          }
          at = glow?.x;
        }
      }

      run(60, 6);
      expect(strength, closeTo(0.7, 0.01), reason: 'fainter than in the air');
      expect(trail.glow!.x, lessThan(x));
      run(150, -6);
      expect(trail.glow!.x, greaterThan(x), reason: 'behind it again');
      run(60, 0);
      expect(strength, inInclusiveRange(0.05, 0.69), reason: 'burning down');
      run(70, 0);
      expect(trail.glow, isNull);
      trail.removeFromParent();
      await game.ready();
      effects.dispose();
    });

    /// A trail of fire behind a figure whose foot is at [y], [up] units above its foot line.
    Trail fireTrail(StageEffects effects, double Function() x,
            {double y = 700, double up = 0, double pace = 1}) =>
        Trail(effects,
            material: EffectMaterial.fire,
            pace: pace,
            figure: () => (
                  box: ui.Rect.fromLTWH(x() - 100, y - 300 - up, 200, 300),
                  foot: ui.Offset(x(), y)
                ));
    List<LitParticles> fields(Trail t) =>
        t.children.whereType<LitParticles>().toList();
    LitParticles ground(Trail t) =>
        fields(t).singleWhere((f) => f.recipe.stands);
    LitParticles air(Trail t) => fields(t)
        .singleWhere((f) => f.recipe.kind == LitKind.flame && !f.recipe.stands);

    testWithFlameGame(
        'of fire stands on the ground where the figure went, burns on and goes '
        'out the oldest first', (game) async {
      for (final level in StageDetail.values) {
        final effects = StageEffects()
          ..light = _night
          ..detail = DetailBudget.of(level);
        var x = 300.0;
        final trail = fireTrail(effects, () => x);
        await game.ensureAdd(trail);
        void run(int frames, double step) {
          for (var i = 0; i < frames; i++) {
            x += step;
            game.update(1 / 60);
          }
        }

        run(70, 5);
        final flames = ground(trail);
        expect(air(trail).alive, 0, reason: 'nothing in the air');
        final there = [for (final p in flames.debugPuffs) p.at];
        expect(there.length, greaterThan(5), reason: '$level');
        for (final p in there) {
          expect(p.dy, closeTo(692, 11), reason: 'on the ground');
        }
        expect(flames.debugPuffs.every((p) => p.way == ui.Offset.zero), isTrue);
        // It turns round and goes away: what burns stays where it is.
        run(20, -5);
        expect(there.where([for (final p in flames.debugPuffs) p.at].contains),
            hasLength(greaterThan(there.length ~/ 2)));
        final light = trail.glow!.strength;
        trail.burnOut();
        x = 1400;
        run(30, 0);
        expect(flames.alive, greaterThan(0), reason: 'burns on');
        expect(trail.glow!.strength, lessThan(light));
        expect(trail.glow!.x, lessThan(700), reason: 'its light stays there');
        var embers = 0;
        for (var i = 0; i < 140 && trail.isMounted; i++) {
          embers += fields(trail)
              .singleWhere((f) => f.recipe.kind == LitKind.ember)
              .alive;
          game.update(1 / 60);
          await Future<void>.value();
        }
        expect(embers, greaterThan(0));
        for (var i = 0; i < 90 && trail.isMounted; i++) {
          game.update(1 / 60);
          await Future<void>.value();
        }
        expect(trail.isMounted, isFalse, reason: 'burnt out');
        expect(effects.budget.used, 0);
        effects.dispose();
      }
    });

    testWithFlameGame(
        'of snow lies on the ground behind who walks, never in the air behind '
        'who flies', (game) async {
      for (final up in [0.0, 200.0]) {
        final effects = StageEffects()..light = _night;
        var x = 300.0;
        final trail = Trail(effects,
            material: EffectMaterial.snow,
            figure: () => (
                  box: ui.Rect.fromLTWH(x - 100, 400 - up, 200, 300),
                  foot: ui.Offset(x, 700)
                ),
            seed: 3);
        await game.ensureAdd(trail);
        var lying = 0;
        for (var i = 0; i < 90; i++) {
          x += 6;
          game.update(1 / 60);
          lying += fields(trail)
              .single
              .debugPuffs
              .where((p) => p.way == ui.Offset.zero)
              .length;
        }
        expect(lying, up == 0 ? greaterThan(0) : 0, reason: '$up');
        trail.removeFromParent();
        await game.ready();
        effects.dispose();
      }
    });

    testWithFlameGame(
        'of fire stays in the air behind a figure that flies, by its arc or high '
        'in the picture', (game) async {
      final effects = StageEffects()..light = _night;
      for (final (y, up) in [(700.0, 140.0), (360.0, 0.0)]) {
        var x = 300.0;
        final trail = fireTrail(effects, () => x, y: y, up: up);
        await game.ensureAdd(trail);
        for (var i = 0; i < 40; i++) {
          x += 6;
          game.update(1 / 60);
        }
        expect(ground(trail).alive, 0);
        expect(air(trail).alive, greaterThan(5));
        expect(trail.glow!.strength, 1);
        trail.removeFromParent();
        await game.ready();
      }
      expect(effects.budget.used, 0);
      effects.dispose();
    });

    testWithFlameGame('ends by itself once the role has left', (game) async {
      final effects = StageEffects();
      var x = 300.0, away = false, gone = 0;
      final trail = Trail(effects,
          material: EffectMaterial.dust,
          figure: () => away
              ? null
              : (
                  box: ui.Rect.fromLTWH(x - 100, 400, 200, 300),
                  foot: ui.Offset(x, 700)
                ),
          onGone: () => gone++);
      await game.ensureAdd(trail);
      for (var i = 0; i < 30; i++) {
        x += 6;
        game.update(1 / 60);
      }
      away = true;
      for (var i = 0; i < 200 && trail.isMounted; i++) {
        game.update(1 / 60);
        await Future<void>.value();
      }
      expect(gone, 1);
      expect(trail.isMounted, isFalse);
      expect(effects.budget.used, 0);
      effects.dispose();
    });
  });
}
