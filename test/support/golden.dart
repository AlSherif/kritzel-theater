// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/definitions/data/bundled_fonts.dart';

// The golden test harness of the look (ADR-0031, plan themes-module, Decisions 9 and 10).
//
// Golden files are PNGs under `test/features/themes/goldens/`, at most 400 × 300 logical pixels
// at pixel ratio 2, painted with the bundled fonts (not the test font) and fixed seeds. They are
// compared with a tolerance ([goldenTolerance]) because macOS and Linux anti-alias text a little
// differently; the same files pass on both.
//
// Update them with `flutter test --update-goldens test/features/themes`.

/// The share of pixels that may differ from the golden file (0.5 %).
const goldenTolerance = 0.005;

/// The folder of the look's golden files.
const goldenDir = 'test/features/themes/goldens/';

/// The sizes every component is checked at (phone and tablet, both ways round), in logical
/// pixels.
const goldenSizes = <String, Size>{
  'phone portrait': Size(390, 844),
  'phone landscape': Size(844, 390),
  'tablet portrait': Size(1024, 1366),
  'tablet landscape': Size(1366, 1024),
};

bool _fontsLoaded = false;

/// Loads the bundled reading fonts from the repository (once per test run), so text in a golden
/// is drawn in the presets' fonts rather than the test font.
Future<void> loadThemeFonts() async {
  if (_fontsLoaded) return;
  for (final font in bundledReadingFonts) {
    final bytes = File(font.path).readAsBytesSync();
    await (FontLoader(font.family)
          ..addFont(Future.value(ByteData.sublistView(bytes))))
        .load();
  }
  _fontsLoaded = true;
}

/// A golden comparator that passes when at most [tolerance] of the pixels differ.
final class TolerantGoldenComparator extends LocalFileComparator {
  TolerantGoldenComparator(super.testFile, {this.tolerance = goldenTolerance});

  final double tolerance;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
        imageBytes, await getGoldenBytes(golden));
    if (result.passed || result.diffPercent <= tolerance) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}

/// Sets the test view to [size] logical pixels at [pixelRatio] for the rest of the test.
void setGoldenView(WidgetTester tester, Size size, {double pixelRatio = 2}) {
  tester.view
    ..physicalSize = size * pixelRatio
    ..devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
}

/// Compares what [finder] shows (default: the first [RepaintBoundary]) with the golden file
/// `goldens/<name>.png`, with the tolerant comparator.
Future<void> expectGolden(WidgetTester tester, String name,
    {Finder? finder}) async {
  final previous = goldenFileComparator;
  goldenFileComparator =
      TolerantGoldenComparator(Uri.file('${Directory.current.path}/$goldenDir'
          'golden_test.dart'));
  try {
    await expectLater(finder ?? find.byType(RepaintBoundary).first,
        matchesGoldenFile('$name.png'));
  } finally {
    goldenFileComparator = previous;
  }
}
