// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/pale_fill.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

const _size = 200;
const _centre = 100;
const _radius = 40;

/// A grey sheet (BGR 180) with fine grain everywhere (each pixel 150..210, seeded): a hole
/// filled with copied texture.
Uint8List _grainy() {
  final random = math.Random(7);
  final bgr = Uint8List(3 * _size * _size);
  for (var i = 0; i < _size * _size; i++) {
    final v = 150 + random.nextInt(61);
    bgr[3 * i] = v;
    bgr[3 * i + 1] = v;
    bgr[3 * i + 2] = v;
  }
  return bgr;
}

/// Mean and standard deviation of the blue channel over the pixels [where] holds.
(double, double) _stats(Uint8List bgr, bool Function(int x, int y) where) {
  var sum = 0.0, sq = 0.0, n = 0;
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      if (!where(x, y)) continue;
      final v = bgr[3 * (y * _size + x)].toDouble();
      sum += v;
      sq += v * v;
      n++;
    }
  }
  final mean = sum / n;
  return (mean, math.sqrt(sq / n - mean * mean));
}

/// Mean absolute change of the blue channel between [a] and [b] over the pixels [where] holds.
double _change(Uint8List a, Uint8List b, bool Function(int x, int y) where) {
  var sum = 0, n = 0;
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      if (!where(x, y)) continue;
      final i = 3 * (y * _size + x);
      sum += (a[i] - b[i]).abs();
      n++;
    }
  }
  return sum / n;
}

double _distance(int x, int y) =>
    math.sqrt(math.pow(x - _centre, 2) + math.pow(y - _centre, 2));

/// A disc hole in the middle (255 inside).
Uint8List _disc() {
  final holes = Uint8List(_size * _size);
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      final dx = x - _centre, dy = y - _centre;
      if (dx * dx + dy * dy <= _radius * _radius) holes[y * _size + x] = 255;
    }
  }
  return holes;
}

Uint8List _fade(Uint8List bgr, Uint8List holes) {
  final mat = cv.Mat.zeros(_size, _size, cv.MatType.CV_8UC3);
  try {
    mat.data.setAll(0, bgr);
    final faded = fadeFillTexture(mat, holes);
    try {
      return Uint8List.fromList(faded.data);
    } finally {
      faded.dispose();
    }
  } finally {
    mat.dispose();
  }
}

void main() {
  final grainy = _grainy();
  final holes = _disc();
  final faded = _fade(grainy, holes);
  bool deep(int x, int y) => _distance(x, y) <= _radius - 15;
  bool rim(int x, int y) =>
      holes[y * _size + x] != 0 && _distance(x, y) > _radius - 1;

  test('pixels outside the holes stay', () {
    for (var i = 0; i < holes.length; i++) {
      if (holes[i] != 0) continue;
      for (var c = 0; c < 3; c++) {
        expect(faded[3 * i + c], grainy[3 * i + c]);
      }
    }
  });

  test(
      'deep inside, the grain fades to its kept share around the surroundings\' colour',
      () {
    final (mean, spread) = _stats(faded, deep);
    final (_, before) = _stats(grainy, deep);
    // ignore: avoid_print
    print('faded grain: mean $mean, spread $spread (was $before)');
    expect(mean, closeTo(180, 3));
    expect(spread / before,
        inInclusiveRange(keptFillTexture - 0.1, keptFillTexture + 0.1));
  });

  test('at the rim the fill is nearly kept, so no seam appears', () {
    final atRim = _change(faded, grainy, rim);
    final inside = _change(faded, grainy, deep);
    // ignore: avoid_print
    print('mean change: rim $atRim, deep inside $inside');
    expect(atRim, lessThan(inside / 3));
  });

  test('no holes, no change; the result is deterministic', () {
    expect(_fade(grainy, Uint8List(_size * _size)), grainy);
    expect(_fade(grainy, holes), faded);
  });
}
