// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

/// `Mask` and `Candidate` (pure Dart).
void main() {
  Mask mask(int width, int height, List<int> setPixels) {
    final pixels = Uint8List(width * height);
    for (final p in setPixels) {
      pixels[p] = 255;
    }
    return Mask(width, height, pixels);
  }

  group('Mask', () {
    test('refuses wrong sizes and values other than 0 and 255', () {
      expect(() => Mask(0, 2, Uint8List(0)), throwsArgumentError);
      expect(() => Mask.empty(-1, 4), throwsArgumentError);
      expect(() => Mask(2, 2, Uint8List(3)), throwsArgumentError);
      expect(() => Mask(2, 1, Uint8List.fromList([0, 7])), throwsArgumentError);
    });

    test('area, isSet and bounds', () {
      final m = mask(4, 3, [5, 6, 10]); // (1,1), (2,1), (2,2)
      expect(m.area, 3);
      expect(m.isSet(2, 2), isTrue);
      expect(m.isSet(0, 0), isFalse);
      expect(m.isSet(-1, 0), isFalse);
      expect(m.isSet(4, 0), isFalse);
      expect(m.bounds, PixelBox(x: 1, y: 1, width: 2, height: 2));
      expect(Mask.empty(3, 3).bounds, isNull);
      expect(Mask.empty(3, 3).isEmpty, isTrue);
    });

    test('union of two masks of the same size', () {
      final u = mask(3, 1, [0]).union(mask(3, 1, [2]));
      expect(u.pixels, [255, 0, 255]);
      expect(() => mask(3, 1, []).union(mask(1, 3, [])), throwsArgumentError);
    });

    test('cropped to a box', () {
      final c = mask(4, 3, [5, 6, 10])
          .cropped(PixelBox(x: 1, y: 1, width: 2, height: 2));
      expect(c.pixels, [255, 255, 0, 255]);
      expect(
          () =>
              mask(2, 2, []).cropped(PixelBox(x: 1, y: 1, width: 2, height: 2)),
          throwsArgumentError);
    });

    test('scaled up and down with nearest neighbour', () {
      final m = mask(2, 2, [0, 3]); // diagonal
      final up = m.scaled(4, 4);
      expect(up.area, 8);
      expect(up.isSet(0, 0) && up.isSet(1, 1) && up.isSet(3, 3), isTrue);
      expect(up.isSet(3, 0), isFalse);
      expect(up.scaled(2, 2).pixels, m.pixels);
      expect(() => m.scaled(0, 1), throwsArgumentError);
    });
  });

  test('a candidate\'s mask has its box\'s size', () {
    final box = PixelBox(x: 3, y: 4, width: 2, height: 1);
    expect(Candidate(box: box, mask: mask(2, 1, [0])).fromSplit, isFalse);
    expect(
        () => Candidate(box: box, mask: mask(1, 2, [0])), throwsArgumentError);
  });
}
