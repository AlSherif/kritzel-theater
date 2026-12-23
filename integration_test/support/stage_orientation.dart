// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show LightPool, StageGeometry;

/// Checks on a device screenshot that a graded stage is drawn the right way up (plan
/// editor-scene-looks): the grade's light pool farthest from the stage's middle line is
/// brighter where it belongs than at the same place mirrored top to bottom. The grade shader
/// samples its input by its own coordinates, which a graphics backend can turn upside down
/// (Impeller on OpenGL ES did); a widget test can't see that, a device screenshot can.
///
/// [png] is the screenshot, [stage] the stage's rectangle on screen (logical pixels),
/// [devicePixelRatio] the screen's. Returns both brightnesses (0..255) for the test's report.
Future<({double pool, double mirrored})> expectGradeUpright(List<int> png,
    ui.Rect stage, double devicePixelRatio, List<LightPool> pools) async {
  expect(pools, isNotEmpty, reason: 'the graded stage has no light pool');
  // The pool whose mirror image lies farthest away (a pool near the middle line can't tell).
  final pool = pools.reduce((a, b) =>
      (a.at.dy - StageGeometry.height / 2).abs() >=
              (b.at.dy - StageGeometry.height / 2).abs()
          ? a
          : b);
  final mirroredY = StageGeometry.height - pool.at.dy;
  expect((pool.at.dy - mirroredY).abs(), greaterThan(pool.radius),
      reason: 'the pool at ${pool.at} is too close to the middle line to tell');
  final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  double brightness(double x, double y) {
    // The mean brightness of a square a fifth of the pool's radius wide around (x, y).
    final half = pool.radius / 10;
    var sum = 0.0;
    var n = 0;
    for (var dy = -2; dy <= 2; dy++) {
      for (var dx = -2; dx <= 2; dx++) {
        final sx = stage.left +
            (x + dx * half / 2) / StageGeometry.width * stage.width;
        final sy = stage.top +
            (y + dy * half / 2) / StageGeometry.height * stage.height;
        final px = (sx * devicePixelRatio).round();
        final py = (sy * devicePixelRatio).round();
        if (px < 0 || py < 0 || px >= image.width || py >= image.height) {
          continue;
        }
        final o = (py * image.width + px) * 4;
        sum += 0.2126 * data.getUint8(o) +
            0.7152 * data.getUint8(o + 1) +
            0.0722 * data.getUint8(o + 2);
        n++;
      }
    }
    expect(n, greaterThan(0),
        reason: 'the point ($x, $y) is off the screenshot');
    return sum / n;
  }

  final lit = brightness(pool.at.dx, pool.at.dy);
  final mirrored = brightness(pool.at.dx, mirroredY);
  image.dispose();
  expect(lit, greaterThan(mirrored + 15),
      reason:
          'the light pool at ${pool.at} is darker ($lit) than its mirror image '
          '($mirrored): the graded stage is drawn upside down');
  return (pool: lit, mirrored: mirrored);
}
