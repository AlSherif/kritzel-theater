// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/features/drawings/scanning/data/imaging/opencv_paper.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../test/fixtures/drawings/synthetic.dart';
import '../test/support/candidate_outlines.dart';
import '../test/support/test_photos.dart';
import 'fixtures/test_photos.dart';
import 'fixtures/photo_truth.dart';

/// Segmentation on the device with the real OpenCV: two synthetic 2048 px sheets (counts and the
/// time bound: under 3 s expected, above 10 s fails) and six made-up test photos (turned
/// upright and cropped like in the scan flow; README's automatic part). Count and time per
/// drawing go into the job summary; screenshots `segmentation-<name>` show the candidate outlines.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  /// Segments [drawing] with the app's segmenter, checks the time bound, reports and shows the
  /// outlines for a screenshot.
  Future<List<Candidate>> segmentAndShow(
      WidgetTester tester, String name, Uint8List drawing) async {
    final (candidates, elapsed) = (await tester.runAsync(() async {
      final watch = Stopwatch()..start();
      final candidates = await const OpenCvSegmenter().segment(drawing);
      return (candidates, watch.elapsed);
    }))!;
    report('segmentation $name: ${candidates.length} candidates '
        '(${candidates.where((c) => c.fromSplit).length} from splits) in '
        '${elapsed.inMilliseconds} ms');
    expect(elapsed, lessThan(const Duration(seconds: 10)), reason: name);

    // Decoded up front and shown with RawImage, so the frame never waits on the image cache.
    final image = (await tester.runAsync(() async {
      final codec = await ui
          .instantiateImageCodec(candidateOutlines(drawing, candidates));
      return (await codec.getNextFrame()).image;
    }))!;
    addTearDown(image.dispose);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.white,
        body:
            SizedBox.expand(child: RawImage(image: image, fit: BoxFit.contain)),
      ),
    ));
    await tester.pumpAndSettle();
    await binding.takeScreenshot('segmentation-$name');
    return candidates;
  }

  testWidgets('synthetic sheets at 2048 px: all figures, touching pair split',
      (tester) async {
    // Android can only capture the Flutter surface after converting it to an image; once per
    // test (a no-op on iOS).
    await binding.convertFlutterSurfaceToImage();
    final sheets = (await tester.runAsync(() async => [
          (await separateSheets(width: 2048, height: 1463)).first,
          (await touchingSheets(count: 1, width: 2048, height: 1463)).first,
        ]))!;
    for (final sheet in sheets) {
      final candidates = await segmentAndShow(tester, sheet.name, sheet.jpeg);
      expect(candidates, hasLength(sheet.figures.length), reason: sheet.name);
    }
  });

  // Actors per photo and their ground truth (test/fixtures/drawings/photos/README.md and
  // expected.json); the "ideal" count is measured and reported, not asserted.
  for (final truth in photoTruth) {
    final name = truth.name, actorCount = truth.actors.length;
    testWidgets('$name: at least $actorCount candidates, at most 24',
        (tester) async {
      await binding.convertFlutterSurfaceToImage();
      const scanner = OpenCvPaper();
      final drawing = (await tester.runAsync(() async {
        final photo = testPhotos[name]!;
        final detection = await scanner.findPaper(photo);
        // Sideways photos: "up" is the photo's right side (one tap on "Turn") or its left
        // side (three taps).
        var corners = detection.corners;
        for (var i = 0; i < truth.quarterTurns; i++) {
          corners = corners.rotatedCounterClockwise();
        }
        return scanner.straighten(photo, corners);
      }))!;
      final candidates = await segmentAndShow(tester, name, drawing);
      expect(candidates.length, inInclusiveRange(actorCount, maxCandidates));
      final size = (await tester.runAsync(() async {
        final image = await decodeImageFromList(drawing);
        return (image.width, image.height);
      }))!;
      final scores = idealScores(truth, candidates, size.$1, size.$2);
      report('ideal $name: '
          '${scores.values.where((s) => s >= idealIou).length}/$actorCount');
    });
  }
}
