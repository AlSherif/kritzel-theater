// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/definitions/data/bundled_fonts.dart';

// The golden test harness of the look (ADR-0031, plan themes-module, Decisions 9 and 10).
//
// Golden files are PNGs under `test/features/themes/goldens/`, at most 400 × 300 logical pixels
// at pixel ratio 2 (the swatch and painter boards) or a board as high as its content at pixel
// ratio 1 (the component boards of plan theme-components), painted with the bundled fonts (not
// the test font) and fixed seeds, compared with a tolerance ([goldenTolerance]).
//
// Linux is the reference (Decision 10): macOS and Linux rasterize the fonts differently (about
// 9 % of a swatch board's pixels differed in PR #254's first run, far past the tolerance), so
// the files are Linux's and only a Linux run compares them. Elsewhere [expectGolden] still
// renders the widget, then skips the comparison with a note (the test shows as skipped).
//
// Update them on Linux: the workflow `goldens.yml` (run it by hand on a branch, or it runs on a
// pull request that changes the look's goldens or this harness) runs
// `flutter test --update-goldens test/features/themes` and uploads the folder as the artifact
// `look-goldens`; commit its files. On a Linux machine the same command writes them in place.
//
// The stage's goldens (plan figure-light-owned-by-lighting) use the same rules with their own
// folder and no tolerance: [expectImageGolden] compares a rendered frame's PNG exactly, so a
// lost lit edge (about 0.2 % of a frame) can't hide under the look's 0.5 %. The workflow writes
// them as the artifact `stage-goldens`.

/// The share of pixels that may differ from the golden file (0.5 %).
const goldenTolerance = 0.005;

/// Whether this run compares (and, with `--update-goldens`, writes) the golden files: only on
/// Linux, the reference (Decision 10).
bool get comparesGoldens => Platform.isLinux;

/// A folder to write every picture [expectGolden] sees into, on any platform: for looking at
/// them on a developer's machine (`KRITZEL_GOLDEN_PREVIEW=build/golden-preview flutter test
/// test/features/themes`). These are never the golden files.
final String? goldenPreviewDir = Platform.environment['KRITZEL_GOLDEN_PREVIEW'];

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
/// `goldens/<name>.png`, with the tolerant comparator; off Linux it only checks that [finder]
/// finds the widget and skips the comparison with a note ([comparesGoldens]).
Future<void> expectGolden(WidgetTester tester, String name,
    {Finder? finder}) async {
  final target = finder ?? find.byType(RepaintBoundary).first;
  expect(target, findsOneWidget);
  if (goldenPreviewDir case final dir?) {
    final bytes = await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(target);
      final image =
          await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
      final png = await image.toByteData(format: ImageByteFormat.png);
      image.dispose();
      return png!.buffer.asUint8List();
    });
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!);
  }
  if (!comparesGoldens) {
    markTestSkipped('golden "$name.png" not compared: Linux is the reference '
        '(test/support/golden.dart)');
    return;
  }
  final previous = goldenFileComparator;
  goldenFileComparator =
      TolerantGoldenComparator(Uri.file('${Directory.current.path}/$goldenDir'
          'golden_test.dart'));
  try {
    await expectLater(target, matchesGoldenFile('$name.png'));
  } finally {
    goldenFileComparator = previous;
  }
}

/// Compares the PNG [png] (a frame rendered without widgets, e.g. a game's picture) with the
/// golden file `<dir><name>.png`, allowing [tolerance] of the pixels to differ (0: exact); off
/// Linux it skips the comparison with a note, as [expectGolden] does. [goldenPreviewDir] gets a
/// copy on any platform.
Future<void> expectImageGolden(Uint8List png, String name,
    {required String dir, double tolerance = goldenTolerance}) async {
  if (goldenPreviewDir case final preview?) {
    File('$preview/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png);
  }
  if (!comparesGoldens) {
    markTestSkipped('golden "$name.png" not compared: Linux is the reference '
        '(test/support/golden.dart)');
    return;
  }
  final previous = goldenFileComparator;
  goldenFileComparator = TolerantGoldenComparator(
      Uri.file('${Directory.current.path}/${dir}golden_test.dart'),
      tolerance: tolerance);
  try {
    await expectLater(png, matchesGoldenFile('$name.png'));
  } finally {
    goldenFileComparator = previous;
  }
}
