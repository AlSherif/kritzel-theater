// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';

import '../../../support/masks.dart';

void main() {
  group('subtract, overlap, samePixels', () {
    final a = grid(['##..', '##..']);
    final b = grid(['.##.', '.##.']);

    test('subtract keeps the pixels only in the first mask', () {
      expect(rowsOf(a.subtract(b)), ['#...', '#...']);
      expect(rowsOf(b.subtract(a)), ['..#.', '..#.']);
    });

    test('overlap counts shared pixels', () {
      expect(a.overlap(b), 2);
      expect(a.overlap(Mask.empty(4, 2)), 0);
    });

    test('samePixels compares pixel by pixel', () {
      expect(a.samePixels(grid(['##..', '##..'])), isTrue);
      expect(a.samePixels(b), isFalse);
    });

    test('masks of different sizes are rejected', () {
      expect(() => a.subtract(Mask.empty(3, 2)), throwsArgumentError);
      expect(() => a.overlap(Mask.empty(4, 3)), throwsArgumentError);
      expect(() => a.samePixels(Mask.empty(4, 3)), throwsArgumentError);
    });
  });

  group('components', () {
    test('8-connected, largest first', () {
      final mask = grid([
        '#...##',
        '.#..##',
        '......',
        '###...',
      ]);
      final parts = mask.components();
      expect(parts.map((m) => m.area), [4, 3, 2]);
      expect(rowsOf(parts[2]), ['#.....', '.#....', '......', '......']);
    });

    test('an empty mask has none', () {
      expect(Mask.empty(3, 3).components(), isEmpty);
    });

    test('minArea leaves out smaller components', () {
      final mask = grid([
        '#...##',
        '.#..##',
        '......',
        '###...',
      ]);
      expect(mask.components(minArea: 3).map((m) => m.area), [4, 3]);
      expect(mask.components(minArea: 5), isEmpty);
    });
  });

  group('polygonMask', () {
    test('fills the pixels whose centre is inside', () {
      final mask = polygonMask(6, 4, [p(1, 1), p(5, 1), p(5, 3), p(1, 3)]);
      expect(rowsOf(mask), ['......', '.####.', '.####.', '......']);
    });

    test('a triangle', () {
      final mask = polygonMask(5, 5, [p(0, 0), p(5, 0), p(0, 5)]);
      expect(rowsOf(mask), ['####.', '###..', '##...', '#....', '.....']);
    });

    test('clipped to the mask and empty for fewer than three points', () {
      expect(
          polygonMask(4, 4, [p(-5, -5), p(10, -5), p(10, 10), p(-5, 10)]).area,
          16);
      expect(polygonMask(4, 4, [p(0, 0), p(4, 4)]).isEmpty, isTrue);
    });

    test('self-crossing polygons use the even-odd rule', () {
      // A bow tie: a left and a right triangle meeting in the middle.
      final mask =
          polygonMask(10, 10, [p(0, 0), p(10, 10), p(10, 0), p(0, 10)]);
      expect(mask.isSet(1, 5), isTrue);
      expect(mask.isSet(8, 5), isTrue);
      expect(mask.isSet(5, 1), isFalse);
      expect(mask.isSet(5, 8), isFalse);
    });
  });

  group('strokeMask', () {
    test('a single point stamps a disc', () {
      final mask = strokeMask(7, 7, [p(3.5, 3.5)], 1.5);
      expect(rowsOf(mask), [
        '.......',
        '.......',
        '..###..',
        '..###..',
        '..###..',
        '.......',
        '.......',
      ]);
    });

    test('a polyline covers every pixel within the radius', () {
      final mask = strokeMask(10, 5, [p(0, 2.5), p(10, 2.5)], 1);
      expect(rowsOf(mask), [
        '..........',
        '##########',
        '##########',
        '##########',
        '..........',
      ]);
    });

    test('bends and clipping', () {
      final mask = strokeMask(6, 6, [p(-2, 0.5), p(5.5, 0.5), p(5.5, 9)], 0.5);
      expect(rowsOf(mask), [
        '######',
        '.....#',
        '.....#',
        '.....#',
        '.....#',
        '.....#',
      ]);
      expect(strokeMask(4, 4, const [], 3).isEmpty, isTrue);
      expect(strokeMask(4, 4, [p(1, 1)], 0).isEmpty, isTrue);
    });
  });

  group('cutAlong', () {
    // Two 20 × 20 squares joined by a 4 px bridge, in a 60 × 30 mask.
    final dumbbell = rect(60, 30, 5, 5, 25, 25)
        .union(rect(60, 30, 25, 13, 35, 17))
        .union(rect(60, 30, 35, 5, 55, 25));

    test('a line across the bridge splits it into two parts', () {
      final parts = dumbbell.cutAlong([p(30, 0), p(30, 30)])!;
      expect(parts, hasLength(2));
      // The removed line goes back to the parts: nothing is lost.
      expect(parts[0].area + parts[1].area, dumbbell.area);
      expect(parts[0].overlap(parts[1]), 0);
      expect(parts[0].isSet(10, 10) != parts[1].isSet(10, 10), isTrue);
      expect(parts.any((m) => m.isSet(10, 10) && m.isSet(50, 10)), isFalse);
    });

    test('a line that doesn\'t divide gives null', () {
      // Only into the square, not across.
      expect(dumbbell.cutAlong([p(10, 0), p(10, 12)]), isNull);
      // Outside the figure.
      expect(dumbbell.cutAlong([p(0, 0), p(0, 30)]), isNull);
      expect(dumbbell.cutAlong(const []), isNull);
      expect(Mask.empty(10, 10).cutAlong([p(0, 5), p(10, 5)]), isNull);
    });

    test('parts below 1 % merge back', () {
      // Cutting a corner of 2 × 2 px off a 40 × 40 square: under 1 %.
      final square = rect(50, 50, 5, 5, 45, 45);
      expect(square.cutAlong([p(5, 9.5), p(9.5, 5)]), isNull);
    });

    test('a straight cut through a square gives two halves', () {
      final square = rect(40, 40, 0, 0, 40, 40);
      final parts = square.cutAlong([p(20, -1), p(20, 41)])!;
      expect(parts, hasLength(2));
      expect(parts[0].area, inInclusiveRange(780, 820));
      expect(parts[0].area + parts[1].area, 1600);
    });

    test('pieces the line misses join the nearest part', () {
      // The dumbbell plus a speck near the right square.
      final withSpeck = dumbbell.union(rect(60, 30, 57, 1, 59, 3));
      final parts = withSpeck.cutAlong([p(30, 0), p(30, 30)])!;
      expect(parts, hasLength(2));
      final right = parts.firstWhere((m) => m.isSet(50, 10));
      expect(right.isSet(57, 1), isTrue);
      expect(parts[0].area + parts[1].area, withSpeck.area);
    });

    test('a figure of two separate pieces is not cut by a line between them',
        () {
      final pair =
          rect(60, 30, 5, 5, 25, 25).union(rect(60, 30, 35, 5, 55, 25));
      expect(pair.cutAlong([p(30, 0), p(30, 30)]), isNull);
      // Crossing one piece without dividing it is no cut either.
      expect(pair.cutAlong([p(0, 15), p(15, 15)]), isNull);
    });
  });

  group('trimmed, placeBoxMask, maskToDrawing', () {
    test('trimmed crops to the bounds', () {
      final t = grid(['....', '.##.', '.#..', '....']).trimmed()!;
      expect(t.box, PixelBox(x: 1, y: 1, width: 2, height: 2));
      expect(rowsOf(t.mask), ['##', '#.']);
      expect(Mask.empty(2, 2).trimmed(), isNull);
    });

    test('placeBoxMask scales a box mask into a smaller image', () {
      // A 4 × 4 box at (4, 4) of a 16 × 16 image, placed at 8 × 8.
      final placed = placeBoxMask(
          PixelBox(x: 4, y: 4, width: 4, height: 4), rect(4, 4, 0, 0, 4, 4),
          sourceWidth: 16, sourceHeight: 16, width: 8, height: 8);
      expect(placed.bounds, PixelBox(x: 2, y: 2, width: 2, height: 2));
      expect(placed.area, 4);
      expect(
          () => placeBoxMask(
              PixelBox(x: 0, y: 0, width: 2, height: 2), Mask.empty(3, 3),
              sourceWidth: 4, sourceHeight: 4, width: 4, height: 4),
          throwsArgumentError);
    });

    test('placeBoxMask at the same scale copies', () {
      final box = PixelBox(x: 1, y: 2, width: 3, height: 2);
      final boxMask = grid(['#.#', '###']);
      final placed = placeBoxMask(box, boxMask,
          sourceWidth: 5, sourceHeight: 5, width: 5, height: 5);
      expect(rowsOf(placed), ['.....', '.....', '.#.#.', '.###.', '.....']);
    });

    test('maskToDrawing scales up and trims', () {
      final work = grid(['....', '.##.', '.#..', '....']);
      final cut = maskToDrawing(work, 8, 8)!;
      expect(cut.box, PixelBox(x: 2, y: 2, width: 4, height: 4));
      expect(rowsOf(cut.mask), ['####', '####', '##..', '##..']);
      expect(maskToDrawing(Mask.empty(4, 4), 8, 8), isNull);
    });

    test('maskToDrawing and placeBoxMask round-trip at uneven scales', () {
      final work = rect(100, 70, 13, 7, 61, 52);
      final cut = maskToDrawing(work, 333, 233)!;
      final back = placeBoxMask(cut.box, cut.mask,
          sourceWidth: 333, sourceHeight: 233, width: 100, height: 70);
      expect(back.samePixels(work), isTrue);
    });
  });
}
