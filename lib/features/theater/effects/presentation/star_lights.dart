// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

/// Stars a story asks for (plan light-sources-and-shapes, "Stars"): tiny point lights in the
/// picture's sky, no sprites. A seeded scatter places [count] of them in the top 40 % of
/// [picture] outside every box in [avoid] (the figures); each is a small core with a soft halo,
/// breathing at 0.15 to 0.5 Hz (with reduced motion too, and at every detail level), dimmed by
/// [dim] (the weather's star factor). They are drawn above the grade like the glows: they give
/// light only to themselves, not to the ground (no practicals).
class StarLights extends PositionComponent {
  StarLights({
    required this.count,
    required ui.Rect picture,
    List<ui.Rect> avoid = const [],
    this.seed = 7,
    this.dim = 1,
    super.priority,
  }) {
    place(picture, avoid);
  }

  /// How many stars (12 soft, 24 twinkling, 48 many).
  final int count;
  final int seed;

  /// The weather's star factor (0 hides them, 1 full).
  double dim;

  double _t = 0;

  /// Where each star stands (stage units), its core radius and breathing rate and phase.
  final List<({ui.Offset at, double core, double hz, double phase})> stars = [];

  /// The share of the picture's height the stars keep to, from its top.
  static const double skyShare = 0.4;

  /// Places the stars in [picture]'s sky outside [avoid] (a new picture: a pan, a new scene).
  void place(ui.Rect picture, List<ui.Rect> avoid) {
    stars.clear();
    final random = math.Random(seed);
    final sky = ui.Rect.fromLTWH(
        picture.left, picture.top, picture.width, picture.height * skyShare);
    for (var i = 0; i < count; i++) {
      ui.Offset? at;
      for (var tries = 0; tries < 24 && at == null; tries++) {
        final p = ui.Offset(sky.left + random.nextDouble() * sky.width,
            sky.top + random.nextDouble() * sky.height);
        if (!avoid.any((box) => box.inflate(6).contains(p))) at = p;
      }
      // A sky full of figures keeps fewer stars rather than stars on the figures.
      if (at == null) continue;
      stars.add((
        at: at,
        core: 1 + random.nextDouble() * 1.5,
        hz: 0.15 + random.nextDouble() * 0.35,
        phase: random.nextDouble() * math.pi * 2,
      ));
    }
  }

  /// A star's brightness now (0.6..1).
  double levelOf(({ui.Offset at, double core, double hz, double phase}) s) =>
      0.8 + 0.2 * math.sin(_t * s.hz * math.pi * 2 + s.phase);

  @override
  void update(double dt) => _t += dt;

  @override
  void render(ui.Canvas canvas) {
    final d = dim.clamp(0.0, 1.0);
    if (d <= 0.01) return;
    for (final s in stars) {
      final a = d * levelOf(s);
      final halo = s.core * 4;
      canvas.drawCircle(
          s.at,
          halo,
          ui.Paint()
            ..blendMode = ui.BlendMode.plus
            ..shader = ui.Gradient.radial(s.at, halo, [
              ui.Color.from(alpha: 0.35 * a, red: 0.9, green: 0.925, blue: 1),
              const ui.Color(0x00E6ECFF),
            ]));
      canvas.drawCircle(
          s.at,
          s.core,
          ui.Paint()
            ..blendMode = ui.BlendMode.plus
            ..color = ui.Color.from(alpha: a, red: 0.9, green: 0.925, blue: 1));
    }
  }
}
