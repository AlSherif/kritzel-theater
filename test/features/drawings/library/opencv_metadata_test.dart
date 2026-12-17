// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_metadata.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

/// A 600 × 400 cream sheet (sRGB 250, 248, 240) with a red disc (radius 80, black outline) at
/// (170, 200) and a blue rectangle at x 380..520, y 120..300, as JPEG.
Uint8List _sheet() {
  final image = cv.Mat.zeros(400, 600, cv.MatType.CV_8UC3);
  try {
    image.setTo(cv.Scalar(240, 248, 250, 0));
    cv.circle(image, cv.Point(170, 200), 80, cv.Scalar(30, 30, 220, 0),
        thickness: -1);
    cv.circle(image, cv.Point(170, 200), 80, cv.Scalar(20, 20, 20, 0),
        thickness: 3);
    cv.rectangle(image, cv.Rect(380, 120, 140, 180), cv.Scalar(200, 80, 30, 0),
        thickness: -1);
    final (ok, jpeg) = cv.imencode('.jpg', image,
        params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, 95]));
    expect(ok, isTrue);
    return Uint8List.fromList(jpeg);
  } finally {
    image.dispose();
  }
}

/// A disc mask of the sheet's size.
Mask _disc(int cx, int cy, int radius) {
  final pixels = Uint8List(600 * 400);
  for (var y = 0; y < 400; y++) {
    for (var x = 0; x < 600; x++) {
      final dx = x - cx, dy = y - cy;
      if (dx * dx + dy * dy <= radius * radius) pixels[y * 600 + x] = 255;
    }
  }
  return Mask(600, 400, pixels);
}

double _share(List<ColourShare> colours, ColourWord word) => colours
    .where((c) => c.word == word)
    .fold<double>(0, (sum, c) => sum + c.share);

void main() {
  late Uint8List jpeg;

  setUpAll(() => jpeg = _sheet());

  test('a red figure on paper is red, its paper margin ignored', () {
    // The mask reaches 20 px beyond the disc: about a third of it is paper.
    final cut = cutOutSync(jpeg, [_disc(170, 200, 100)]).single!;
    final look = cut.look!;
    expect(_share(look.colours, ColourWord.red), greaterThanOrEqualTo(0.8));
    expect(_share(look.colours, ColourWord.white), 0,
        reason: 'near-paper pixels do not count');
    final total = look.colours.fold<double>(0, (sum, c) => sum + c.share);
    expect(total, lessThanOrEqualTo(1));
    expect(look.colours.length, lessThanOrEqualTo(maxMainColours));
    // Red (L* about 50) and cream paper (about 97) together.
    expect(look.brightness, inInclusiveRange(40, 90));
    expect(look.areaShare, closeTo(3.14159 * 100 * 100 / (600 * 400), 0.02));
    expect(look.heightShare, closeTo(cut.box.height / 400, 1e-9));
  });

  test('a blue figure is blue; its sprite measures the same in the background',
      () {
    final pixels = Uint8List(600 * 400);
    for (var y = 110; y < 310; y++) {
      for (var x = 370; x < 530; x++) {
        pixels[y * 600 + x] = 255;
      }
    }
    final cut = cutOutSync(jpeg, [Mask(600, 400, pixels)]).single!;
    expect(cut.look!.colours.first.word, ColourWord.blue);
    expect(cut.look!.colours.first.share, greaterThanOrEqualTo(0.9));

    final stored = measureStoredSync(
        (jpeg: jpeg, drawing: false, sprites: [(cut.box, cut.spritePng)]));
    expect(stored.drawing, isNull);
    final again = stored.figures.single!;
    expect([for (final c in again.colours) c.word],
        [for (final c in cut.look!.colours) c.word]);
    expect(again.colours.first.share,
        closeTo(cut.look!.colours.first.share, 0.01));
    expect(again.brightness, closeTo(cut.look!.brightness, 0.5));
    expect(again.areaShare, closeTo(cut.look!.areaShare, 1e-6));
  });

  test('a drawing: ink colours, paper colour, ink share, brightness', () {
    final measured = measureDrawingSync(jpeg);
    final words = {for (final c in measured.colours) c.word};
    expect(words, containsAll([ColourWord.red, ColourWord.blue]));
    expect(words, isNot(contains(ColourWord.white)));
    final paper = measured.paperArgb;
    expect((paper >> 16) & 0xFF, closeTo(250, 6));
    expect((paper >> 8) & 0xFF, closeTo(248, 6));
    expect(paper & 0xFF, closeTo(240, 6));
    // Disc (≈ 20 100 px) plus rectangle (25 200 px) of 240 000.
    expect(measured.inkShare, inInclusiveRange(0.12, 0.30));
    expect(measured.brightness, inInclusiveRange(70, 95));

    final stored = measureStoredSync((jpeg: jpeg, drawing: true, sprites: []));
    expect(stored.drawing, measured);
  });

  test('a background plate (opaque JPEG) is measured with every pixel', () {
    final stored = measureStoredSync((
      jpeg: jpeg,
      drawing: false,
      sprites: [(PixelBox(x: 0, y: 0, width: 600, height: 400), jpeg)],
    ));
    final look = stored.figures.single!;
    expect(look.areaShare, 1);
    expect(look.heightShare, 1);
    final words = {for (final c in look.colours) c.word};
    expect(words, containsAll([ColourWord.red, ColourWord.blue]));
  });

  test('unreadable input', () {
    expect(() => measureDrawingSync(Uint8List.fromList([1, 2, 3])),
        throwsArgumentError);
    final stored = measureStoredSync((
      jpeg: jpeg,
      drawing: false,
      sprites: [
        (
          cutOutSync(jpeg, [_disc(170, 200, 50)]).single!.box,
          Uint8List.fromList([1, 2, 3])
        ),
      ],
    ));
    expect(stored.figures, [null]);
  });
}
