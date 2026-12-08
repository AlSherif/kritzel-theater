// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui';

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

/// The fixed stage every story is played on (ADR-0007): 16:9, 1600 × 900 logical units. A
/// [StagePoint] (normalized 0..1) maps to these units; y is a figure's foot line.
abstract final class StageGeometry {
  static const double width = 1600;
  static const double height = 900;
  static const double aspectRatio = width / height;

  /// Height of a figure at scale 1.0: 35 % of the stage height.
  static const double figureHeight = height * 0.35;

  /// Height of a bounce jump: 10 % of the stage height.
  static const double bounceHeight = height * 0.10;

  /// Caption font size as a fraction of the stage box height.
  static const double captionFontFraction = 0.05;

  /// The stage position (units) of [point].
  static Vector2 position(StagePoint point) =>
      Vector2(point.x * width, point.y * height);

  /// The largest 16:9 rectangle that fits into [screen], centered; the rest is letterbox.
  static Rect stageBox(Size screen) {
    if (screen.width <= 0 || screen.height <= 0) return Rect.zero;
    final boxWidth = screen.width / screen.height > aspectRatio
        ? screen.height * aspectRatio
        : screen.width;
    final boxHeight = boxWidth / aspectRatio;
    return Rect.fromLTWH(
      (screen.width - boxWidth) / 2,
      (screen.height - boxHeight) / 2,
      boxWidth,
      boxHeight,
    );
  }
}
