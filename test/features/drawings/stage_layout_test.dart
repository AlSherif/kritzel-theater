// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

Figure fig(String id,
        {int x = 0,
        int y = 0,
        int w = 50,
        required int h,
        SuggestedRole role = SuggestedRole.scenery,
        FigureOrientation orientation = FigureOrientation.sideRight}) =>
    Figure(
      id: FigureId(id),
      drawing: const DrawingId('d'),
      role: role,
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
  group('autoArrange', () {
    test('puts the tallest at the back, spread along the ground line', () {
      final items = autoArrange([
        (figure: fig('bush', h: 100), drawingHeightPx: 1000),
        (figure: fig('tree', h: 400), drawingHeightPx: 1000),
        (
          figure: fig('house', h: 300, orientation: FigureOrientation.sideLeft),
          drawingHeightPx: 1000
        ),
      ]);
      expect(
          [for (final i in items) i.figure.value], ['tree', 'house', 'bush']);
      expect(items.every((i) => i.y == 0.8), isTrue);
      final xs = [for (final i in items) i.x];
      expect(xs, orderedEquals([...xs]..sort()));
      expect(xs.first, greaterThanOrEqualTo(0.1));
      expect(xs.last, lessThanOrEqualTo(0.9));
      // As tall on the stage as on the sheet: 40 % of the stage = 0.4 / 0.35.
      expect(items.first.scale, closeTo(0.4 / 0.35, 1e-9));
      expect(items[1].facing, StageFacing.left);
    });

    test('each item keeps its drawn look: side from the heading, others right',
        () {
      final items = autoArrange([
        (
          figure: fig('boat', h: 400, orientation: FigureOrientation.top(180)),
          drawingHeightPx: 1000
        ),
        (
          figure: fig('sun', h: 300, orientation: FigureOrientation.front),
          drawingHeightPx: 1000
        ),
        (
          figure: fig('dog', h: 200, orientation: FigureOrientation.sideLeft),
          drawingHeightPx: 1000
        ),
      ]);
      expect([for (final i in items) i.facing],
          [StageFacing.right, StageFacing.right, StageFacing.left]);
    });

    test('sizes compare across drawings by their share of the sheet', () {
      final items = autoArrange([
        (figure: fig('small-sheet', h: 100), drawingHeightPx: 200),
        (figure: fig('big-sheet', h: 300), drawingHeightPx: 3000),
      ]);
      expect(items.first.figure.value, 'small-sheet');
    });

    test('caps the tallest at 80 % of the stage, keeping proportions', () {
      final items = autoArrange([
        (figure: fig('giant', h: 950), drawingHeightPx: 1000),
        (figure: fig('half', h: 475), drawingHeightPx: 1000),
      ]);
      expect(items[0].scale * StageFrame.figureHeightShare, closeTo(0.8, 1e-9));
      expect(items[1].scale, closeTo(items[0].scale / 2, 1e-9));
    });

    test('clamps tiny scales and places at most the layout limit', () {
      final items = autoArrange([
        for (var i = 0; i < 30; i++)
          (figure: fig('f$i', h: 1 + i), drawingHeightPx: 4000),
      ]);
      expect(items, hasLength(LayoutLimits.maxItems));
      expect(items.first.figure.value, 'f29');
      expect(items.every((i) => i.scale >= LayoutLimits.minScale), isTrue);
      expect(autoArrange(const []), isEmpty);
    });
  });

  group('originalSetup', () {
    test('a wide drawing (letterboxed) maps boxes to the stage', () {
      // 3200 × 1200 on a 16:9 stage: fit = 1 / 1800 of the stage height per px... width
      // decides: the drawing is 16/9 wide → fit = (16/9) / 3200.
      final setup = originalSetup(drawing(3200, 1200), [
        fig('fox', x: 1500, y: 500, w: 200, h: 600, role: SuggestedRole.actor),
      ]);
      final fit = (16 / 9) / 3200;
      final top = (1 - 1200 * fit) / 2;
      expect(setup.single.x, closeTo(1600 / 3200, 1e-9));
      expect(setup.single.y, closeTo(top + 1100 * fit, 1e-9));
      expect(setup.single.scale, closeTo(600 * fit / 0.35, 1e-9));
    });

    test('a tall drawing (pillarboxed) maps boxes to the stage', () {
      final setup = originalSetup(drawing(1000, 2000), [
        fig('owl', x: 0, y: 1000, w: 100, h: 1000, role: SuggestedRole.prop),
      ]);
      const fit = 1 / 2000;
      const left = (16 / 9 - 1000 * fit) / 2;
      expect(setup.single.x, closeTo((left + 50 * fit) / (16 / 9), 1e-9));
      expect(setup.single.y, closeTo(1.0, 1e-9));
      expect(setup.single.scale, closeTo(0.5 / 0.35, 1e-9));
      expect(setup.single.role, SuggestedRole.prop);
    });

    test('scales are clamped; scenery and unavailable figures are left out',
        () {
      final setup = originalSetup(
        drawing(1600, 900),
        [
          fig('tiny', h: 2, role: SuggestedRole.actor),
          fig('tree', h: 400),
          fig('gone', h: 400, role: SuggestedRole.actor),
          fig('huge',
              h: 900,
              role: SuggestedRole.actor,
              orientation: FigureOrientation.sideLeft),
        ],
        available: (f) => f.id.value != 'gone',
      );
      expect([for (final s in setup) s.figure.value], ['tiny', 'huge']);
      expect(setup[0].scale, LayoutLimits.minScale);
      expect(setup[1].scale, closeTo(1 / 0.35, 1e-9));
      expect(setup[1].facing, StageFacing.left);
      final big = originalSetup(drawing(100, 100), [
        fig('max', h: 100, w: 10, role: SuggestedRole.actor),
      ]);
      expect(big.single.scale, closeTo(1 / 0.35, 1e-9));
    });
  });
}
