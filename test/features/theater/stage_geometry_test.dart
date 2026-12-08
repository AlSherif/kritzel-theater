// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/presentation/stage_geometry.dart';

/// Phone and tablet sizes (logical pixels), portrait and landscape.
const screens = {
  'phone portrait': Size(390, 844),
  'phone landscape': Size(844, 390),
  'tablet portrait': Size(820, 1180),
  'tablet landscape': Size(1180, 820),
};

void main() {
  for (final MapEntry(key: name, value: screen) in screens.entries) {
    test('the stage box on a $name is the largest centered 16:9 box', () {
      final box = StageGeometry.stageBox(screen);
      expect(box.width / box.height, closeTo(16 / 9, 1e-9));
      expect(box.left, greaterThanOrEqualTo(0));
      expect(box.top, greaterThanOrEqualTo(0));
      expect(box.right, lessThanOrEqualTo(screen.width + 1e-9));
      expect(box.bottom, lessThanOrEqualTo(screen.height + 1e-9));
      expect(box.center.dx, closeTo(screen.width / 2, 1e-9));
      expect(box.center.dy, closeTo(screen.height / 2, 1e-9));
      // As large as possible: one side spans the screen.
      expect(
        (box.width - screen.width).abs() < 1e-9 ||
            (box.height - screen.height).abs() < 1e-9,
        isTrue,
      );
    });
  }

  test('a stage point maps to 1600 × 900 units, y on the foot line', () {
    final p = StageGeometry.position(const StagePoint(0.25, 1));
    expect(p.x, 400);
    expect(p.y, 900);
  });

  test('an empty screen gives an empty box', () {
    expect(StageGeometry.stageBox(Size.zero), Rect.zero);
  });
}
