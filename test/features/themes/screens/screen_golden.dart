// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../tool/themes_gallery/made_up.dart';
import '../../../support/golden.dart';
import '../../../support/look_app.dart';
import '../../../support/media.dart';

// What the goldens of converted screens share (plan design-home-library, "Checks for a
// converted screen"): a whole screen in a preset at a phone's or a tablet's size, finished
// (reduced motion: nothing is caught half drawn), at pixel ratio 1, with made-up content
// only. Linux is the reference (test/support/golden.dart).

const screenGoldenKey = ValueKey('screenGolden');

/// The sizes a screen's goldens are taken at.
const screenPhone = Size(390, 844);
const screenPhoneLandscape = Size(844, 390);
const screenTablet = Size(1024, 1366);

/// Pumps [home] in the look of [preset] at [size], with the screen's own [overrides];
/// without [still] things move and draw in.
Future<void> pumpScreen(
  WidgetTester tester, {
  required Size size,
  required Widget home,
  String preset = 'kids',
  List<Override> overrides = const [],
  Locale locale = const Locale('en'),
  double textScale = 1,
  bool still = true,
}) async {
  final media = await loadTestMedia(tester);
  await tester.runAsync(loadThemeFonts);
  setGoldenView(tester, size, pixelRatio: 1);
  await tester.pumpWidget(RepaintBoundary(
    key: screenGoldenKey,
    child: scopedLookApp(
      home: home,
      preset: preset,
      media: media,
      memory: const LookMemory(firstStartAsked: true),
      // The grown-ups' graphite is chosen "at random" per visit: the same every run.
      visits: VisitLog(random: math.Random(7)),
      locale: locale,
      textScale: textScale,
      disableAnimations: still,
      overrides: overrides,
    ),
  ));
}

/// Compares the screen pumped by [pumpScreen] with the golden file [name].
Future<void> expectScreenGolden(WidgetTester tester, String name) =>
    expectGolden(tester, name, finder: find.byKey(screenGoldenKey));

/// The made-up figure (`tool/themes_gallery/made_up.dart`) as PNG bytes, made outside the
/// fake clock: what a library's sprite read gives.
Future<Uint8List> madeUpSprite(WidgetTester tester,
        {int width = 120, int height = 160}) async =>
    (await tester.runAsync(() async {
      final image = await madeUpFigureImage(width: width, height: height);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return bytes!.buffer.asUint8List();
    }))!;
