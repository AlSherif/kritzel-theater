// SPDX-License-Identifier: AGPL-3.0-or-later

// The contact sheet of a stage set's scenes (moved from `stories`, architecture review A4).

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/rendering/data/imaging/opencv_contact_sheet.dart';
import 'package:kritzel_theater/features/drawings/rendering/domain/contact_sheets.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

Uint8List _scene(int blue, {int width = 2048, int height = 1152}) {
  final mat = cv.Mat.fromScalar(
      height, width, cv.MatType.CV_8UC3, cv.Scalar(blue.toDouble(), 120, 60));
  final (ok, jpeg) = cv.imencode('.jpg', mat);
  mat.dispose();
  expect(ok, isTrue);
  return jpeg;
}

(int, int) _size(Uint8List jpeg) {
  final mat = cv.imdecode(jpeg, cv.IMREAD_COLOR);
  final size = (mat.cols, mat.rows);
  mat.dispose();
  return size;
}

void main() {
  group('contact sheet', () {
    test('one, three and six scenes: columns, long side, readable', () {
      expect([1, 2, 3, 4, 5, 6].map(contactSheetColumns), [1, 2, 2, 2, 3, 3]);
      for (final (count, width, rows) in [
        (1, 1536, 1),
        (3, 1536, 2),
        (6, 1536, 2)
      ]) {
        final sheet =
            contactSheetSync([for (var i = 0; i < count; i++) _scene(30 * i)]);
        final (w, h) = _size(sheet);
        expect(w, lessThanOrEqualTo(width), reason: '$count scenes');
        expect(w, greaterThan(width - 10));
        expect(h, lessThan(w));
        final columns = contactSheetColumns(count);
        final cell =
            (ContactSheetLimits.longSide - 8 * (columns - 1)) ~/ columns;
        expect(h, (cell * 9 / 16).round() * rows + 8 * (rows - 1));
      }
    });

    test('an unreadable scene is an error', () {
      expect(
          () => contactSheetSync([
                Uint8List.fromList([1, 2, 3])
              ]),
          throwsA(anything));
      expect(() => contactSheetSync(const []), throwsArgumentError);
    });
  });

  test('compose lays the sheet out off the UI isolate', () async {
    final sheet = await const OpenCvContactSheets()
        .compose([_scene(0, width: 320, height: 180)]);
    expect(_size(sheet), (1536, 864));
  });
}
