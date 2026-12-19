// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui';

export 'package:kritzel_theater/core/crayon.dart' show Crayon;

/// The paper colour of the demo drawings.
const Color paperColor = Color(0xFFFBF6EA);

/// Paints [size] with paper: [paperColor] with a faint, seeded grain.
void paintPaper(Canvas canvas, Size size, {int seed = 0}) {
  canvas.drawRect(Offset.zero & size, Paint()..color = paperColor);
  final random = math.Random(seed);
  final count = (size.width * size.height / 400).round();
  const grains = [Color(0x14000000), Color(0x0F6B4E2A), Color(0x18FFFFFF)];
  for (final color in grains) {
    final points = [
      for (var i = 0; i < count ~/ grains.length; i++)
        Offset(random.nextDouble() * size.width,
            random.nextDouble() * size.height),
    ];
    canvas.drawPoints(
        PointMode.points,
        points,
        Paint()
          ..color = color
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round);
  }
}
