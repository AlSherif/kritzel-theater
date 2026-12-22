// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../effects/effects.dart';

/// The narrator's speaker cue: the stage edges darken softly (up to 25 % alpha), pulsing slowly
/// at 0.6 Hz. Drawn above the roles and below the cover of a scene change; it never covers the figures' centre.
class StageVignette extends PositionComponent {
  StageVignette({super.priority})
      : super(size: Vector2(StageGeometry.width, StageGeometry.height));

  static const double _fadeSeconds = 0.2;
  static const double _pulseHz = 0.6;

  var _on = false;
  double _level = 0;
  double _clock = 0;

  /// Whether the vignette is shown (or fading in).
  bool get shown => _on;

  /// Alpha of the darkened edges now (0 = invisible; at most 0.25).
  double get opacity =>
      _level * (0.2 + 0.05 * math.sin(2 * math.pi * _pulseHz * _clock));

  /// Fades the vignette in ([on]) or out over 200 ms.
  void show(bool on) {
    if (on && !_on) _clock = 0;
    _on = on;
  }

  @override
  void update(double dt) {
    _clock += dt;
    _level = _on
        ? math.min(1, _level + dt / _fadeSeconds)
        : math.max(0, _level - dt / _fadeSeconds);
  }

  @override
  void render(Canvas canvas) {
    final alpha = opacity;
    if (alpha <= 0) return;
    final rect = Offset.zero & size.toSize();
    canvas.drawRect(
      rect,
      Paint()
        ..shader = Gradient.radial(
          rect.center,
          rect.size.longestSide * 0.6,
          [const Color(0x00000000), Color.fromRGBO(0, 0, 0, alpha)],
          const [0.55, 1.0],
        ),
    );
  }
}
