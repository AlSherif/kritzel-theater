// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/cast_shadow.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart'
    show arcOfPlace;

ShadowCaster _caster(
        {String role = 'kid',
        double footX = 800,
        double footY = 800,
        double width = 180,
        double height = 315,
        double lift = 0,
        CasterView view = CasterView.side,
        bool castsNone = false}) =>
    (
      role: role,
      footX: footX,
      footY: footY,
      width: width,
      height: height,
      lift: lift,
      view: view,
      castsNone: castsNone,
    );

CastLight _lamp(double x,
        {double y = 400,
        double strength = 0.8,
        double reach = 1200,
        String? owner}) =>
    castLight(CastLightKind.point,
        x: x, y: y, strength: strength, reach: reach, owner: owner);

void main() {
  group('real shadows', () {
    test(
        'a lamp left of a figure shears its shadow right, one right of it left',
        () {
      final left = castShadowOf(_caster(), [_lamp(400)])!;
      final right = castShadowOf(_caster(), [_lamp(1200)])!;
      expect(left.shear, greaterThan(0));
      expect(right.shear, lessThan(0));
      expect(left.mild, isFalse);
      expect(left.light, 0);
      expect(left.alpha, closeTo(0.45 * 0.8 * (1 - 565.7 / 1200), 0.01));
    });

    test('a nearer lamp wins over a farther stronger one by the falloff', () {
      final near = _lamp(700, strength: 0.5, reach: 600);
      final far = _lamp(100, y: 300, strength: 1, reach: 1000);
      final shadow = castShadowOf(_caster(), [far, near])!;
      expect(shadow.light, 1);
    });

    test('the candle\'s own role casts none from it', () {
      final candle = _lamp(800, y: 600, owner: 'kid');
      expect(castShadowOf(_caster(), [candle]), isNull);
      expect(castShadowOf(_caster(role: 'cat'), [candle]), isNotNull);
    });

    test('a low key gives a longer shadow than a point light above', () {
      final sun = castLight(CastLightKind.key, strength: 0.5, arc: 172);
      final lamp = _lamp(800, y: 200);
      final low = castShadowOf(_caster(), [sun])!;
      final above = castShadowOf(_caster(), [lamp])!;
      expect(low.squash, greaterThan(above.squash));
      expect(low.shear.abs(), greaterThan(above.shear.abs()));
      expect(low.squash, lessThanOrEqualTo(ShadowTuning.maxSquash));
    });

    test('a light below the feet shears fully to the side away from it', () {
      final shadow = castShadowOf(_caster(), [_lamp(600, y: 850)])!;
      expect(shadow.shear, ShadowTuning.maxShear);
    });

    test('a beam casts only for figures inside its lit ellipse', () {
      final beam = castLight(CastLightKind.beam,
          x: 200,
          y: 100,
          strength: 0.9,
          reach: 1600,
          lit: (x: 800, y: 640, rx: 150, ry: 200));
      expect(castShadowOf(_caster(), [beam]), isNotNull);
      expect(castShadowOf(_caster(footX: 1300), [beam]), isNull);
    });

    test('a far lamp below the threshold casts none', () {
      expect(castShadowOf(_caster(), [_lamp(100, reach: 800)]), isNull);
    });
  });

  group('the mild level', () {
    test('a visible sun gives a mild contact shadow nudged away from it', () {
      final sun = mildSunOf((
        drawnSun: true,
        clearSky: false,
        sunEffect: false,
        sunnyWeather: false
      ), x: 1500, y: 100)!;
      final shadow = castShadowOf(_caster(), [sun])!;
      expect(shadow.mild, isTrue);
      expect(shadow.shear, 0);
      expect(shadow.squash, ShadowTuning.mildSquash);
      expect(shadow.dx, lessThan(0)); // away from a sun on the right
      expect(shadow.alpha, closeTo(0.25 * 0.6, 1e-9));
    });

    test('a clear sky alone (no sun drawn) gives one straight under the feet',
        () {
      // Plan lights-quick-wins, Decision 1: in place of the corner sun.
      final sun = mildSunOf((
        drawnSun: false,
        clearSky: true,
        sunEffect: false,
        sunnyWeather: false
      ))!;
      final shadow = castShadowOf(_caster(), [sun])!;
      expect(shadow.mild, isTrue);
      expect(shadow.dx, 0);
      expect(shadow.alpha, closeTo(0.25 * 0.6, 1e-9));
    });

    test('sunny weather alone gives one straight under the feet', () {
      final sun = mildSunOf((
        drawnSun: false,
        clearSky: false,
        sunEffect: false,
        sunnyWeather: true
      ))!;
      final shadow = castShadowOf(_caster(), [sun])!;
      expect(shadow.mild, isTrue);
      expect(shadow.dx, 0);
      expect(shadow.alpha, closeTo(0.25 * 0.6, 1e-9));
    });

    test('a cloudy day without a sun gives none', () {
      expect(
          mildSunOf((
            drawnSun: false,
            clearSky: false,
            sunEffect: false,
            sunnyWeather: false
          )),
          isNull);
      expect(castShadowOf(_caster(), const []), isNull);
    });

    test('a real light at the figure wins over the mild level', () {
      final sun = mildSunOf((
        drawnSun: true,
        clearSky: false,
        sunEffect: false,
        sunnyWeather: false
      ))!;
      final shadow = castShadowOf(_caster(), [sun, _lamp(500)])!;
      expect(shadow.mild, isFalse);
      expect(shadow.light, 1);
    });

    test('a weak far light falls back to the mild one', () {
      final sun = mildSunOf((
        drawnSun: false,
        clearSky: false,
        sunEffect: false,
        sunnyWeather: true
      ))!;
      final shadow = castShadowOf(_caster(), [_lamp(100, reach: 800), sun])!;
      expect(shadow.mild, isTrue);
    });
  });

  group('forced and none', () {
    test(
        'daylight with no light and no sun gives none; forced from sky a contact shadow',
        () {
      expect(castShadowOf(_caster(), const []), isNull);
      final forced =
          castShadowOf(_caster(), const [], mode: ShadowMode.forced)!;
      expect(forced.light, -1);
      expect(forced.squash, ShadowTuning.contactSquash);
      expect(forced.shear, 0);
      expect(forced.alpha, ShadowTuning.contactAlpha);
    });

    test('forced from a placed light casts from it whatever the strength', () {
      final shadow = castShadowOf(_caster(), const [],
          mode: ShadowMode.forced,
          forcedFrom: _lamp(1400, strength: 0.1),
          length: ShadowLength.long,
          hardEdge: true)!;
      expect(shadow.shear, lessThan(0));
      expect(shadow.squash, ShadowTuning.squashLong);
      expect(shadow.blur, closeTo(315 * ShadowTuning.blurHard, 1e-9));
    });

    test('the role carrying the forced light casts no shadow from it', () {
      final own = castShadowOf(_caster(), const [],
          mode: ShadowMode.forced, forcedFrom: _lamp(1400, owner: 'kid'))!;
      expect(own.light, -1);
      expect(own.squash, ShadowTuning.contactSquash);
      final other = castShadowOf(_caster(role: 'fox'), const [],
          mode: ShadowMode.forced, forcedFrom: _lamp(1400, owner: 'kid'))!;
      expect(other.shear, lessThan(0));
    });

    test('none beats auto, and a sky body casts none', () {
      expect(
          castShadowOf(_caster(), [_lamp(400)], mode: ShadowMode.none), isNull);
      expect(castShadowOf(_caster(castsNone: true), [_lamp(400)]), isNull);
    });
  });

  group('geometry', () {
    test('a lifted figure\'s shadow fades and widens', () {
      final ground = castShadowOf(_caster(), [_lamp(400)])!;
      final up = castShadowOf(_caster(lift: 95), [_lamp(400)])!;
      expect(up.alpha, lessThan(ground.alpha));
      expect(up.widen, greaterThan(1));
      expect(castShadowOf(_caster(lift: 200), [_lamp(400)]), isNull);
    });

    test('a top view gets an offset only', () {
      final shadow =
          castShadowOf(_caster(view: CasterView.top), [_lamp(400, y: 800)])!;
      expect(shadow.shear, 0);
      expect(shadow.squash, 1);
      expect(shadow.dx, greaterThan(0));
      expect(shadow.dy.abs(), lessThan(1e-9));
    });

    test('no light gives null', () {
      expect(castShadowOf(_caster(), const []), isNull);
    });
  });

  group('looming', () {
    test('stands behind its role, shifted away from a placed light', () {
      final place =
          loomingOf(_caster(), _lamp(400), size: ShadowTuning.loomBig);
      expect(place.x, 800);
      expect(place.scale, ShadowTuning.loomBig);
      expect(place.dx, greaterThan(0));
    });

    test(
        'it stands away from the key at a drawn moon, not from the mild sun '
        '(code review of plan light-rig)', () {
      final moon =
          castLight(CastLightKind.key, x: 300, y: 200, strength: 0.34, arc: 40);
      expect(loomingOf(_caster(), moon, size: ShadowTuning.loomBig).dx,
          greaterThan(0));
      final mild =
          castLight(CastLightKind.key, x: 300, y: 200, strength: 0, arc: 90);
      expect(loomingOf(_caster(), mild, size: ShadowTuning.loomBig).dx, 0);
    });

    test('a role off stage stands where asked, else in the middle', () {
      final at = loomingOf(null, null, size: 2.6, atX: 1400);
      expect(at.x, 1400);
      expect(at.dx, 0);
      expect(loomingOf(null, null, size: 2.6).x, 800);
    });
  });

  group('a drawn moon\'s shadow in a plain night (owner, 2027-01-02)', () {
    CastLight moon(double x, double y, {double gentle = 1}) =>
        castLight(CastLightKind.key,
            x: x * 1600,
            y: y * 900,
            strength: 0.15,
            arc: arcOfPlace(x, y),
            gentle: gentle);
    // How far the shadow's tip lies to the right of the feet, in heights of the figure.
    double tip(CastShadow s) => s.shear * s.squash;

    test('it falls away from the moon, the further the lower or more aside',
        () {
      final left = castShadowOf(_caster(), [moon(0.18, 0.25)])!;
      final middle = castShadowOf(_caster(), [moon(0.5, 0.25)])!;
      final right = castShadowOf(_caster(), [moon(0.82, 0.25)])!;
      final low = castShadowOf(_caster(), [moon(0.1, 0.55)])!;
      expect(tip(left), greaterThan(0.35));
      expect(tip(right), closeTo(-tip(left), 1e-9));
      expect(tip(middle), closeTo(0, 1e-9));
      expect(tip(low), greaterThan(tip(left)));
      expect(middle.squash, lessThan(left.squash));
      // Today's sun at the same place hardly leans.
      final sun = castShadowOf(_caster(), [moon(0.18, 0.25, gentle: 0)])!;
      expect(tip(sun), lessThan(0.1));
    });

    test('it is never longer or darker than a lamp\'s', () {
      final lamp = castShadowOf(_caster(), [_lamp(500)])!;
      for (var x = 0.0; x <= 1; x += 0.05) {
        for (final y in const [0.05, 0.3, 0.6, 0.95]) {
          final shadow = castShadowOf(_caster(), [moon(x, y)])!;
          expect(shadow.squash, lessThanOrEqualTo(lamp.squash + 1e-9));
          expect(shadow.shear.abs(), lessThanOrEqualTo(ShadowTuning.maxShear));
          expect(shadow.alpha, lessThan(lamp.alpha));
        }
      }
    });

    test(
        'at the rim of a lamp\'s light its shadow is no fainter than the moon\'s',
        () {
      for (var x = 0.0; x <= 1600; x += 20) {
        final lamp = _lamp(x, reach: 900);
        final both = castShadowOf(_caster(), [moon(0.18, 0.25), lamp])!;
        final alone = castShadowOf(_caster(), [moon(0.18, 0.25)])!;
        expect(both.alpha, greaterThanOrEqualTo(alone.alpha - 1e-9));
      }
    });

    test('on the way from a moonlit night the shape changes evenly', () {
      final shapes = [
        for (var g = 0.0; g <= 1; g += 0.1) moonShadowShape(67, g)
      ];
      expect(shapes.first, keyShadowShape(67));
      for (var i = 1; i < shapes.length; i++) {
        expect(shapes[i].shear - shapes[i - 1].shear, inInclusiveRange(0, 0.2));
      }
    });
  });
}
