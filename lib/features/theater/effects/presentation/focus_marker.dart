// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/core/crayon.dart';

import '../domain/effect_look.dart';
import '../domain/light_rules.dart';
import 'paper_shapes.dart';
import 'stage_geometry.dart';
import 'stage_light.dart' show Fading;

/// The focus on what a line talks about (plan lighting-spike, item 6; a prototype, not mounted
/// by the stage): a mark on a figure's box or a stage point ([target], stage units) with a
/// [FocusHint]:
/// - [FocusHint.glow]: a soft warm-white halo around it;
/// - [FocusHint.spotlight]: nothing drawn here; the host darkens the stage around it with
///   [StageGrade.shadeTarget] (the same as the speaker's light) and this draws a faint rim;
/// - [FocusHint.shimmer]: a few paper stars circling it, twinkling (with [glints], the new look
///   of plan effect-looks: four-point glints of light; [dark] tells whether they are added light
///   or drawn over a pale picture);
/// - [FocusHint.pointer]: a small paper arrow bobbing above it.
/// It comes and goes in [fadeSeconds]; nothing moves under [reduceMotion].
class FocusMarker extends PositionComponent with Fading {
  FocusMarker({
    required this.target,
    required this.hint,
    this.strength = LightStrength.normal,
    this.style = EffectStyle.paper,
    this.colour = 0xFFFFF3C4,
    this.reduceMotion = false,
    this.fadeSeconds = 0.4,
    this.glints = false,
    this.dark = false,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  ui.Rect target;
  final FocusHint hint;
  final LightStrength strength;
  final EffectStyle style;
  final int colour;
  final bool reduceMotion;
  @override
  final double fadeSeconds;
  final bool glints;
  final bool dark;
  final int _seed;

  PaperAtlas? _stars;
  ui.Picture? _arrow;
  double _clock = 0, _shown = 0;

  @override
  Future<void> onLoad() async {
    if (hint == FocusHint.shimmer && !glints) {
      _stars = PaperAtlas.build(
          shapes: const [PaperShape.star],
          palette: const [0xFFFFD54A, 0xFFFFF6D8],
          style: style,
          seed: _seed);
    }
    if (hint == FocusHint.pointer) {
      final recorder = ui.PictureRecorder();
      final crayon = Crayon(ui.Canvas(recorder), seed: _seed);
      // Pointing down, its tip at (0, 0).
      final path = ui.Path()
        ..addPolygon(const [
          ui.Offset(0, 0),
          ui.Offset(-30, -34),
          ui.Offset(-12, -34),
          ui.Offset(-12, -70),
          ui.Offset(12, -70),
          ui.Offset(12, -34),
          ui.Offset(30, -34),
        ], true);
      const fill = ui.Color(0xFFFF8FB1);
      if (style == EffectStyle.paper) {
        crayon.shape(path, fill, darker(fill, 0.4), outlineWidth: 3);
      } else {
        crayon.stroke(path, darker(fill, 0.2), width: 5);
      }
      _arrow = recorder.endRecording();
    }
  }

  @override
  void update(double dt) {
    if (!fade(dt)) return;
    _clock += dt;
    if (glints || style == EffectStyle.crayon || _clock - _shown >= 1 / 12) {
      _shown = _clock;
    }
  }

  @override
  void onRemove() {
    _stars?.dispose();
    _arrow?.dispose();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    if (level <= 0) return;
    final s = strength.value * level;
    final t = reduceMotion ? 0.0 : _shown;
    final c = ui.Color(colour);
    switch (hint) {
      case FocusHint.glow:
        final r = target.longestSide * (0.65 + 0.25 * strength.value);
        final pulse =
            reduceMotion ? 1.0 : 0.9 + 0.1 * math.sin(t * 2 * math.pi * 0.6);
        canvas.drawOval(
            ui.Rect.fromCenter(
                center: target.center,
                width: target.width + r,
                height: target.height + r * 0.6),
            ui.Paint()
              ..shader = ui.Gradient.radial(target.center, r, [
                c.withValues(alpha: 0.7 * s * pulse),
                c.withValues(alpha: 0.3 * s * pulse),
                c.withValues(alpha: 0),
              ], const [
                0,
                0.55,
                1
              ])
              ..blendMode = ui.BlendMode.plus);
      case FocusHint.spotlight:
        canvas.drawOval(
            target.inflate(target.shortestSide * 0.15),
            ui.Paint()
              ..style = ui.PaintingStyle.stroke
              ..strokeWidth = 18
              ..color = c.withValues(alpha: 0.18 * s)
              ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 12));
      case FocusHint.shimmer:
        final stars = _stars;
        if (stars == null && !glints) return;
        final n = 5 + (strength.value * 4).round();
        final rx = target.width * 0.62, ry = target.height * 0.55;
        for (var i = 0; i < n; i++) {
          final a = i * 2 * math.pi / n + t * 0.9;
          final at =
              target.center + ui.Offset(math.cos(a) * rx, math.sin(a) * ry);
          final twinkle =
              reduceMotion ? 1.0 : 0.7 + 0.3 * math.sin(i * 1.7 + t * 4);
          final size = 64 * twinkle;
          if (stars == null) {
            _glint(canvas, at, size, twinkle * s);
            continue;
          }
          canvas.drawCircle(
              at,
              size * 0.45,
              ui.Paint()
                ..shader = ui.Gradient.radial(at, size * 0.45, [
                  c.withValues(alpha: 0.45 * s * twinkle),
                  c.withValues(alpha: 0),
                ])
                ..blendMode = ui.BlendMode.plus);
          canvas.drawImageRect(
              stars.image,
              stars.cell(PaperShape.star, i % 2, i),
              ui.Rect.fromCenter(center: at, width: size, height: size),
              ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, level));
        }
      case FocusHint.pointer:
        final arrow = _arrow;
        if (arrow == null) return;
        final bob = reduceMotion ? 0.0 : math.sin(t * 2 * math.pi * 0.9) * 10;
        canvas
          ..save()
          ..translate(target.center.dx, target.top - 14 + bob)
          ..scale(1.8)
          ..saveLayer(
              null, ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, level))
          ..drawPicture(arrow)
          ..restore()
          ..restore();
    }
  }

  /// A four-point glint with a bloom at [at]: added light in the dark, a golden star with a
  /// pale core on a pale picture.
  void _glint(ui.Canvas canvas, ui.Offset at, double size, double strength) {
    final halo = ui.Color(dark ? colour : 0xFFF2A63A);
    final blend = dark ? ui.BlendMode.plus : ui.BlendMode.srcOver;
    final alpha = (0.35 + strength).clamp(0.0, 1.0);
    canvas.drawCircle(
        at,
        size * 0.6,
        ui.Paint()
          ..blendMode = blend
          ..shader = ui.Gradient.radial(at, size * 0.6, [
            halo.withValues(alpha: 0.5 * alpha),
            halo.withValues(alpha: 0),
          ]));
    ui.Path star(double outer, double inner) => ui.Path()
      ..addPolygon([
        for (var i = 0; i < 8; i++)
          at +
              ui.Offset.fromDirection(
                  i * math.pi / 4 - math.pi / 2, i.isEven ? outer : inner),
      ], true);
    if (!dark) {
      canvas.drawPath(star(size * 0.6, size * 0.1),
          ui.Paint()..color = halo.withValues(alpha: alpha));
    }
    canvas.drawPath(
        star(size * (dark ? 0.6 : 0.42), size * (dark ? 0.07 : 0.06)),
        ui.Paint()
          ..blendMode = blend
          ..color = const ui.Color(0xFFFFF6D8).withValues(alpha: alpha));
  }
}
