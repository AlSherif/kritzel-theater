// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

/// The soft limit of overlapping lights (owner, 2027-01-02; ADR-0036 "Amendment: the soft light
/// limit"): the curve of `withPracticals` in `shaders/stage_grade.frag`, checked on a copy that
/// takes its two numbers from the shader. The widget tests can't run the shader itself; its
/// pictures are made by `test/eval/looks/light_pictures_test.dart`.
typedef _Light = (double, double, double);

void main() {
  final shader = File('shaders/stage_grade.frag').readAsStringSync();
  double number(String name) => double.parse(
      RegExp('const float $name = ([0-9.]+);').firstMatch(shader)!.group(1)!);
  final start = number('LIMIT_START'), room = number('LIMIT_ROOM');

  double peakOf(_Light c) => math.max(c.$1, math.max(c.$2, c.$3));
  _Light add(_Light a, _Light b) => (a.$1 + b.$1, a.$2 + b.$2, a.$3 + b.$3);
  _Light most(_Light a, _Light b) =>
      (math.max(a.$1, b.$1), math.max(a.$2, b.$2), math.max(a.$3, b.$3));
  _Light times(_Light c, double f) => (c.$1 * f, c.$2 * f, c.$3 * f);

  _Light limited(_Light own, List<_Light> practicals) {
    const none = (0.0, 0.0, 0.0);
    final light = add(own, practicals.fold(none, add));
    final peak = peakOf(light);
    final from = math.max(start, peakOf(add(own, practicals.fold(none, most))));
    if (peak <= from) return light;
    return times(
        light, (from + room * (1 - math.exp((from - peak) / room))) / peak);
  }

  // A night's ambient, a warm lamp as strong as the night asks, a fire and a white pool.
  const night = (0.2, 0.25, 0.48);
  const lamp = (0.75, 0.6, 0.42);
  const fire = (0.9, 0.55, 0.25);
  const white = (0.8, 0.8, 0.8);

  test('the copy below is the shader’s curve', () {
    final code = shader.replaceAll(RegExp(r'\s+'), ' ');
    expect(
        code,
        contains(
            'float start = max(LIMIT_START, brightest(own + most)); if (peak <= start) return light; '
            'return light * ((start + LIMIT_ROOM * (1.0 - exp((start - peak) / LIMIT_ROOM))) / peak);'));
    expect(code, contains('vec3 light = own + sum; '));
  });

  test('no light and one light are exactly as without the limit, at any time',
      () {
    for (final own in [night, (0.0, 0.0, 0.0), (1.06, 1.05, 1.0)]) {
      expect(limited(own, const []), own);
      for (final light in [lamp, fire, white]) {
        expect(limited(own, [light]), add(own, light));
      }
    }
  });

  test('lights that together stay below the start are only added up', () {
    final faint = times(lamp, 0.3);
    expect(limited(night, [faint, faint]), add(add(night, faint), faint));
  });

  test('more light is never darker, and it stays below the start and its room',
      () {
    final alone = math.max(start, peakOf(add(night, fire)));
    var last = 0.0;
    for (var i = 0; i <= 200; i++) {
      final peak = peakOf(limited(night, [fire, times(fire, i / 200)]));
      expect(peak, greaterThanOrEqualTo(last));
      expect(peak, lessThanOrEqualTo(alone + room));
      last = peak;
    }
    // The roll-off starts as steep as the sum: no edge where it sets in.
    const step = 1e-4;
    final just = (step, 0.0, 0.0);
    final red = (0.9, 0.1, 0.1), dark = (0.1, 0.1, 0.1);
    expect(peakOf(limited(dark, [red, just])), closeTo(1 + step, 1e-6));
  });

  test('the hue is kept: the channels keep their shares', () {
    final plain = add(add(add(night, lamp), fire), fire);
    final soft = limited(night, [lamp, fire, fire]);
    expect(soft.$1, lessThan(plain.$1));
    expect(soft.$2 / soft.$1, closeTo(plain.$2 / plain.$1, 1e-9));
    expect(soft.$3 / soft.$1, closeTo(plain.$3 / plain.$1, 1e-9));
  });

  test('coloured lights never add up to white, however many there are', () {
    for (var n = 2; n <= 6; n++) {
      final soft = limited(night, [for (var i = 0; i < n; i++) fire]);
      // On white paper: the strongest channel full, the weakest clearly below it.
      expect(soft.$3, lessThan(0.8), reason: '$n fires');
      expect(add(night, times(fire, n.toDouble())).$3,
          greaterThan(n >= 3 ? 1 : 0.9));
    }
  });
}
