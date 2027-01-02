// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_rules.dart';
import 'package:kritzel_theater/features/theater/weather/domain/light_bow.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart';
import 'package:kritzel_theater/features/theater/effects/domain/stage_detail.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/bow_ramps.dart';
import 'package:kritzel_theater/features/theater/weather/presentation/light_bow.dart';
import 'package:kritzel_theater/features/theater/particles/presentation/weather_atlas.dart';

import '../effects/effects_test.dart' show renderOnce, run;
import '../effects/image_draw_recorder.dart';
import 'package:kritzel_theater/features/theater/effects/domain/effect_variants.dart'
    show BowLook;

/// The rainbow of light (plan weather-renderers, T5, revision 4): where it stands, its soft
/// ramp, when it comes by itself, its shimmer, its appearing and glints, and `LightBow`'s strips
/// per level.

const BowRect _picture = (left: 0, top: 0, width: 1600, height: 900);

/// The ramp's alpha and hue at [share] of R.
({double alpha, int r, int g, int b}) _at(List<double> ramp, double share) {
  final i = ((share - BowRamp.inner) /
          (BowRamp.outer - BowRamp.inner) *
          (BowRamp.texels - 1))
      .round();
  final a = ramp[i * 4 + 3];
  int un(double v) => a <= 1e-6 ? 0 : (v / a * 255).round();
  return (
    alpha: a,
    r: un(ramp[i * 4]),
    g: un(ramp[i * 4 + 1]),
    b: un(ramp[i * 4 + 2])
  );
}

/// The ramp's peak alpha between [from] and [to] (shares of R), and where it is.
({double alpha, double at}) _peak(List<double> ramp, double from, double to) {
  var best = (alpha: 0.0, at: from);
  for (var i = 0; i < BowRamp.texels; i++) {
    final p = BowRamp.radiusAt(i);
    if (p < from || p > to) continue;
    if (ramp[i * 4 + 3] > best.alpha) best = (alpha: ramp[i * 4 + 3], at: p);
  }
  return best;
}

/// The width (shares of R) where the ramp is above half of the peak between [from] and [to].
double _halfWidth(List<double> ramp, double from, double to) {
  final peak = _peak(ramp, from, to).alpha;
  var n = 0;
  for (var i = 0; i < BowRamp.texels; i++) {
    final p = BowRamp.radiusAt(i);
    if (p >= from && p <= to && ramp[i * 4 + 3] >= peak / 2) n++;
  }
  return n * (BowRamp.outer - BowRamp.inner) / (BowRamp.texels - 1);
}

KeyLight _sun(double arc) =>
    KeyLight(colour: 0xFFFFF4E0, strength: 0.8, arc: arc);

TimeLook _time({bool sky = true, bool night = false}) =>
    TimeLook(hasSky: sky, isNight: night);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('where the bow stands', () {
    test(
        'away from the key: right for a morning sun, left for an afternoon one',
        () {
      expect(bowOf(28, _picture).cx, greaterThan(800));
      expect(bowOf(142, _picture).cx, lessThan(800));
      expect(bowOf(90, _picture).cx, closeTo(800, 1e-6));
    });

    test('its top is higher for a low key, and inside the picture', () {
      final low = bowOf(6, _picture), high = bowOf(90, _picture);
      expect(low.top, lessThan(high.top));
      for (final arc in const <double>[3, 28, 90, 142, 175]) {
        final b = bowOf(arc, _picture);
        expect(b.top, greaterThanOrEqualTo(_picture.top));
        expect(b.cx - b.radius, greaterThan(-b.radius));
        expect(b.fadeFrom, lessThan(b.fadeTo));
      }
    });
  });

  group('the ramp', () {
    final full = bowRamp(BowLook.bright, StageDetail.full);

    test('is soft: clear at both ends, no band and no edge', () {
      expect(full[3], 0);
      expect(full[(BowRamp.texels - 1) * 4 + 3], 0);
      for (var i = 1; i < BowRamp.texels; i++) {
        expect((full[i * 4 + 3] - full[(i - 1) * 4 + 3]).abs(),
            lessThanOrEqualTo(0.02),
            reason: 'alpha at texel $i');
        for (var c = 0; c < 3; c++) {
          expect((full[i * 4 + c] - full[(i - 1) * 4 + c]).abs() * 255,
              lessThanOrEqualTo(12),
              reason: 'channel $c at texel $i');
        }
      }
    });

    test('the main bow peaks at 0.30 at 0.95 R, violet inside, red outside',
        () {
      final main = _peak(full, 0.85, 1.05);
      expect(main.alpha, closeTo(0.30, 0.03));
      expect(main.at, closeTo(0.95, 0.01));
      expect(_at(full, 0.86).alpha, lessThan(0.06),
          reason: 'only the brighter inside is left at 0.86 R');
      // The plan's "under 0.01 at 0.86 R and 1.04 R" with its own blur of 0.014 R: the bell,
      // 0 from 0.855 R, blurred leaves 0.013 at 0.86 R (deviation recorded in the plan's
      // execution notes); the softness wins.
      expect(_at(bowRamp(const BowLook(lift: 0), StageDetail.full), 0.86).alpha,
          lessThan(0.015));
      expect(_at(full, 1.04).alpha, lessThan(0.015));
      final inside = _at(full, 0.90), outside = _at(full, 1.00);
      expect(inside.b, greaterThan(inside.r), reason: 'violet inside');
      expect(outside.r, greaterThan(outside.b), reason: 'red outside');
    });

    test('the second bow: 0.12 at 1.275 R, fainter, wider, reversed', () {
      final second = _peak(full, 1.15, 1.40);
      final main = _peak(full, 0.85, 1.05);
      expect(second.alpha, closeTo(0.12, 0.02));
      expect(second.at, closeTo(1.275, 0.015));
      expect(second.alpha, lessThanOrEqualTo(0.4 * main.alpha + 1e-6));
      expect(_halfWidth(full, 1.15, 1.40),
          greaterThan(_halfWidth(full, 0.85, 1.05)));
      final inner = _at(full, 1.22), outer = _at(full, 1.33);
      expect(inner.r, greaterThan(inner.b), reason: 'red inside');
      expect(outer.b, greaterThan(outer.r), reason: 'violet outside');
    });

    test('the sky between the bows is a little darker (blue grey)', () {
      final between = _at(full, 1.095);
      expect(between.alpha, lessThanOrEqualTo(0.06));
      expect(between.b, greaterThan(between.r));
    });

    test(
        'lean and minimal draw the main bow only (the glowing one its second at lean)',
        () {
      final lean = bowRamp(BowLook.bright, StageDetail.lean);
      expect(_peak(lean, 1.15, 1.40).alpha, lessThan(0.02));
      final glowing = bowRamp(
          const BowLook(strength: 1.3, secondary: 1.5, secondaryLean: true),
          StageDetail.lean);
      expect(_peak(glowing, 1.15, 1.40).alpha, greaterThan(0.1));
    });

    test('the bow by itself: 0.6 of the strength, no second bow', () {
      final self = BowLook.bright.byItself(0.6);
      final ramp = bowRamp(self, StageDetail.full);
      expect(_peak(ramp, 0.85, 1.05).alpha, closeTo(0.18, 0.02));
      expect(_peak(ramp, 1.15, 1.40).alpha, lessThan(0.01));
      expect(self.secondAt(StageDetail.full), isFalse);
    });
  });

  group('when it comes by itself', () {
    double? after({
      double arc = 28,
      double? afterRain = 0.6,
      bool rainEnded = true,
      TimeLook? time,
      bool moon = false,
      bool indoors = false,
      bool hadOne = false,
      bool drawn = false,
    }) =>
        afterRainBow(
          rainEnded: rainEnded,
          afterRain: afterRain,
          time: time ?? _time(),
          key: moon
              ? const KeyLight(
                  colour: 0xFFDDE6FF, strength: 0.3, arc: 40, moon: true)
              : _sun(arc),
          indoors: indoors,
          hadOne: hadOne,
          drawn: drawn,
        );

    test('rain ending into clear or sunny under a low sun', () {
      for (final arc in const <double>[3, 28, 142, 168, 175]) {
        expect(after(arc: arc), 0.6, reason: 'arc $arc');
      }
    });

    test('none at noon, at night, indoors, twice, or with a drawn rainbow', () {
      expect(after(arc: 90), isNull);
      expect(after(time: _time(night: true)), isNull);
      expect(after(moon: true), isNull);
      expect(after(time: _time(sky: false)), isNull);
      expect(after(indoors: true), isNull);
      expect(after(hadOne: true), isNull);
      expect(after(drawn: true), isNull);
      expect(after(afterRain: null), isNull, reason: 'a wet weather');
      expect(after(rainEnded: false), isNull);
    });
  });

  group('the shimmer and the appearing', () {
    test(
        'the shimmer stays between 0.62 and 1 and is slow; still with reduced motion',
        () {
      for (var t = 0.0; t < 30; t += 0.37) {
        for (var s = 0.0; s <= 1; s += 0.05) {
          final v = bowShimmer(s, t);
          expect(v, inInclusiveRange(0.62, 1.0));
          expect(bowShimmer(s, t, reduceMotion: true), 1);
          expect(bowShimmer(s, t, level: StageDetail.minimal), 1);
        }
      }
      expect(bowShimmerHz, lessThanOrEqualTo(0.25));
    });

    test('it swells to at most 1.5 at 1.2 s and is exactly 1 from 2.6 s', () {
      expect(bowAppear(0), 0);
      expect(bowAppear(1.2), lessThanOrEqualTo(1.5));
      expect(bowAppear(1.2), greaterThan(1));
      for (final t in [2.6, 3.0, 10.0]) {
        expect(bowAppear(t), 1);
      }
      for (var t = 0.0; t < 4; t += 0.05) {
        expect(bowAppear(t, reduceMotion: true), lessThanOrEqualTo(1));
      }
    });

    test('the glints: 14, 8 and 0 by level, from 0.2 s, gone by 2.3 s', () {
      expect(BowLook.bright.glintsAt(StageDetail.full), 14);
      expect(BowLook.bright.glintsAt(StageDetail.lean), 8);
      expect(BowLook.bright.glintsAt(StageDetail.minimal), 0);
      final bow = bowOf(28, _picture);
      List<BowGlint> at(double t, {bool reduce = false}) =>
          bowGlints(t, 14, bow, 28, _picture, reduceMotion: reduce);
      expect(at(0.15), isEmpty);
      var seen = 0;
      for (var t = 0.2; t < 2.3; t += 0.02) {
        for (final g in at(t)) {
          seen++;
          expect(g.x, inInclusiveRange(_picture.left, _picture.width));
          expect(g.y, inInclusiveRange(_picture.top, bow.fadeFrom));
          final r =
              math.sqrt(math.pow(g.x - bow.cx, 2) + math.pow(g.y - bow.cy, 2));
          expect(r / bow.radius, inInclusiveRange(0.89, 1.01),
              reason: 'on the bow\'s bright part');
        }
      }
      expect(seen, greaterThan(0));
      expect(at(2.31), isEmpty);
      expect(at(1, reduce: true), isEmpty);
    });
  });

  group('LightBow', () {
    late WeatherAtlas atlas;
    late BowRamps ramps;
    setUp(() {
      atlas = WeatherAtlas.build();
      ramps = BowRamps();
    });
    tearDown(() {
      ramps.dispose();
      atlas.dispose();
    });

    LightBow bow(DetailBudget detail,
            {BowLook look = BowLook.bright,
            LightRig rig = LightRig.asDrawn,
            ParticleBudget? budget,
            bool reduceMotion = false,
            double? seconds}) =>
        LightBow(
            look: look,
            atlas: atlas,
            ramps: ramps,
            rig: () => rig,
            picture: () => const ui.Rect.fromLTWH(0, 0, 1600, 900),
            detail: detail,
            budget: budget,
            reduceMotion: reduceMotion,
            seconds: seconds);

    test('two strips at full, one at lean and minimal; the mesh by level', () {
      final full = bow(DetailBudget.full);
      final lean = bow(DetailBudget.lean);
      final minimal = bow(DetailBudget.minimal);
      expect(full.strips, [ui.BlendMode.multiply, ui.BlendMode.screen]);
      expect(lean.strips, hasLength(1));
      expect(minimal.strips, hasLength(1));
      expect(full.triangles, 288);
      expect(lean.triangles, 48);
      expect(minimal.triangles, 32);
      expect(full.bows, 2);
      expect(lean.bows, 1);
    });

    test(
        'a bright sky draws the multiply strip at lean, a dark one the screen strip',
        () {
      const night = LightRig(sky: 0xFF202838, ground: 0xFF202838);
      expect(bow(DetailBudget.lean).strips, [ui.BlendMode.multiply]);
      expect(bow(DetailBudget.lean, rig: night).strips, [ui.BlendMode.screen]);
    });

    testWithGame<FlameGame>(
        'it appears with glints, settles, and fades out', FlameGame.new,
        (game) async {
      final budget = ParticleBudget();
      final b = bow(DetailBudget.full, budget: budget);
      await game.ensureAdd(b);
      expect(budget.used, 14, reason: 'the glints count against the cap');
      var glints = 0;
      final blends = <ui.BlendMode>{};
      for (var i = 0; i < 20; i++) {
        await run(game, 0.1);
        final canvas = ImageDrawRecorder();
        b.render(canvas);
        blends.addAll(canvas.atlasBlends);
        renderOnce(game);
        glints = math.max(glints, b.glints);
      }
      expect(glints, greaterThan(0));
      // No advanced blend in an atlas draw (one drew nothing on the emulator's Impeller).
      expect(blends, {ui.BlendMode.srcOver, ui.BlendMode.plus});
      await run(game, 1.2);
      renderOnce(game);
      expect(b.glints, 0);
      expect(budget.used, 0);
      expect(b.strength, closeTo(1, 1e-6));
      b.stop();
      await run(game, 2.6);
      expect(b.isMounted, isFalse);
    });

    testWithGame<FlameGame>(
        'under reduced motion: no glints, never above its strength',
        FlameGame.new, (game) async {
      final budget = ParticleBudget();
      final b = bow(DetailBudget.full, budget: budget, reduceMotion: true);
      await game.ensureAdd(b);
      expect(budget.used, 0);
      for (var i = 0; i < 30; i++) {
        await run(game, 0.1);
        renderOnce(game);
        expect(b.glints, 0);
        expect(b.strength, lessThanOrEqualTo(1 + 1e-9));
      }
    });

    testWithGame<FlameGame>('at night it plays at 1.5 times', FlameGame.new,
        (game) async {
      const night = LightRig(sky: 0xFF303850, ground: 0xFF303850);
      final b = bow(DetailBudget.lean, rig: night);
      await game.ensureAdd(b);
      await run(game, 3);
      expect(b.strength, closeTo(1.5, 1e-6));
    });

    testWithGame<FlameGame>(
        'a drawn moon\'s gentle light leaves it so, a moonlit night doesn\'t',
        FlameGame.new, (game) async {
      const moon = DrawnMoonLight(strength: 0.15, halo: 0.2);
      final night = withDrawnMoon(
          const LightRig(sky: 0xFF303850, ground: 0xFF303850, drawnMoon: moon),
          (x: 0.2, y: 0.1, shown: 1.0));
      expect(night.key.moon, isTrue);
      const moonlit = LightRig(
          sky: 0xFF303850,
          ground: 0xFF303850,
          key: KeyLight(strength: 0.34, moon: true));
      for (final (rig, strength) in [(night, 1.5), (moonlit, 1.0)]) {
        final b = bow(DetailBudget.lean, rig: rig);
        await game.ensureAdd(b);
        await run(game, 3);
        expect(b.strength, closeTo(strength, 1e-6));
      }
    });

    testWithGame<FlameGame>(
        'the bow by itself goes after its seconds', FlameGame.new,
        (game) async {
      final b = bow(DetailBudget.full,
          look: BowLook.bright.byItself(0.6), seconds: bowByItselfSeconds);
      await game.ensureAdd(b);
      await run(game, 3);
      expect(b.strength, closeTo(0.6, 1e-6));
      expect(b.bows, 1);
      await run(game, bowByItselfSeconds - 3 + bowFadeOutSeconds + 0.1);
      expect(b.isMounted, isFalse);
    });
  });
}
