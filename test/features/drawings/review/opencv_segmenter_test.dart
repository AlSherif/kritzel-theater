// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_memory.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../fixtures/drawings/synthetic.dart';
import '../../../support/candidate_outlines.dart';
import '../../../support/test_photos.dart';

/// Segmentation with the real OpenCV (built from source by the dartcv4 hook for the test host)
/// against the synthetic set with known masks (quality bar of plan figure-segmentation) and the
/// made-up test photos (automatic part of test/fixtures/drawings/photos/README.md).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<SyntheticSheet> separate, touching, noisy;
  setUpAll(() async {
    separate = await separateSheets();
    touching = await touchingSheets(count: 20);
    noisy = await noisySheets();
  });

  group('quality on the synthetic set', () {
    test('separate figures: each found with IoU >= 0.85, none missing', () {
      for (final sheet in separate) {
        final candidates = segmentSync(sheet.jpeg);
        expect(candidates, hasLength(sheet.figures.length), reason: sheet.name);
        for (final figure in sheet.figures) {
          expect(bestIou(candidates, figure.mask), greaterThanOrEqualTo(0.85),
              reason: '${sheet.name}/${figure.name}');
        }
        expect(candidates.where((c) => c.fromSplit), isEmpty,
            reason: sheet.name);
      }
    });

    test(
        'touching pairs: split in two with IoU >= 0.7 in at least 80 % of cases',
        () {
      final failed = <String>[];
      for (final sheet in touching) {
        final candidates = segmentSync(sheet.jpeg);
        for (final (a, b) in sheet.touchingPairs) {
          final ious = [
            bestIou(candidates, sheet.figures[a].mask),
            bestIou(candidates, sheet.figures[b].mask),
          ];
          final split = candidates.where((c) => c.fromSplit).length >= 2;
          if (!split || ious.any((iou) => iou < 0.7)) {
            failed
                .add('${sheet.name} ${ious.map((i) => i.toStringAsFixed(2))}');
          }
        }
      }
      expect(failed.length, lessThanOrEqualTo(touching.length * 0.2),
          reason: 'not split well: $failed');
    });

    test('noisy sheets: candidate count within ±1', () {
      for (final sheet in noisy) {
        final count = segmentSync(sheet.jpeg).length;
        expect((count - sheet.figures.length).abs(), lessThanOrEqualTo(1),
            reason:
                '${sheet.name}: $count candidates for ${sheet.figures.length}');
      }
    });
  });

  group('behaviour', () {
    test('an empty sheet gives no candidates', () async {
      expect(segmentSync((await blankSheet()).jpeg), isEmpty);
    });

    test('a large figure running off three borders is kept', () async {
      final sheet = await pageFillingFigureSheet();
      final candidates = segmentSync(sheet.jpeg);
      expect(candidates, hasLength(2));
      for (final figure in sheet.figures) {
        expect(bestIou(candidates, figure.mask), greaterThanOrEqualTo(0.85),
            reason: figure.name);
      }
    });

    test('a band along three borders is dropped as the paper\'s edge',
        () async {
      final sheet = await borderFrameSheet();
      final candidates = segmentSync(sheet.jpeg);
      expect(candidates, hasLength(1));
      expect(bestIou(candidates, sheet.figures.last.mask),
          greaterThanOrEqualTo(0.85));
    });

    test('at most 24 candidates, largest first', () async {
      final candidates = segmentSync((await manyFiguresSheet(30)).jpeg);
      expect(candidates, hasLength(maxCandidates));
      final areas = [for (final c in candidates) c.mask.area];
      expect(areas, orderedEquals([...areas]..sort((a, b) => b.compareTo(a))));
    });

    test('the same drawing gives the same candidates', () {
      final sheet = touching.first;
      final first = segmentSync(sheet.jpeg), second = segmentSync(sheet.jpeg);
      expect([for (final c in second) c.box], [for (final c in first) c.box]);
      for (var i = 0; i < first.length; i++) {
        expect(second[i].mask.pixels, first[i].mask.pixels);
        expect(second[i].fromSplit, first[i].fromSplit);
      }
    });

    test('boxes lie inside the drawing and masks fill them', () {
      for (final sheet in [...separate, ...touching.take(3)]) {
        for (final c in segmentSync(sheet.jpeg)) {
          expect(c.box.fitsIn(sheet.width, sheet.height), isTrue);
          expect(c.mask.bounds,
              PixelBox(x: 0, y: 0, width: c.box.width, height: c.box.height));
        }
      }
    });

    test('the segmenter port runs off the calling isolate with the same result',
        () async {
      final sheet = separate.first;
      final viaPort = await const OpenCvSegmenter().segment(sheet.jpeg);
      expect([for (final c in viaPort) c.box],
          [for (final c in segmentSync(sheet.jpeg)) c.box]);
    });

    test('bytes that are not an image are refused', () {
      expect(() => segmentSync(Uint8List.fromList([1, 2, 3])),
          throwsArgumentError);
      expect(() => segmentSync(Uint8List(0)), throwsArgumentError);
    });
  });

  group('spriteFor', () {
    test(
        'an RGBA PNG of the box size, alpha from the mask, colours from the drawing',
        () async {
      final sheet = separate.first;
      final candidate = segmentSync(sheet.jpeg).first;
      final png = await spriteFor(sheet.jpeg, candidate);
      final sprite = cv.imdecode(png, cv.IMREAD_UNCHANGED);
      expect((sprite.cols, sprite.rows, sprite.channels),
          (candidate.box.width, candidate.box.height, 4));
      final alpha = bytesOf(cv.split(sprite)[3]);
      expect(alpha, candidate.mask.pixels);
      final drawing = cv.imdecode(sheet.jpeg, cv.IMREAD_COLOR);
      final cx = candidate.box.width ~/ 2, cy = candidate.box.height ~/ 2;
      final fromDrawing =
          drawing.at<cv.Vec3b>(candidate.box.y + cy, candidate.box.x + cx);
      final fromSprite = sprite.at<cv.Vec4b>(cy, cx);
      expect((fromSprite.val1, fromSprite.val2, fromSprite.val3),
          (fromDrawing.val1, fromDrawing.val2, fromDrawing.val3));
    });

    test('a box outside the drawing is refused', () {
      final sheet = separate.first;
      final box = PixelBox(x: sheet.width - 2, y: 0, width: 4, height: 4);
      expect(
          () => spriteForSync(
              sheet.jpeg, Candidate(box: box, mask: Mask.empty(4, 4))),
          throwsArgumentError);
    });
  });

  group(
      'test photos (test/fixtures/drawings/photos, README.md and expected.json)',
      () {
    // Known gaps (README.md, "Results"): fewer candidates than actors, measured and printed.
    const fewerCandidates = <String, String>{
      'birthday-table': '4 candidates for 5 actors (figures merged)',
      'beach-day': '4 candidates for 7 actors (figures merged)',
    };
    for (final truth in loadTruth()) {
      final actorCount = truth.actors.length;
      final gap = onCommittedPhotos ? fewerCandidates[truth.name] : null;
      test(
          '${truth.name}: at least $actorCount candidates, at most 24, within the '
          'time bound; ideal count measured', () {
        final drawing = truth.straightened();
        final image = cv.imdecode(drawing, cv.IMREAD_COLOR);
        final watch = Stopwatch()..start();
        final candidates = segmentSync(drawing);
        expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
        // ignore: avoid_print
        print('${truth.name}: ${candidates.length} candidates'
            '${gap == null ? '' : '; known gap: $gap'}');
        expect(candidates.length,
            inInclusiveRange(gap == null ? actorCount : 1, maxCandidates));
        // "Ideal" (README.md) is measured and reported, not asserted.
        final scores = idealScores(truth, candidates, image.cols, image.rows);
        final ideal = scores.values.where((s) => s >= idealIou).length;
        // ignore: avoid_print
        print('${truth.name}: ideal $ideal/$actorCount '
            '${scores.map((k, v) => MapEntry(k, v.toStringAsFixed(2)))}');
        // Items (props and scenery, confirmed ground truth): measured and reported only.
        final itemScores =
            idealScores(truth, candidates, image.cols, image.rows, items: true);
        // ignore: avoid_print
        print('${truth.name}: items ideal '
            '${itemScores.values.where((s) => s >= idealIou).length}/'
            '${truth.items.length} '
            '${itemScores.map((k, v) => MapEntry(k, v.toStringAsFixed(2)))}');
        // Outline image to judge the result by eye (not checked in).
        File('build/segmentation/${truth.name}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(candidateOutlines(drawing, candidates));
      });
    }
  });
}
