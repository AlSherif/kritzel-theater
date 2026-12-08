// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../fixtures/drawings/synthetic.dart';

/// The synthetic drawing set (test/fixtures/drawings/synthetic.dart): its masks match what is
/// painted, and it is stable.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<SyntheticSheet> sheets;
  setUpAll(() async {
    sheets = [
      ...await separateSheets(),
      ...await touchingSheets(count: 3),
      ...await noisySheets(),
    ];
  });

  test('every strongly painted pixel lies inside a figure mask', () {
    for (final sheet in sheets.where((s) => !s.name.startsWith('noisy'))) {
      final image = cv.imdecode(sheet.png, cv.IMREAD_COLOR);
      final bgr = image.data;
      var outside = 0;
      for (var y = 0; y < sheet.height; y++) {
        for (var x = 0; x < sheet.width; x++) {
          final p = (y * sheet.width + x) * 3;
          // Paper is 0xFBF6EA (BGR EA F6 FB); its grain changes it by less than 40 levels.
          final diff = (bgr[p] - 0xEA).abs() +
              (bgr[p + 1] - 0xF6).abs() +
              (bgr[p + 2] - 0xFB).abs();
          if (diff <= 120) continue;
          final covered = sheet.figures.any((f) {
            for (var dy = -1; dy <= 1; dy++) {
              for (var dx = -1; dx <= 1; dx++) {
                if (f.mask.isSet(x + dx, y + dy)) return true;
              }
            }
            return false;
          });
          if (!covered) outside++;
        }
      }
      expect(outside, 0, reason: '${sheet.name}: painted pixels outside masks');
    }
  });

  test('each figure has a sizeable mask; masks of a sheet are disjoint', () {
    for (final sheet in sheets) {
      for (final figure in sheet.figures) {
        expect(figure.mask.area, greaterThan(5000),
            reason: '${sheet.name}/${figure.name}');
      }
      for (var i = 0; i < sheet.figures.length; i++) {
        for (var j = i + 1; j < sheet.figures.length; j++) {
          final a = sheet.figures[i].mask, b = sheet.figures[j].mask;
          expect(a.union(b).area, a.area + b.area,
              reason: '${sheet.name}: ${i}and $j overlap');
        }
      }
    }
  });

  test('touching pairs touch', () {
    for (final sheet in sheets.where((s) => s.touchingPairs.isNotEmpty)) {
      for (final (i, j) in sheet.touchingPairs) {
        final a = sheet.figures[i].mask, b = sheet.figures[j].mask;
        var touching = false;
        for (var y = 1; y < sheet.height - 1 && !touching; y++) {
          for (var x = 1; x < sheet.width - 1 && !touching; x++) {
            touching = a.isSet(x, y) &&
                (b.isSet(x + 1, y) ||
                    b.isSet(x - 1, y) ||
                    b.isSet(x, y + 1) ||
                    b.isSet(x, y - 1));
          }
        }
        expect(touching, isTrue, reason: sheet.name);
      }
    }
  });

  test('the same case renders the same sheet', () async {
    final again = await separateSheets();
    expect(again.first.png, sheets.first.png);
    expect(again.first.figures.first.mask.pixels,
        sheets.first.figures.first.mask.pixels);
  });
}
