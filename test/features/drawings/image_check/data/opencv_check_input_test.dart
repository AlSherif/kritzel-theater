// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/image_check/data/imaging/opencv_check_input.dart';
import 'package:kritzel_theater/features/drawings/image_check/data/onnx_picture_scorer.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../../eval/image_check/image_check_eval.dart' show modelInput;
import '../../../../support/test_photos.dart';

// The image check model's input (plan image-check, T3) equals the spike's `modelInput`, so the
// spike's measured scores hold for the app.

/// A [width] × [height] PNG of one [type] filled with [pixel].
Uint8List _png(int width, int height, cv.MatType type, List<int> pixel) {
  final channels = pixel.length;
  final bytes = Uint8List(width * height * channels);
  for (var i = 0; i < bytes.length; i += channels) {
    bytes.setRange(i, i + channels, pixel);
  }
  final mat = cv.Mat.fromList(height, width, type, bytes);
  try {
    return cv.imencode('.png', mat).$2;
  } finally {
    mat.dispose();
  }
}

void main() {
  test('the made-up photos give the spike\'s input bytes', () {
    final photos = loadTruth();
    expect(photos, hasLength(17));
    for (final photo in photos) {
      final bytes =
          File('$committedPhotosDir/${photo.name}.jpg').readAsBytesSync();
      expect(checkRgbSync(bytes), modelInput(bytes, 384), reason: photo.name);
    }
  });

  test('a cut-out with alpha goes on white, as in the spike', () {
    final cutOut = Directory('assets/samples/drawings')
        .listSync()
        .whereType<File>()
        .firstWhere((f) => RegExp(r'-\d+\.png$').hasMatch(f.path))
        .readAsBytesSync();
    final decoded = cv.imdecode(cutOut, cv.IMREAD_UNCHANGED);
    expect(decoded.channels, 4);
    decoded.dispose();
    expect(checkRgbSync(cutOut), modelInput(cutOut, 384));

    final transparent = _png(40, 30, cv.MatType.CV_8UC4, [10, 20, 30, 0]);
    expect(checkRgbSync(transparent)!.every((b) => b == 255), isTrue);
    expect(checkRgbSync(transparent), modelInput(transparent, 384));
  });

  test('a grey picture is made colour, as in the spike', () {
    final grey = _png(50, 70, cv.MatType.CV_8UC1, [100]);
    expect(checkRgbSync(grey), modelInput(grey, 384));
    expect(checkRgbSync(grey)!.every((b) => b == 100), isTrue);
  });

  test('a 16-bit picture is read as its 8-bit self, not byte by byte', () {
    // BGR (200, 100, 0) in 16 bits: each value × 257.
    final wide = Uint16List(8 * 8 * 3);
    for (var i = 0; i < wide.length; i += 3) {
      wide.setAll(i, [200 * 257, 100 * 257, 0]);
    }
    final mat = cv.Mat.fromList(8, 8, cv.MatType.CV_16UC3, wide);
    final png = cv.imencode('.png', mat).$2;
    mat.dispose();
    expect(checkRgbSync(png),
        checkRgbSync(_png(8, 8, cv.MatType.CV_8UC3, [200, 100, 0])));
  });

  test('the tensor is NCHW floats, (x / 255 − 0.5) / 0.5', () {
    // One blue-green pixel: BGR (200, 100, 0) → RGB (0, 100, 200).
    final input =
        checkInputSync(_png(8, 8, cv.MatType.CV_8UC3, [200, 100, 0]))!;
    const plane = 384 * 384;
    expect(input, hasLength(3 * plane));
    expect(input[0], closeTo(-1.0, 1e-6));
    expect(input[plane], closeTo((100 / 255 - 0.5) / 0.5, 1e-6));
    expect(
        input[2 * plane + plane - 1], closeTo((200 / 255 - 0.5) / 0.5, 1e-6));
  });

  test('an unreadable file gives null', () {
    expect(checkRgbSync(Uint8List.fromList([1, 2, 3, 4])), isNull);
    expect(checkInputSync(Uint8List(0)), isNull);
  });

  test('the score is the softmax of the first logit', () {
    expect(nsfwScore([0.0, 0.0]), closeTo(0.5, 1e-9));
    expect(nsfwScore([2.0, -1.0]), closeTo(1 / (1 + 0.049787068), 1e-6));
    expect(nsfwScore([-3.0, 3.0])!, lessThan(0.01));
    expect(nsfwScore([1.0]), isNull);
    expect(nsfwScore([double.nan, 0.0]), isNull);
    expect(nsfwScore([null, 0.0]), isNull);
  });
}
