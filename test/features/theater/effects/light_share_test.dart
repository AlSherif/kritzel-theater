// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_share.dart';
import 'package:kritzel_theater/features/theater/effects/domain/practical_choice.dart';

/// Each light takes a share of the dark (owner, 2027-01-02; ADR-0036 "Amendment: a light takes its
/// share"): the domain rule, and `withPracticals` of `shaders/stage_grade.frag` on a copy that
/// uses the rule's numbers. The widget tests can't run the shader itself; its pictures are made
/// by `test/eval/looks/light_pictures_test.dart`.
typedef _Light = (double, double, double);

void main() {
  final shader = File('shaders/stage_grade.frag').readAsStringSync();
  final code =
      shader.replaceAll(RegExp(r'//.*'), '').replaceAll(RegExp(r'\s+'), ' ');
  double number(String name) => double.parse(
      RegExp('const float $name = ([0-9.]+);').firstMatch(shader)!.group(1)!);

  double peakOf(_Light c) => math.max(c.$1, math.max(c.$2, c.$3));
  _Light each(_Light a, _Light b, double Function(double, double) f) =>
      (f(a.$1, b.$1), f(a.$2, b.$2), f(a.$3, b.$3));

  /// The light of point practicals of [colours], each at its distance and strength, over [own].
  _Light lit(_Light own, List<({int colour, double r, double strength})> on) {
    var left = 1.0;
    var tone = (0.0, 0.0, 0.0);
    for (final l in on) {
      final share = pointShare(l.r, l.strength);
      final hue = lightHueSquared(l.colour);
      left *= 1 - share;
      tone = each(tone, (hue.r, hue.g, hue.b), (t, h) => t + h * share * share);
    }
    if (left >= 1) return own;
    final most = math.max(peakOf(tone), 1e-6);
    final t = each(tone, tone, (x, _) => x / most);
    final norm = math
        .pow(math.pow(t.$1, 4) + math.pow(t.$2, 4) + math.pow(t.$3, 4), 1 / 4)
        .toDouble();
    final share = 1 - left;
    final c = each(t, t, (x, _) {
      final hue = math.sqrt(x / norm);
      return hue * (1 - (1 - hue) * LightShare.depth * left);
    });
    return each(
        own,
        c,
        (o, c) => math.max(o + (c - o) * share,
            o * (1 + (c - 1) * LightShare.dayTint * share * share)));
  }

  const night = (0.2, 0.25, 0.48);
  const lamp = 0xFFFFC070, red = 0xFFFF3030, blue = 0xFF3050FF;

  test('the shader has the same numbers and the same rule', () {
    expect(number('SHARE_GAIN'), LightShare.gain);
    expect(number('SHARE_BODY'), LightShare.body);
    expect(number('SHARE_CORE'), LightShare.core);
    expect(number('SHARE_DEPTH'), LightShare.depth);
    expect(number('DAY_TINT'), LightShare.dayTint);
    for (final line in [
      'if (uDark.x > 0.0 || c.a >= 0.5) { share = s * edge(c.a, r2); }',
      'float q = (1.0 - r2) * (1.0 - r2); '
          'float core = 1.0 / (1.0 + SHARE_CORE * r2); '
          'share = s * (1.0 + SHARE_GAIN) / (1.0 + SHARE_GAIN * s) * q * mix(core, 1.0, SHARE_BODY);',
      'tone += c.rgb * (share * share / s);',
      'if (left >= 1.0) return own; '
          'tone /= max(brightest(tone), 1e-6); '
          'vec3 e = tone * tone; '
          'vec3 lit = sqrt(tone / sqrt(sqrt(dot(e, e))));',
      // The hot cores by a soft maximum, none by day.
      'hot *= hot; bloom += hot * hot;',
      'bloom = sqrt(sqrt(bloom)) * dark;',
      'float share = 1.0 - left; '
          'if (uDark.x <= 0.0) lit *= mix(lit, vec3(1.0), 1.0 - SHARE_DEPTH * left); '
          'return max(mix(own, lit, share), own * mix(vec3(1.0), lit, DAY_TINT * share * share));',
    ]) {
      expect(code, contains(line));
    }
    // Every one of the six practicals takes its share.
    for (var i = 0; i < LightRig.maxPracticals; i++) {
      expect(code, contains('1.0 - shareOf(uP$i, uC$i, uv, tone, bloom);'));
    }
  });

  test('a point light falls off softly: nowhere flat, no edge at its radius',
      () {
    expect(pointShare(0, 1), 1);
    expect(pointShare(1, 1), 0);
    expect(pointShare(0.5, 0), 0);
    for (final s in [0.3, 0.7, 1.0]) {
      expect(pointShare(0, s), greaterThan(s - 1e-9));
      var last = pointShare(0, s);
      for (var i = 1; i <= 100; i++) {
        final now = pointShare(i / 100, s);
        expect(now, lessThan(last));
        last = now;
      }
      expect(pointShare(0.99, s), lessThan(0.001));
    }
  });

  test('however many lights overlap, none is brighter than full light', () {
    for (var n = 1; n <= 6; n++) {
      final all = lit(night,
          [for (var i = 0; i < n; i++) (colour: lamp, r: 0.1, strength: 1)]);
      expect(peakOf(all), lessThanOrEqualTo(1 + 1e-9));
      // A warm light stays warm: its weakest channel clearly below the strongest.
      expect(all.$3, lessThan(0.8), reason: '$n lamps');
    }
  });

  test('a second light of the same colour makes no place darker', () {
    for (final r in [0.1, 0.4, 0.8]) {
      const first = (colour: lamp, r: 0.3, strength: 0.8);
      final one = lit(night, [first]);
      final two = lit(night, [first, (colour: lamp, r: r, strength: 0.8)]);
      expect(two.$1, greaterThanOrEqualTo(one.$1 - 1e-9));
      expect(two.$2, greaterThanOrEqualTo(one.$2 - 1e-9));
    }
  });

  test('coloured lights stay apart: near each lamp the place has its colour',
      () {
    _Light at(double x) => lit(night, [
          (colour: red, r: x, strength: 1),
          (colour: blue, r: 1 - x, strength: 1),
        ]);
    expect(at(0.15).$1, greaterThan(1.5 * at(0.15).$3));
    expect(at(0.85).$3, greaterThan(1.5 * at(0.85).$1));
    // No crease where the brightest channel changes: the slope (about 2 here) turns gradually.
    const h = 0.005;
    for (var x = 0.3; x < 0.7; x += 0.01) {
      for (final ch in <double Function(_Light)>[(c) => c.$1, (c) => c.$3]) {
        final turn = (ch(at(x + h)) - 2 * ch(at(x)) + ch(at(x - h))) / h;
        expect(turn.abs(), lessThan(0.7), reason: 'at $x');
      }
    }
  });

  test('by day a light only tints its place a little', () {
    const day = (1.06, 1.05, 1.0);
    final c = lit(day, [(colour: lamp, r: 0, strength: 1)]);
    expect(c.$1, closeTo(day.$1, 0.07));
    expect(c.$3, greaterThan(day.$3 * (1 - LightShare.dayTint)));
  });

  test('the rules use the shader’s falloff', () {
    const point = Practical(
        x: 0.5, y: 0.5, rx: 0.4, ry: 0.4, colour: lamp, strength: 0.7);
    expect(practicalShare(point, 0.4), pointShare(0.4, 0.7));
    expect(practicalShare(point, 0.4, falloff: 4),
        closeTo(0.7 * darkFade(0.4, 4), 1e-9));
    // A spot keeps its edge, in the dark too.
    const spot = Practical(
        x: 0.5,
        y: 0.5,
        rx: 0.4,
        ry: 0.4,
        colour: lamp,
        strength: 0.7,
        inner: 0.6);
    for (final falloff in [0.0, 4.0]) {
      expect(practicalShare(spot, 0.5, falloff: falloff), closeTo(0.7, 1e-9));
      expect(practicalShare(spot, 1, falloff: falloff), 0);
    }
  });

  test('an effect\'s light is whole at night and only a hint by day', () {
    expect(effectLightAt(0), 0.125);
    expect(effectLightAt(0.5), 1);
    expect(effectLightAt(0.85), 1);
    for (var d = 0.0; d < 1; d += 0.05) {
      expect(effectLightAt(d + 0.05), greaterThanOrEqualTo(effectLightAt(d)));
    }
  });
}
