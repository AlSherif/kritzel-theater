// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/kelvin.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart';

/// The stage's light rig (plan light-rig, T1; ADR-0036): the key's horizon fade, the side
/// falloff and the edge glow's place, the rig a time and a weather make (the night strengths,
/// the floor, the weather's factors), and the mix of two rigs (every field; the arc travels).

const _night = TimeLook(
    sky: 0xFF2B3870,
    ground: 0xFF3A4A84,
    key: KeyLight(arc: 200),
    isNight: true);

const _noon = TimeLook(
    sky: 0xFFDDE6F5,
    ground: 0xFFF0EEE6,
    key: KeyLight(colour: 0xFFFFF3E9, strength: 0.16, arc: 90));

const _sunset = TimeLook(
    sky: 0xFF7C78C2,
    ground: 0xFFEBA98A,
    key: KeyLight(colour: 0xFFFFB165, strength: 0.5, arc: 175),
    glow: 0xFFFFA15C,
    glowStrength: 0.46,
    glowReach: 0.6);

void main() {
  group('the key', () {
    test('shines fully between the horizons, fades at them, none below', () {
      const k = KeyLight(strength: 0.5);
      expect(k.copyWith(arc: 90).shining, 0.5);
      expect(k.copyWith(arc: 1).shining, closeTo(0.25, 1e-9));
      expect(k.copyWith(arc: 179).shining, closeTo(0.25, 1e-9));
      expect(k.copyWith(arc: 0).shining, 0);
      expect(k.copyWith(arc: 200).shining, 0);
      expect(k.copyWith(arc: -20).shining, 0);
    });

    test('lights its own side fully and the far side at 0.45', () {
      expect(sideFalloff(0, 0), 1);
      expect(sideFalloff(0, 1), closeTo(0.45, 1e-9));
      expect(sideFalloff(180, 1), closeTo(1, 1e-9));
      expect(sideFalloff(180, 0), closeTo(0.45, 1e-9));
      // Overhead: even.
      expect(sideFalloff(90, 0), closeTo(1, 1e-9));
      expect(sideFalloff(90, 1), closeTo(1, 1e-9));
    });

    test('the edge glow travels with the sun: low left, above, low right', () {
      final dawn = glowFrom(3), noon = glowFrom(90), sunset = glowFrom(177);
      expect(dawn.x, lessThan(0));
      expect(noon.x, closeTo(0.5, 1e-9));
      expect(noon.y, lessThan(0));
      expect(sunset.x, greaterThan(1));
      expect(dawn.y, greaterThan(noon.y));
    });
  });

  group('a time under a weather', () {
    test('the night strengths: about 0.31, 0.25 and 0.20', () {
      double luma(NightStrength s) =>
          rigOf(_night, WeatherLook.clear, strength: s).ambientLuminance;
      expect(luma(NightStrength.soft), closeTo(0.31, 0.03));
      expect(luma(NightStrength.normal), closeTo(0.25, 0.03));
      expect(luma(NightStrength.strong), closeTo(0.20, 0.02));
      expect(luma(NightStrength.strong),
          greaterThanOrEqualTo(minAmbientLuminance - 0.001));
      // A day ignores the strength.
      expect(rigOf(_noon, WeatherLook.clear, strength: NightStrength.strong),
          rigOf(_noon, WeatherLook.clear, strength: NightStrength.soft));
    });

    test('the floor lifts a black night, keeping its hue', () {
      const black =
          TimeLook(sky: 0xFF000000, ground: 0xFF101040, isNight: true);
      final rig = rigOf(black, WeatherLook.clear,
          strength: NightStrength.strong, moodDarken: 0.4);
      expect(
          lumaOf(rig.sky), greaterThanOrEqualTo(minAmbientLuminance - 0.005));
      expect(lumaOf(rig.ground),
          greaterThanOrEqualTo(minAmbientLuminance - 0.005));
      expect(rig.ground & 0xFF, greaterThan((rig.ground >> 16) & 0xFF),
          reason: 'still blue');
    });

    test('the weather scales the ambient and the key and sets the rest', () {
      const rainy = WeatherLook(
          ambientMul: 0xFFB2BCCB,
          keyMul: 0,
          saturation: 0.7,
          contrast: 0.95,
          shadows: RigShadows.none,
          skyBand: 0.25);
      final rig = rigOf(_sunset, rainy, strength: NightStrength.normal);
      expect(
          rig.ambientLuminance,
          lessThan(
              rigOf(_sunset, WeatherLook.clear, strength: NightStrength.normal)
                  .ambientLuminance));
      expect(rig.key.strength, 0);
      expect(rig.glow, isNull, reason: 'no key, no glow');
      expect(rig.saturation, 0.7);
      expect(rig.contrast, 0.95);
      expect(rig.shadows, RigShadows.none);
      expect(rig.skyBand, 0.25);
      const snowy = WeatherLook(groundMul: 1.06, shadows: RigShadows.soft);
      final snow = rigOf(_noon, snowy, strength: NightStrength.normal);
      expect(lumaOf(snow.ground), greaterThan(lumaOf(_noon.ground)));
    });

    test('sunny lends a time without a glow its warm glow from above', () {
      const sunny = WeatherLook(
          keyMul: 1.15,
          glowMul: 1.25,
          glow: 0xFFFFEFD0,
          glowStrength: 0.16,
          glowReach: 0.4);
      final noon = rigOf(_noon, sunny, strength: NightStrength.normal);
      expect(noon.glow, 0xFFFFEFD0);
      expect(noon.glowReach, 0.4);
      expect(noon.key.strength, closeTo(0.16 * 1.15, 1e-9));
      final sunset = rigOf(_sunset, sunny, strength: NightStrength.normal);
      expect(sunset.glow, 0xFFFFA15C);
      expect(sunset.glowStrength, closeTo(0.46 * 1.25, 1e-9));
      expect(
          rigOf(_noon, WeatherLook.clear, strength: NightStrength.normal).glow,
          isNull);
    });

    test('the darkness: 0 at noon, high but apart at night', () {
      double dark(TimeLook t, NightStrength s) =>
          rigOf(t, WeatherLook.clear, strength: s).darkness;
      expect(dark(_noon, NightStrength.normal), 0);
      expect(dark(_night, NightStrength.normal), inExclusiveRange(0.7, 0.95));
      expect(dark(_night, NightStrength.soft),
          lessThan(dark(_night, NightStrength.normal)));
      expect(dark(_night, NightStrength.strong),
          greaterThan(dark(_night, NightStrength.normal)));
      expect(LightRig.asDrawn.darkness, 0);
      expect(LightRig.asDrawn.isAsDrawn, isTrue);
    });
  });

  group('two rigs mixed', () {
    final a = rigOf(_noon, WeatherLook.clear, strength: NightStrength.normal);
    final b = LightRig(
      sky: 0xFF7C78C2,
      ground: 0xFFEBA98A,
      key: KeyLight(colour: kelvinColour(2300), strength: 0.5, arc: 175),
      glow: 0xFFFFA15C,
      glowStrength: 0.46,
      glowReach: 0.6,
      practicals: const [Practical(x: 0.2, y: 0.5, rx: 0.1, ry: 0.1)],
      saturation: 0.7,
      contrast: 1.1,
      skyBand: 0.3,
      fog: 0xFFDADFE4,
      fogTop: 0.42,
      fogBottom: 0.16,
      shadows: RigShadows.soft,
    );

    test('the ends are the rigs', () {
      expect(mixRigs(a, b, 0), a);
      expect(mixRigs(a, b, 1), b);
      expect(mixRigs(a, b, -1), a);
      expect(mixRigs(a, b, 2), b);
    });

    test('every field moves between them', () {
      final m = mixRigs(a, b, 0.5);
      bool between(int x, int y, int v) {
        for (final shift in [16, 8, 0]) {
          final lo = (x >> shift) & 0xFF, hi = (y >> shift) & 0xFF;
          final c = (v >> shift) & 0xFF;
          if (c < (lo < hi ? lo : hi) || c > (lo < hi ? hi : lo)) return false;
        }
        return true;
      }

      expect(between(a.sky, b.sky, m.sky), isTrue);
      expect(between(a.ground, b.ground, m.ground), isTrue);
      expect(between(a.key.colour, b.key.colour, m.key.colour), isTrue);
      expect(m.key.strength, closeTo(0.33, 1e-9));
      expect(m.key.arc, closeTo(132.5, 1e-9));
      expect(m.glow, 0xFFFFA15C,
          reason: 'from no glow only the strength moves');
      expect(m.glowStrength, closeTo(0.23, 1e-9));
      expect(m.glowReach, closeTo((a.glowReach + 0.6) / 2, 1e-9));
      expect(m.practicals.single.strength, closeTo(0.5, 1e-9));
      expect(m.practicals.single.x, 0.2, reason: 'fades in at its place');
      expect(m.saturation, closeTo(0.85, 1e-9));
      expect(m.contrast, closeTo(1.05, 1e-9));
      expect(m.skyBand, closeTo(0.15, 1e-9));
      expect(m.fog, 0xFFDADFE4, reason: 'from no fog only the amount moves');
      expect(m.fogTop, closeTo(0.21, 1e-9));
      expect(m.fogBottom, closeTo(0.08, 1e-9));
      expect(mixRigs(a, b, 0.4).shadows, a.shadows);
      expect(mixRigs(a, b, 0.6).shadows, b.shadows);
    });

    test('the arc rises monotonically, forward from a night to a morning', () {
      var last = -1.0;
      for (var i = 0; i <= 20; i++) {
        final arc = mixRigs(a, b, i / 20).key.arc;
        expect(arc, greaterThanOrEqualTo(last));
        last = arc;
      }
      const night = LightRig(key: KeyLight(arc: 200));
      const morning =
          LightRig(key: KeyLight(colour: 0xFFFFDABC, strength: 0.3, arc: 28));
      for (var i = 1; i < 20; i++) {
        final k = mixRigs(night, morning, i / 20).key;
        // Never back over the top: under the stage (no light) or rising on the left.
        expect(k.arc < 28 || k.arc > 200, isTrue, reason: '${k.arc}');
        expect(k.shining, lessThanOrEqualTo(0.3));
      }
    });

    test('between the sun and the moon one fades out before the other fades in',
        () {
      const moon = LightRig(
          key: KeyLight(
              colour: 0xFFC9D9FF, strength: 0.34, arc: 40, moon: true));
      final quarter = mixRigs(a, moon, 0.25).key;
      expect(quarter.moon, isFalse);
      expect(quarter.arc, 90);
      expect(quarter.strength, closeTo(0.08, 1e-9));
      final three = mixRigs(a, moon, 0.75).key;
      expect(three.moon, isTrue);
      expect(three.arc, 40);
      expect(three.strength, closeTo(0.17, 1e-9));
    });
  });

  group('a drawn moon lights a time without a key (owner, 2027-01-02)', () {
    const light = DrawnMoonLight(strength: 0.16, halo: 0.2, haloReach: 0.24);
    const night = LightRig(
        sky: 0xFF2B3870,
        ground: 0xFF3A4A84,
        key: KeyLight(arc: 200),
        drawnMoon: light);
    const left = (x: 0.2, y: 0.2, shown: 1.0);

    test('it is the key from its place, with its halo round it', () {
      final rig = withDrawnMoon(night, left);
      expect(rig.key.moon, isTrue);
      expect(rig.key.strength, 0.16);
      expect(rig.key.arc, arcOfPlace(0.2, 0.2));
      expect(rig.key.shining, closeTo(0.16, 1e-9));
      expect(rig.glowAt, (x: 0.2, y: 0.2));
      expect(rig.glowStrength, closeTo(0.2, 1e-9));
      expect(rig.sky, night.sky);
      expect(withDrawnMoon(night, (x: 0.8, y: 0.2, shown: 1.0)).key.arc,
          greaterThan(90));
    });

    test('it comes and goes softly', () {
      final half = withDrawnMoon(night, (x: 0.2, y: 0.2, shown: 0.5));
      expect(half.key.strength, closeTo(0.08, 1e-9));
      expect(half.glowStrength, closeTo(0.1, 1e-9));
      expect(withDrawnMoon(night, (x: 0.2, y: 0.2, shown: 0.0)), same(night));
      expect(withDrawnMoon(night, null), same(night));
    });

    test('a time that gives it no light, a sun and a stronger moon keep theirs',
        () {
      const noon = LightRig(key: KeyLight(strength: 0.16, arc: 90));
      expect(withDrawnMoon(noon, left), same(noon));
      const moonlit = LightRig(
          key: KeyLight(strength: 0.34, arc: 40, moon: true), drawnMoon: light);
      expect(withDrawnMoon(moonlit, left), same(moonlit));
      const evening =
          LightRig(key: KeyLight(strength: 0.3, arc: 170), drawnMoon: light);
      expect(withDrawnMoon(evening, left), same(evening));
    });

    test('from a sunset to a night no light jumps', () {
      const sunset = LightRig(
          key: KeyLight(colour: 0xFFFFA15C, strength: 0.5, arc: 175),
          glow: 0xFFFFA15C,
          glowStrength: 0.46);
      var key = 0.5, glow = 0.46;
      for (var i = 1; i <= 200; i++) {
        final rig = withDrawnMoon(mixRigs(sunset, night, i / 200), left);
        expect((rig.key.shining - key).abs(), lessThan(0.03), reason: '$i');
        expect((rig.glowStrength - glow).abs(), lessThan(0.03), reason: '$i');
        key = rig.key.shining;
        glow = rig.glowStrength;
      }
      expect(key, closeTo(0.16, 1e-9));
    });

    test('a weather dims it as it dims the key', () {
      const cloudy = WeatherLook(keyMul: 0.5);
      const time = TimeLook(
          sky: 0xFF2B3870,
          ground: 0xFF3A4A84,
          key: KeyLight(arc: 200),
          isNight: true,
          drawnMoon: light);
      final rig = rigOf(time, cloudy, strength: NightStrength.normal);
      expect(rig.drawnMoon!.strength, closeTo(0.08, 1e-9));
    });
  });

  group("a key's shadow colour (plan lit-figures-and-shadows, Decision 2)", () {
    int ch(int argb, int shift) => (argb >> shift) & 0xFF;

    test('removes the key: under the grade it leaves the ambient', () {
      final rig =
          rigOf(_sunset, WeatherLook.clear, strength: NightStrength.normal);
      for (final (x, y) in [(0.2, 0.9), (0.5, 0.85), (0.9, 0.95)]) {
        final tint = shadowTintAt(rig, x, y);
        final t = y * y * (3 - 2 * y);
        final f = rig.key.shining * sideFalloff(rig.key.arc, x);
        for (final shift in [16, 8, 0]) {
          final sky = ch(rig.sky, shift) / 255,
              ground = ch(rig.ground, shift) / 255;
          final ambient = sky + (ground - sky) * t;
          final light = ambient + ch(rig.key.colour, shift) / 255 * f;
          // drawing × light × tint = drawing × ambient (within a rounding step).
          expect(light * ch(tint, shift) / 255, closeTo(ambient, 0.01),
              reason: 'x $x, channel $shift');
        }
      }
    });

    test('at sunset a shadow is blue, never grey or black', () {
      final rig =
          rigOf(_sunset, WeatherLook.clear, strength: NightStrength.normal);
      final tint = shadowTintAt(rig, 0.3, 0.9);
      // The warm key removed: blue keeps more than red.
      expect(ch(tint, 0), greaterThan(ch(tint, 16)));
      expect(lumaOf(tint), greaterThan(0.4), reason: 'not black');
    });

    test('white when the key adds nothing (a night, as drawn)', () {
      expect(
          shadowTintAt(
              rigOf(_night, WeatherLook.clear, strength: NightStrength.normal),
              0.5,
              0.9),
          0xFFFFFFFF);
      expect(shadowTintAt(LightRig.asDrawn, 0.5, 0.9), 0xFFFFFFFF);
    });
  });
}
