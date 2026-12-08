// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import 'stage_geometry.dart';

/// The stage curtain: two red cloth halves that slide in from the sides. [closed] 0 = open
/// (nothing drawn), 1 = closed (the halves meet in the middle). Painted at runtime, no assets.
class CurtainComponent extends PositionComponent {
  CurtainComponent({super.priority})
      : super(size: Vector2(StageGeometry.width, StageGeometry.height));

  /// How far the curtain is closed, 0..1.
  double closed = 0;

  /// Folds per half.
  static const int _folds = 7;
  static const Color _light = Color(0xFFB3202E);
  static const Color _dark = Color(0xFF6E0E18);
  static const Color _shadow = Color(0x66000000);

  @override
  void render(Canvas canvas) {
    final amount = closed.clamp(0.0, 1.0);
    if (amount <= 0) return;
    const half = StageGeometry.width / 2;
    final reach = half * amount;
    _half(canvas, Rect.fromLTWH(reach - half, 0, half, size.y),
        innerRight: true);
    _half(canvas, Rect.fromLTWH(StageGeometry.width - reach, 0, half, size.y),
        innerRight: false);
  }

  /// One half in [rect]; its inner (leading) edge is on the right for the left half.
  void _half(Canvas canvas, Rect rect, {required bool innerRight}) {
    final stops = <double>[];
    final colors = <Color>[];
    for (var i = 0; i <= _folds * 2; i++) {
      stops.add(i / (_folds * 2));
      colors.add(i.isEven ? _dark : _light);
    }
    canvas.drawRect(
        rect,
        Paint()
          ..shader =
              ui.Gradient.linear(rect.topLeft, rect.topRight, colors, stops));
    // A soft shadow along the leading edge, so the two halves read as cloth meeting.
    const shadowWidth = 40.0;
    final edge = innerRight
        ? Rect.fromLTWH(rect.right - shadowWidth, 0, shadowWidth, rect.height)
        : Rect.fromLTWH(rect.left, 0, shadowWidth, rect.height);
    canvas.drawRect(
        edge,
        Paint()
          ..shader = ui.Gradient.linear(
            innerRight ? edge.topLeft : edge.topRight,
            innerRight ? edge.topRight : edge.topLeft,
            const [Color(0x00000000), _shadow],
          ));
  }
}
