// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show LightPool, StageGeometry;

/// The channel of `integration_test`'s Android plugin (its image view's methods).
const _integrationTest = MethodChannel('plugins.flutter.io/integration_test');

Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  final clock = Stopwatch()..start();
  while (clock.elapsed < duration) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await tester.pump();
  }
}

/// Takes the screenshot [name] for [expectGradeUpright] through a fresh image view (Android;
/// elsewhere a plain screenshot). On the CI's x86_64 emulator `integration_test`'s image view,
/// converted once at the test's start, went stale: the screen kept an earlier page, and the
/// screenshots showed the graded stage black, while the app's own surface drew it right (Platform
/// run 51470912837's captures; plan editor-scene-looks). So the image view is reverted to the app's
/// surface, the runner's capture hook is asked for the real screen (`KRITZEL_CAPTURE <name>-surface`,
/// as evidence; see `.github/scripts/run_integration_tests.sh`), and the image view is made anew. The
/// plugin takes the conversion only once the revert has shown a frame (else it does nothing), so it
/// is asked twice, a few seconds apart; the second does nothing where the first was taken.
/// The test must have called `convertFlutterSurfaceToImage` before.
Future<List<int>> takeFreshScreenshot(
    IntegrationTestWidgetsFlutterBinding binding,
    WidgetTester tester,
    String name) async {
  if (Platform.isAndroid) {
    await _integrationTest.invokeMethod<void>('revertFlutterImage');
    await _pumpFor(tester, const Duration(seconds: 3));
    debugPrint('KRITZEL_CAPTURE $name-surface');
    await _pumpFor(tester, const Duration(seconds: 3));
    for (var i = 0; i < 2; i++) {
      await _integrationTest.invokeMethod<void>('convertFlutterSurfaceToImage');
      await _pumpFor(tester, const Duration(seconds: 3));
    }
  }
  return binding.takeScreenshot(name);
}

/// Checks on a device screenshot that a graded stage is drawn the right way up (plan
/// editor-scene-looks): the grade's light pool farthest from the stage's middle line is
/// brighter where it belongs than at the same place mirrored top to bottom (measured on a ring
/// inside the pool, around the light source's own glow). The grade shader
/// samples its input by its own coordinates, which a graphics backend can turn upside down
/// (Impeller on OpenGL ES did); a widget test can't see that, a device screenshot can.
///
/// [png] is the screenshot, [stage] the stage's rectangle on screen (logical pixels),
/// [devicePixelRatio] the screen's, [about] what the report names (the device's filter check).
/// Where it can't measure (a blank stage in the screenshot, no pool to compare), it fails with
/// "could not measure", never with "upside down". Returns both brightnesses (0..255).
Future<({double pool, double mirrored})> expectGradeUpright(List<int> png,
    ui.Rect stage, double devicePixelRatio, List<LightPool> pools,
    {String about = ''}) async {
  expect(pools, isNotEmpty,
      reason: 'could not measure: the graded stage has no light pool ($about)');
  // The pool whose mirror image lies farthest away (a pool near the middle line can't tell).
  final pool = pools.reduce((a, b) =>
      (a.at.dy - StageGeometry.height / 2).abs() >=
              (b.at.dy - StageGeometry.height / 2).abs()
          ? a
          : b);
  final mirroredY = StageGeometry.height - pool.at.dy;
  expect((pool.at.dy - mirroredY).abs(), greaterThan(pool.radius),
      reason: 'could not measure: the pool at ${pool.at} is too close to the '
          'middle line to tell ($about)');
  final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  // The mean brightness on a ring around the pool's centre, at 0.55 of its radius: the pool's
  // lit area, away from the light source's own glow, which is drawn over the grade the right
  // way up whatever the grade does. Points off the stage are left out, at both places alike.
  final ring = [
    for (var k = 0; k < 12; k++)
      ui.Offset(math.cos(k * math.pi / 6), math.sin(k * math.pi / 6)) *
          (pool.radius * 0.55),
  ].where((d) {
    bool onStage(double x, double y) =>
        x >= 0 &&
        y >= 0 &&
        x <= StageGeometry.width &&
        y <= StageGeometry.height;
    final x = pool.at.dx + d.dx;
    return onStage(x, pool.at.dy + d.dy) && onStage(x, mirroredY + d.dy);
  }).toList();
  expect(ring.length, greaterThanOrEqualTo(3),
      reason: 'could not measure: the pool at ${pool.at} has too little of its '
          'ring on the stage ($about)');
  double brightness(double y) {
    var sum = 0.0;
    var n = 0;
    for (final d in ring) {
      final sx =
          stage.left + (pool.at.dx + d.dx) / StageGeometry.width * stage.width;
      final sy = stage.top + (y + d.dy) / StageGeometry.height * stage.height;
      final px = (sx * devicePixelRatio).round();
      final py = (sy * devicePixelRatio).round();
      if (px < 0 || py < 0 || px >= image.width || py >= image.height) continue;
      final o = (py * image.width + px) * 4;
      sum += 0.2126 * data.getUint8(o) +
          0.7152 * data.getUint8(o + 1) +
          0.0722 * data.getUint8(o + 2);
      n++;
    }
    expect(n, greaterThan(0),
        reason: 'could not measure: the ring at y $y is off the screenshot');
    return sum / n;
  }

  // A blank stage (a capture or a driver that drew nothing) can't tell up from down.
  var darkest = 255.0, brightest = 0.0;
  for (var gx = 1; gx < 8; gx++) {
    for (var gy = 1; gy < 5; gy++) {
      final px =
          ((stage.left + stage.width * gx / 8) * devicePixelRatio).round();
      final py =
          ((stage.top + stage.height * gy / 5) * devicePixelRatio).round();
      if (px < 0 || py < 0 || px >= image.width || py >= image.height) continue;
      final o = (py * image.width + px) * 4;
      final l = 0.2126 * data.getUint8(o) +
          0.7152 * data.getUint8(o + 1) +
          0.0722 * data.getUint8(o + 2);
      darkest = math.min(darkest, l);
      brightest = math.max(brightest, l);
    }
  }
  final lit = brightness(pool.at.dy);
  final mirrored = brightness(mirroredY);
  image.dispose();
  // The rings count too: a dark night may be even wherever the grid falls.
  darkest = math.min(darkest, math.min(lit, mirrored));
  brightest = math.max(brightest, math.max(lit, mirrored));
  expect(brightest - darkest, greaterThan(20),
      reason: 'could not measure: the stage is blank in the screenshot '
          '(brightness ${darkest.round()}..${brightest.round()}; $about)');
  expect(lit, greaterThan(mirrored + 15),
      reason:
          'the light pool at ${pool.at} is darker ($lit) than its mirror image '
          '($mirrored): the graded stage is drawn upside down ($about)');
  return (pool: lit, mirrored: mirrored);
}
