// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/effect_look.dart';
import '../domain/effect_variants.dart';
import 'stage_geometry.dart';
import 'stage_light.dart' show Fading;

/// A magic glow (plan looks-spike, item 7; a prototype, not mounted by the stage): a soft halo
/// around [box] (a figure's, or an optional light source's the writer switched on) in one colour
/// or cycling through several by hue, breathing slowly, with a few twinkling motes circling it
/// when [MagicGlowLook.sparkles] is above 0. The host mounts it behind a figure (so the halo
/// doesn't wash out its colours, finding L4 of the lighting spike) or over a light source on
/// the plate. Paper: a smooth halo; crayon: the halo with a ring of short crayon dashes. Under
/// [reduceMotion] it neither cycles nor breathes.
class MagicGlow extends PositionComponent with Fading {
  MagicGlow({
    required MagicGlowLook look,
    required this.box,
    this.style = EffectStyle.paper,
    this.reduceMotion = false,
    this.fadeSeconds = 0.8,
    int seed = 0,
    super.priority,
  })  : look = look.clamped(),
        _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final MagicGlowLook look;
  final ui.Rect box;
  final EffectStyle style;
  final bool reduceMotion;
  @override
  final double fadeSeconds;
  final int _seed;

  double _clock = 0;

  /// Whether it shows all its colours at once (more than one, not cycling).
  bool get colourful => look.colours.length > 1 && look.cycleHz <= 0;

  /// The colour drawn now.
  int get colourNow => look.colourAt(reduceMotion ? 0 : _clock);

  @override
  void update(double dt) {
    if (fade(dt)) _clock += dt;
  }

  @override
  void render(ui.Canvas canvas) {
    if (level <= 0) return;
    final t = reduceMotion ? 0.0 : _clock;
    final breathe = look.pulseHz <= 0 || reduceMotion
        ? 1.0
        : 0.82 + 0.18 * math.sin(t * 2 * math.pi * look.pulseHz + _seed);
    final s = level * look.strength * breathe;
    final colour = ui.Color(colourNow);
    final c = box.center;
    final r0 = math.max(box.width, box.height) / 2;
    final r = r0 * (1 + look.reach);
    // The halo hugs the figure: an oval as wide as the figure plus the reach, its gradient
    // squeezed to the same oval so it fades out at the oval's edge on every side.
    final squeeze = (box.width / 2 + r - r0) / r;
    final halo = ui.Paint()
      ..shader = ui.Gradient.radial(ui.Offset.zero, r, [
        colour.withValues(alpha: 0.55 * s),
        colour.withValues(alpha: 0.3 * s),
        colour.withValues(alpha: 0),
      ], const [
        0,
        0.55,
        1
      ]);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(squeeze, 1);
    if (colourful) {
      // Colourful (plan effects-round-2): every colour at once around the figure, slowly
      // turning, faded out by the halo's own gradient.
      final colours = [
        for (final argb in [...look.colours, look.colours.first])
          ui.Color(argb).withValues(alpha: 0.6 * s)
      ];
      final bounds = ui.Rect.fromCircle(center: ui.Offset.zero, radius: r);
      canvas
        ..saveLayer(bounds, ui.Paint())
        ..drawCircle(
            ui.Offset.zero,
            r,
            ui.Paint()
              ..shader = ui.Gradient.sweep(ui.Offset.zero, colours, null,
                  ui.TileMode.clamp, t * 0.3, t * 0.3 + 2 * math.pi))
        ..drawCircle(
            ui.Offset.zero,
            r,
            ui.Paint()
              ..blendMode = ui.BlendMode.dstIn
              ..shader = ui.Gradient.radial(ui.Offset.zero, r, const [
                ui.Color(0xFFFFFFFF),
                ui.Color(0x88FFFFFF),
                ui.Color(0x00FFFFFF),
              ], const [
                0,
                0.55,
                1
              ]))
        ..restore();
    } else {
      canvas.drawCircle(ui.Offset.zero, r, halo);
    }
    canvas.restore();
    canvas.drawCircle(
        c,
        r * 0.7,
        ui.Paint()
          ..shader = ui.Gradient.radial(c, r * 0.7, [
            colour.withValues(alpha: 0.3 * s),
            colour.withValues(alpha: 0),
          ])
          ..blendMode = ui.BlendMode.plus);
    if (style == EffectStyle.crayon) {
      final dash = ui.Paint()
        ..color = colour.withValues(alpha: 0.7 * s)
        ..strokeWidth = 3.5
        ..strokeCap = ui.StrokeCap.round;
      for (var i = 0; i < 18; i++) {
        final a = i * 2 * math.pi / 18 + t * 0.15;
        final p = c + ui.Offset(math.cos(a), math.sin(a)) * (r0 * 0.95 + 10);
        final q = c + ui.Offset(math.cos(a), math.sin(a)) * (r0 * 0.95 + 26);
        canvas.drawLine(p, q, dash);
      }
    }
    if (look.sparkles > 0) {
      final n = (4 + 8 * look.sparkles).round();
      final glint = ui.Paint()..blendMode = ui.BlendMode.plus;
      for (var i = 0; i < n; i++) {
        final a = i * 2 * math.pi / n + t * 0.6;
        final rr = r0 * (0.9 + 0.25 * math.sin(i * 1.7 + t));
        // Around the box's shape: wider for a wide figure.
        final wide = (box.width / math.max(1.0, box.height)).clamp(0.6, 1.4);
        final p = c + ui.Offset(math.cos(a) * rr * wide, math.sin(a) * rr);
        final tw = 0.5 + 0.5 * math.sin(t * 3 + i * 2.1);
        final k = 5 + 5 * tw;
        glint.color =
            const ui.Color(0xFFFFFFFF).withValues(alpha: 0.8 * s * tw);
        canvas
          ..drawLine(
              p - ui.Offset(k, 0), p + ui.Offset(k, 0), glint..strokeWidth = 2)
          ..drawLine(p - ui.Offset(0, k), p + ui.Offset(0, k), glint);
      }
    }
  }
}
