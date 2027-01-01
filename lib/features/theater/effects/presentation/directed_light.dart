// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/light_rules.dart';
import '../domain/light_tint.dart';
import 'stage_geometry.dart';
import 'stage_light.dart' show Fading;

/// Directed coloured light (plan lighting-spike, item 8; a prototype, not mounted by the stage):
/// a cone of [colour] from [origin] (stage units; a point, or a light-source figure's centre)
/// toward [target] (a figure's box or a point), [spreadDeg] wide, with a soft pool where it
/// lands. Drawn over the graded stage; the grade keeps the pool lit when the host adds it as a
/// [LightPool]. A smooth beam with soft edges in every effect style (no crayon strokes since plan
/// lights-quick-wins). It sways a little unless [reduceMotion].
class DirectedLight extends PositionComponent with Fading {
  DirectedLight({
    required this.origin,
    required this.target,
    required this.colour,
    this.spreadDeg = 24,
    this.strength = LightStrength.normal,
    this.reduceMotion = false,
    this.fadeSeconds = 0.8,
    this.flicker = LightFlicker.none,
    this.hardEdge = false,
    this.originWidth,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  /// Where it comes from (stage units). The host may move it (a window in a picture that
  /// pans).
  ui.Offset origin;

  /// Where the light lands (stage units); its pool is an ellipse over the rect's lower part.
  /// The host may move it (the light follows a walking figure).
  ui.Rect target;

  /// Its colour (ARGB). The host may change it (a room's window shaft takes the light of a
  /// changing time).
  int colour;
  final double spreadDeg;
  final LightStrength strength;
  final bool reduceMotion;
  @override
  final double fadeSeconds;

  /// How it flickers (plan effects-round-2: a failing lamp stutters); steady under
  /// [reduceMotion].
  final LightFlicker flicker;

  /// A hard (harsh) edge: a sharper rim and more contrast.
  final bool hardEdge;

  /// How wide it starts (stage units; null: at a point, a spotlight's cone). A window's light
  /// leaves the window across the pane (owner, 2026-12-31: "full window width without the
  /// dot"): a band [originWidth] wide at [origin], across the beam, that widens to the cone's
  /// width at its far end when that is wider, with no bright spot at the source, its colour
  /// thinned by how much wider it is than the cone so it brings no more light. The host may
  /// change it (a window in a picture that pans).
  double? originWidth;

  /// The colour's alpha along a band from a window ([originWidth]), at [bandStops] of its
  /// length, times its strength: faint where it leaves the window, fullest a fifth of the way
  /// down, as much light in all as the cone's 0.75, 0.35 and 0.12 at its width.
  static const List<double> bandAlphas = [0.06, 0.4, 0.3, 0.12];
  static const List<double> bandStops = [0, 0.2, 0.6, 1];

  /// A factor on how strongly it shows (0..1; 1: as its [strength] says). The host may change
  /// it (a room's window shaft follows its patch of light).
  double gain = 1;
  final int _seed;

  /// The flicker's brightness factor now (1 when steady).
  double get flickerLevel => reduceMotion ? 1 : flicker.at(_clock, seed: _seed);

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
  void render(ui.Canvas canvas) {
    if (level <= 0 || gain <= 0) return;
    final s =
        strength.value * gain * level * flickerLevel * (hardEdge ? 1.2 : 1);
    final c = ui.Color(colour);
    final sway = reduceMotion ? 0.0 : math.sin(_clock * 0.7) * 0.015;
    final half = spreadDeg / 2 * math.pi / 180;
    final a = direction + sway;
    final l = length;
    ui.Offset at(double angle, double r) =>
        origin + ui.Offset(math.cos(angle), math.sin(angle)) * r;
    final wide = originWidth;
    final ui.Path cone;
    // A band from a window brings no more light than the cone it replaces: [bandAlphas] carry
    // the cone's light along the length at the cone's width, and a wider band is thinned by
    // how much wider it is.
    var thin = 1.0;
    if (wide == null) {
      cone = ui.Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(at(a - half, l).dx, at(a - half, l).dy)
        ..arcToPoint(at(a + half, l), radius: ui.Radius.circular(l))
        ..close();
    } else {
      final far = 2 * l * math.tan(half);
      final w = math.max(wide, far);
      final across = ui.Offset(-math.sin(a), math.cos(a));
      final tip = at(a, l);
      cone = ui.Path()
        ..moveTo((origin - across * (wide / 2)).dx,
            (origin - across * (wide / 2)).dy)
        ..lineTo((origin + across * (wide / 2)).dx,
            (origin + across * (wide / 2)).dy)
        ..lineTo((tip + across * (w / 2)).dx, (tip + across * (w / 2)).dy)
        ..lineTo((tip - across * (w / 2)).dx, (tip - across * (w / 2)).dy)
        ..close();
      thin = math.min(1.0, 2 * far / math.max(1.0, wide + w));
    }
    final end = at(a, l);
    canvas.save();
    // Soft edges: the cone drawn through a blur.
    final blur = hardEdge ? 3.0 : 14.0;
    canvas.saveLayer(
        cone.getBounds().inflate(40),
        ui.Paint()
          ..imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur));
    canvas.drawPath(
        cone,
        ui.Paint()
          ..shader = wide == null
              ? ui.Gradient.linear(origin, end, [
                  c.withValues(alpha: 0.75 * s),
                  c.withValues(alpha: 0.35 * s),
                  c.withValues(alpha: 0.12 * s),
                ], const [
                  0,
                  0.6,
                  1
                ])
              // A band fades in below the window (the window's drawing stays clear, no spot)
              // and, as wide as the cone, carries the cone's light along its length.
              : ui.Gradient.linear(
                  origin,
                  end,
                  [
                    for (final f in bandAlphas)
                      c.withValues(alpha: f * s * thin),
                  ],
                  bandStops));
    canvas.restore();
    // The pool where it lands, and a bright spot at a point source (none across a window).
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
    if (wide != null) {
      canvas.restore();
      return;
    }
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
}
