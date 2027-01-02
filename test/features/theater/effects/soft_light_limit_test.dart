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
  _Light times(_Light c, double f) => (c.$1 * f, c.$2 * f, c.$3 * f);
  _Light each(_Light a, _Light b, double Function(double, double) f) =>
      (f(a.$1, b.$1), f(a.$2, b.$2), f(a.$3, b.$3));

  _Light limited(_Light own, List<_Light> practicals) {
    const none = (0.0, 0.0, 0.0);
    final light = add(own, practicals.fold(none, add));
    final powers = practicals.fold(
        none, (a, p) => each(a, p, (x, y) => x + math.pow(y, 8)));
    final alone = each(
        each(own, powers, (x, y) => x + math.pow(y, 1 / 8)), light, math.min);
    final peak = peakOf(light);
    final from = math.max(start, peakOf(alone));
    if (peak <= from) return light;
    final soft = from + room * (1 - math.exp((from - peak) / room));
    return each(times(light, soft / peak), alone, math.max);
  }

  void expectLight(_Light light, _Light wanted, {double within = 1e-9}) {
    expect(light.$1, closeTo(wanted.$1, within));
    expect(light.$2, closeTo(wanted.$2, within));
    expect(light.$3, closeTo(wanted.$3, within));
  }

  // A night's ambient, a warm lamp as strong as the night asks, a fire and a white pool.
  const night = (0.2, 0.25, 0.48);
  const lamp = (0.75, 0.6, 0.42);
  const fire = (0.9, 0.55, 0.25);
  const white = (0.8, 0.8, 0.8);

  test('the copy above is the shader’s curve', () {
    final code = shader.replaceAll(RegExp(r'\s+'), ' ');
    for (final line in [
      'p *= p; p *= p; return p * p;',
      'vec3 light = own + sum; '
          'vec3 alone = min(own + sqrt(sqrt(sqrt(powers))), light); '
          'float peak = brightest(light); '
          'float start = max(LIMIT_START, brightest(alone)); '
          'if (peak <= start) return light; '
          'float soft = start + LIMIT_ROOM * (1.0 - exp((start - peak) / LIMIT_ROOM)); '
          'return max(light * (soft / peak), alone);',
    ]) {
      expect(code, contains(line));
    }
    // Every one of the six practicals is added and counted.
    for (var i = 0; i < 6; i++) {
      expect(
          code,
          contains(
              'practical(uP$i, uC$i, uv); sum += p; powers += eighth(p);'));
    }
  });

  test('no light and one light are exactly as without the limit, at any time',
      () {
    for (final own in [night, (0.0, 0.0, 0.0), (1.06, 1.05, 1.0)]) {
      expect(limited(own, const []), own);
      for (final light in [lamp, fire, white]) {
        expectLight(limited(own, [light]), add(own, light));
      }
    }
  });

  test('lights that together stay below the start are only added up', () {
    final faint = times(lamp, 0.3);
    expect(limited(night, [faint, faint]), add(add(night, faint), faint));
  });

  test('the sum rolls off softly and stays below the start and its room', () {
    const dark = (0.1, 0.1, 0.1), red = (0.9, 0.1, 0.1);
    var last = 0.0;
    for (var i = 0; i <= 200; i++) {
      final two = [red, (0.9 * i / 200, 0.0, 0.0)];
      final peak = peakOf(limited(dark, two));
      expect(peak, greaterThanOrEqualTo(last));
      // Two equal lights count as 9 % more than one (the soft maximum).
      expect(peak, lessThanOrEqualTo(1.1 + room));
      last = peak;
    }
    // It starts as steep as the sum: no edge where it sets in.
    expect(peakOf(limited(dark, [red, (1e-4, 0.0, 0.0)])),
        closeTo(1 + 1e-4, 1e-6));
  });

  test('one more light makes no place darker than the strongest alone', () {
    const own = (0.2, 0.25, 0.48), red = (1.0, 0.42, 0.35);
    final one = add(own, red);
    for (var n = 2; n <= 6; n++) {
      final lit = limited(own, [for (var i = 0; i < n; i++) red]);
      expect(lit.$1, greaterThanOrEqualTo(one.$1));
      expect(lit.$2, greaterThanOrEqualTo(one.$2));
      expect(lit.$3, greaterThanOrEqualTo(one.$3));
    }
  });

  test('two equal lights meet without a crease', () {
    // Two lamps side by side; the light between them along the line that joins them.
    double at(double x) {
      double lamp(double d) => 1 / (1 + 4 * d * d);
      final a = lamp(x + 0.5), b = lamp(x - 0.5);
      return limited((0.2, 0.2, 0.2), [(a, a, a), (b, b, b)]).$1;
    }

    const h = 0.005;
    double bend(double x) => (at(x + h) - 2 * at(x) + at(x - h)) / (h * h);
    // A crease in the middle would bend there about 2 × slope ÷ h (several hundred).
    expect(bend(0).abs(), lessThan(40));
  });

  test('the colour is kept: the channels scale together', () {
    // Until the strongest light alone is brighter in a channel (the test above).
    final plain = add(add(night, lamp), times(lamp, 0.5));
    final soft = limited(night, [lamp, times(lamp, 0.5)]);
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
