// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

void main() {
  const tl = PaperPoint(10, 20), tr = PaperPoint(400, 30);
  const br = PaperPoint(390, 500), bl = PaperPoint(5, 480);
  const sheet = PaperCorners(tl, tr, br, bl);

  group('PaperCorners.ordered', () {
    test(
        'orders any permutation top left, top right, bottom right, bottom left',
        () {
      for (final points in [
        [br, tl, bl, tr],
        [bl, br, tr, tl],
        [tr, bl, tl, br],
      ]) {
        expect(PaperCorners.ordered(points), sheet);
      }
    });

    test('orders a strongly tilted sheet', () {
      const points = [
        PaperPoint(200, 0),
        PaperPoint(400, 200),
        PaperPoint(200, 400),
        PaperPoint(10, 190),
      ];
      final corners = PaperCorners.ordered(points.reversed.toList());
      expect(corners.topLeft, const PaperPoint(10, 190));
      expect(corners.topRight, const PaperPoint(200, 0));
      expect(corners.isConvex, isTrue);
    });

    test('needs four points', () {
      expect(() => PaperCorners.ordered([tl, tr, br]), throwsArgumentError);
    });
  });

  group('convexity', () {
    test('a sheet is convex', () => expect(sheet.isConvex, isTrue));

    test('a corner dragged inside makes it non-convex', () {
      expect(sheet.withCorner(0, const PaperPoint(300, 400)).isConvex, isFalse);
    });

    test('crossed sides are not convex', () {
      expect(const PaperCorners(tl, br, tr, bl).isConvex, isFalse);
    });

    test('three corners on one line are not convex', () {
      expect(
          const PaperCorners(PaperPoint(0, 0), PaperPoint(100, 0),
                  PaperPoint(200, 0), PaperPoint(0, 100))
              .isConvex,
          isFalse);
    });
  });

  test('inset fallback leaves 3 % on every side', () {
    final corners = PaperCorners.inset(1000, 500);
    expect(corners.topLeft, const PaperPoint(30, 15));
    expect(corners.bottomRight, const PaperPoint(970, 485));
    expect(corners.isConvex, isTrue);
    expect(corners.isInside(1000, 500), isTrue);
  });

  test('turning clockwise makes the old bottom left the top left', () {
    final turned = sheet.rotatedClockwise();
    expect(turned.asList, [bl, tl, tr, br]);
    expect(turned.isConvex, isTrue);
    expect(
        turned.rotatedClockwise().rotatedClockwise().rotatedClockwise(), sheet);
  });

  test('turning counter-clockwise makes the old top right the top left', () {
    final turned = sheet.rotatedCounterClockwise();
    expect(turned.asList, [tr, br, bl, tl]);
    expect(turned.rotatedClockwise(), sheet);
  });

  group('straightenedSize', () {
    test('follows the longer opposite sides', () {
      const rect = PaperCorners(PaperPoint(0, 0), PaperPoint(300, 0),
          PaperPoint(300, 200), PaperPoint(0, 200));
      expect(rect.straightenedSize(), (width: 300, height: 200));
      expect(rect.rotatedClockwise().straightenedSize(),
          (width: 200, height: 300));
    });

    test('caps the long side and never scales up', () {
      const big = PaperCorners(PaperPoint(0, 0), PaperPoint(4000, 0),
          PaperPoint(4000, 3000), PaperPoint(0, 3000));
      expect(big.straightenedSize(), (width: 2048, height: 1536));
      expect(
          big.straightenedSize(maxLongSide: 5000), (width: 4000, height: 3000));
    });
  });

  test('area of a rectangle', () {
    expect(
        const PaperCorners(PaperPoint(0, 0), PaperPoint(10, 0),
                PaperPoint(10, 5), PaperPoint(0, 5))
            .area,
        50);
  });
}
