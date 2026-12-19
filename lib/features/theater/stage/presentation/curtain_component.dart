// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../../effects/effects.dart';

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

  static final List<double> _stops = [
    for (var i = 0; i <= _folds * 2; i++) i / (_folds * 2)
  ];
  static final List<Color> _colors = [
    for (var i = 0; i <= _folds * 2; i++) i.isEven ? _dark : _light
  ];
  static const double _shadowWidth = 40;
  static const double _halfWidth = StageGeometry.width / 2;

  /// Paints of one half in its own coordinates (x 0.._halfWidth), built once and reused every
  /// frame: the cloth, and the shadow along the leading edge for the left and the right half.
  static final Paint _cloth = Paint()
    ..shader = ui.Gradient.linear(
        Offset.zero, const Offset(_halfWidth, 0), _colors, _stops);
  static final Paint _leftEdge = Paint()
    ..shader = ui.Gradient.linear(const Offset(_halfWidth - _shadowWidth, 0),
        const Offset(_halfWidth, 0), const [Color(0x00000000), _shadow]);
  static final Paint _rightEdge = Paint()
    ..shader = ui.Gradient.linear(const Offset(_shadowWidth, 0), Offset.zero,
        const [Color(0x00000000), _shadow]);

  @override
  void render(Canvas canvas) {
    final amount = closed.clamp(0.0, 1.0);
    if (amount <= 0) return;
    final reach = _halfWidth * amount;
    _half(
        canvas,
        reach - _halfWidth,
        _leftEdge,
        const Rect.fromLTWH(
            _halfWidth - _shadowWidth, 0, _shadowWidth, StageGeometry.height));
    _half(canvas, StageGeometry.width - reach, _rightEdge,
        const Rect.fromLTWH(0, 0, _shadowWidth, StageGeometry.height));
  }

  /// One half with its left edge at [left]; [edge] shades its leading edge in [edgeRect].
  void _half(Canvas canvas, double left, Paint edge, Rect edgeRect) {
    canvas
      ..save()
      ..translate(left, 0)
      ..drawRect(
          const Rect.fromLTWH(0, 0, _halfWidth, StageGeometry.height), _cloth)
      ..drawRect(edgeRect, edge)
      ..restore();
  }
}
