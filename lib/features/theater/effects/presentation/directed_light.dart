// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/core/crayon.dart';

import '../domain/effect_look.dart';
import '../domain/light_rules.dart';
import '../domain/light_tint.dart';
import 'stage_geometry.dart';
import 'stage_light.dart' show Fading;

/// Directed coloured light (plan lighting-spike, item 8; a prototype, not mounted by the stage):
/// a cone of [colour] from [origin] (stage units; a point, or a light-source figure's centre)
/// toward [target] (a figure's box or a point), [spreadDeg] wide, with a soft pool where it
/// lands. Drawn over the graded stage; the grade keeps the pool lit when the host adds it as a
/// [LightPool]. [EffectStyle.paper]: a smooth beam with soft edges; [EffectStyle.crayon]: the
/// beam hatched with crayon strokes along it. It sways a little unless [reduceMotion].
class DirectedLight extends PositionComponent with Fading {
  DirectedLight({
    required this.origin,
    required this.target,
    required this.colour,
    this.spreadDeg = 24,
    this.strength = LightStrength.normal,
    this.style = EffectStyle.paper,
    this.reduceMotion = false,
    this.fadeSeconds = 0.8,
    this.flicker = LightFlicker.none,
    this.hardEdge = false,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final ui.Offset origin;

  /// Where the light lands (stage units); its pool is an ellipse over the rect's lower part.
  /// The host may move it (the light follows a walking figure).
  ui.Rect target;
  final int colour;
  final double spreadDeg;
  final LightStrength strength;
  final EffectStyle style;
  final bool reduceMotion;
  @override
  final double fadeSeconds;

  /// How it flickers (plan effects-round-2: a failing lamp stutters); steady under
  /// [reduceMotion].
  final LightFlicker flicker;

  /// A hard (harsh) edge: a sharper rim and more contrast.
  final bool hardEdge;
  final int _seed;

  /// The flicker's brightness factor now (1 when steady).
  double get flickerLevel => reduceMotion ? 1 : flicker.at(_clock, seed: _seed);

  ui.Image? _hatch;
  double _clock = 0;

  /// The beam's direction (radians, clockwise from "to the right").
  double get direction =>
      math.atan2(target.center.dy - origin.dy, target.center.dx - origin.dx);

  /// The beam's length (stage units): to the target's far side.
  double get length =>
      (target.center - origin).distance + target.shortestSide * 0.5;

  @override
  void update(double dt) {
    if (fade(dt)) _clock += dt;
  }

  @override
  void onRemove() {
    _hatch?.dispose();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    if (level <= 0) return;
    final s = strength.value * level * flickerLevel * (hardEdge ? 1.2 : 1);
    final c = ui.Color(colour);
    final sway = reduceMotion ? 0.0 : math.sin(_clock * 0.7) * 0.015;
    final half = spreadDeg / 2 * math.pi / 180;
    final a = direction + sway;
    final l = length;
    ui.Offset at(double angle, double r) =>
        origin + ui.Offset(math.cos(angle), math.sin(angle)) * r;
    final cone = ui.Path()
      ..moveTo(origin.dx, origin.dy)
      ..lineTo(at(a - half, l).dx, at(a - half, l).dy)
      ..arcToPoint(at(a + half, l), radius: ui.Radius.circular(l))
      ..close();
    final end = at(a, l);
    canvas.save();
    // Soft edges: the cone drawn through a blur.
    final blur = hardEdge ? 3.0 : 14.0;
    canvas.saveLayer(
        cone.getBounds().inflate(40),
        ui.Paint()
          ..imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur));
    if (style == EffectStyle.crayon) {
      canvas.clipPath(cone);
      final hatch = _hatch ??= _paintHatch(c);
      canvas.translate(origin.dx, origin.dy);
      canvas.rotate(a);
      canvas.drawImageRect(
          hatch,
          ui.Offset.zero &
              ui.Size(hatch.width.toDouble(), hatch.height.toDouble()),
          ui.Rect.fromLTWH(0, -l * math.tan(half), l, 2 * l * math.tan(half)),
          ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, s));
    } else {
      canvas.drawPath(
          cone,
          ui.Paint()
            ..shader = ui.Gradient.linear(origin, end, [
              c.withValues(alpha: 0.75 * s),
              c.withValues(alpha: 0.35 * s),
              c.withValues(alpha: 0.12 * s),
            ], const [
              0,
              0.6,
              1
            ]));
    }
    canvas.restore();
    // The pool where it lands, and a bright spot at the source.
    final pool = ui.Rect.fromCenter(
        center:
            ui.Offset(target.center.dx, target.bottom - target.height * 0.05),
        width: target.width * 1.4,
        height: target.height * 0.22);
    canvas.drawOval(
        pool,
        ui.Paint()
          ..shader = ui.Gradient.radial(pool.center, pool.width / 2, [
            c.withValues(alpha: 0.45 * s),
            c.withValues(alpha: 0),
          ])
          ..blendMode = ui.BlendMode.plus);
    canvas.drawCircle(
        origin,
        26,
        ui.Paint()
          ..shader = ui.Gradient.radial(origin, 26, [
            const ui.Color(0xFFFFFFFF).withValues(alpha: 0.8 * s),
            c.withValues(alpha: 0),
          ])
          ..blendMode = ui.BlendMode.plus);
    canvas.restore();
  }

  /// Crayon strokes along the beam (a unit beam pointing right, 512 × 256).
  ui.Image _paintHatch(ui.Color c) {
    const w = 512.0, h = 256.0;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final crayon = Crayon(canvas, seed: _seed);
    final random = math.Random(_seed);
    for (var i = 0; i < 70; i++) {
      final y = random.nextDouble() * h;
      final x0 = random.nextDouble() * w * 0.3;
      final x1 = x0 + w * (0.4 + random.nextDouble() * 0.6);
      crayon.line([ui.Offset(x0, y), ui.Offset(math.min(w, x1), y)],
          c.withValues(alpha: 0.5 + random.nextDouble() * 0.4),
          width: 3 + random.nextDouble() * 3);
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(w.toInt(), h.toInt());
    } finally {
      picture.dispose();
    }
  }
}
