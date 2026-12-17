// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

Figure fig(String id,
        {int x = 0,
        int y = 0,
        int w = 50,
        required int h,
        DefaultRole defaultRole = DefaultRole.fixed,
        FigureOrientation orientation = FigureOrientation.sideRight}) =>
    Figure(
      id: FigureId(id),
      drawing: const DrawingId('d'),
      defaultRole: defaultRole,
      orientation: orientation,
      box: PixelBox(x: x, y: y, width: w, height: h),
      createdAt: DateTime.utc(2026),
    );

Drawing drawing(int w, int h) => Drawing(
    id: const DrawingId('d'),
    createdAt: DateTime.utc(2026),
    widthPx: w,
    heightPx: h);

void main() {
  group('originalPlaces', () {
    test('a wide drawing (letterboxed) maps boxes to the stage', () {
      // 3200 × 1200 on a 16:9 stage: fit = 1 / 1800 of the stage height per px... width
      // decides: the drawing is 16/9 wide → fit = (16/9) / 3200.
      final setup = originalPlaces(drawing(3200, 1200), [
        fig('fox',
            x: 1500, y: 500, w: 200, h: 600, defaultRole: DefaultRole.actor),
      ]);
      final fit = (16 / 9) / 3200;
      final top = (1 - 1200 * fit) / 2;
      expect(setup.single.x, closeTo(1600 / 3200, 1e-9));
      expect(setup.single.y, closeTo(top + 1100 * fit, 1e-9));
      expect(setup.single.scale, closeTo(600 * fit / 0.35, 1e-9));
    });

    test('a tall drawing (pillarboxed) maps boxes to the stage', () {
      final setup = originalPlaces(drawing(1000, 2000), [
        fig('owl',
            x: 0, y: 1000, w: 100, h: 1000, defaultRole: DefaultRole.movable),
      ]);
      const fit = 1 / 2000;
      const left = (16 / 9 - 1000 * fit) / 2;
      expect(setup.single.x, closeTo((left + 50 * fit) / (16 / 9), 1e-9));
      expect(setup.single.y, closeTo(1.0, 1e-9));
      expect(setup.single.scale, closeTo(0.5 / 0.35, 1e-9));
    });

    test(
        'scales are clamped; every role is placed, unavailable figures are left out',
        () {
      final setup = originalPlaces(
        drawing(1600, 900),
        [
          fig('tiny', h: 2, defaultRole: DefaultRole.actor),
          fig('tree', h: 400),
          fig('gone', h: 400, defaultRole: DefaultRole.actor),
          fig('huge',
              h: 900,
              defaultRole: DefaultRole.actor,
              orientation: FigureOrientation.sideLeft),
        ],
        available: (f) => f.id.value != 'gone',
      );
      expect([for (final s in setup) s.figure.value], ['tiny', 'tree', 'huge']);
      expect(setup[0].scale, LayoutLimits.minScale);
      expect(setup[2].scale, closeTo(1 / 0.35, 1e-9));
      expect(setup[2].facing, StageFacing.left);
      final big = originalPlaces(drawing(100, 100), [
        fig('max', h: 100, w: 10, defaultRole: DefaultRole.actor),
      ]);
      expect(big.single.scale, closeTo(1 / 0.35, 1e-9));
    });
  });
}
