// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/light_tint.dart';
import '../domain/look_grade.dart';
import '../domain/toolkit.dart';
import 'stage_geometry.dart';
import 'stage_light.dart' show Fading;

/// The toolkit's colour wash (plan looks-spike, item 8; a prototype, not mounted by the stage):
/// a spectrum of 2–5 colours over the whole stage, the sky region, the ground or around a
/// target, still, drifting, pulsing or cycling, blended as a tint (`color`), as light (`screen`)
/// or as a shade (`multiply`). Drawn over the graded stage as one layer: the spectrum, cut to
/// its region by a soft alpha mask. Under [reduceMotion] it stands still.
class ColourWash extends PositionComponent with Fading {
  ColourWash({
    required ColourWashSpec spec,
    this.reduceMotion = false,
    this.fadeSeconds = 1.2,
    this.flicker = LightFlicker.none,
    this.hardEdge = false,
    this.seed = 0,
    super.priority,
  })  : spec = spec.clamped(),
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final ColourWashSpec spec;
  final bool reduceMotion;
  @override
  final double fadeSeconds;

  /// How a light wash flickers (plan effects-round-2, the light effect); steady under
  /// [reduceMotion].
  final LightFlicker flicker;

  /// A hard (harsh) edge around a target: a sharp rim and a little more contrast.
  final bool hardEdge;
  final int seed;

  double _clock = 0;

  /// The flicker's brightness factor now (1 when steady).
  double get flickerLevel => reduceMotion ? 1 : flicker.at(_clock, seed: seed);

  @override
  void update(double dt) {
    if (fade(dt)) _clock += dt;
  }

  /// The spectrum's colours at [t] seconds: a cycle walks every colour on to the next one's
  /// place, by hue.
  List<int> coloursAt(double t) {
    final list = spec.colours;
    if (spec.motion != WashMotion.cycle || reduceMotion) return list;
    final shift = spec.shiftAt(t) * list.length;
    return [
      for (var i = 0; i < list.length; i++)
        _hueMix(list[(i + shift.floor()) % list.length],
            list[(i + shift.floor() + 1) % list.length], shift - shift.floor()),
    ];
  }

  static int _hueMix(int a, int b, double t) {
    final (h0, s0, v0) = argbHsv(a);
    final (h1, s1, v1) = argbHsv(b);
    var dh = h1 - h0;
    if (dh > 180) dh -= 360;
    if (dh < -180) dh += 360;
    return hsvArgb(h0 + dh * t, s0 + (s1 - s0) * t, v0 + (v1 - v0) * t);
  }

  ui.BlendMode get _blend => switch (spec.blend) {
        WashBlend.tint => ui.BlendMode.color,
        WashBlend.glow => ui.BlendMode.screen,
        WashBlend.shade => ui.BlendMode.multiply,
      };

  /// The region's soft mask (alpha) as a shader.
  ui.Shader _mask(ui.Rect rect) {
    const h = StageGeometry.height;
    const on = ui.Color(0xFFFFFFFF), off = ui.Color(0x00FFFFFF);
    return switch (spec.region) {
      WashRegion.stage =>
        ui.Gradient.linear(ui.Offset.zero, const ui.Offset(0, h), [on, on]),
      WashRegion.sky => ui.Gradient.linear(ui.Offset.zero,
          const ui.Offset(0, h), [on, on, off], const [0, 0.28, 0.55]),
      WashRegion.ground => ui.Gradient.linear(ui.Offset.zero,
          const ui.Offset(0, h), [off, on, on], const [0.55, 0.78, 1]),
      WashRegion.target => ui.Gradient.radial(_centre, spec.radius * h,
          [on, on, off], hardEdge ? const [0, 0.78, 0.86] : const [0, 0.35, 1]),
    };
  }

  ui.Offset get _centre {
    final t = spec.target ?? (x: 0.5, y: 0.55);
    return ui.Offset(t.x * StageGeometry.width, t.y * StageGeometry.height);
  }

  @override
  void render(ui.Canvas canvas) {
    final t = reduceMotion ? 0.0 : _clock;
    final s = level *
        (reduceMotion ? spec.strength : spec.strengthAt(t)) *
        flickerLevel *
        (hardEdge ? 1.15 : 1);
    if (s <= 0.005) return;
    final rect = ui.Offset.zero & size.toSize();
    final colours = [for (final c in coloursAt(t)) ui.Color(c)];
    final stops = [
      for (var i = 0; i < colours.length; i++) i / (colours.length - 1)
    ];
    final ui.Shader spectrum;
    if (spec.region == WashRegion.target) {
      spectrum = ui.Gradient.radial(_centre, spec.radius * StageGeometry.height,
          colours, stops, ui.TileMode.mirror);
    } else {
      // Along the spectrum's angle across the stage; a drift slides it (mirrored, seamless).
      final a = spec.angleDeg * math.pi / 180;
      final d = ui.Offset(math.cos(a), math.sin(a)) * StageGeometry.width;
      final drift = spec.motion == WashMotion.drift && !reduceMotion
          ? spec.shiftAt(t) * 2
          : 0.0;
      final from = rect.center - d / 2 + d * drift;
      spectrum = ui.Gradient.linear(
          from, from + d, colours, stops, ui.TileMode.mirror);
    }
    canvas.saveLayer(
        rect,
        ui.Paint()
          ..blendMode = _blend
          ..color = ui.Color.fromRGBO(0, 0, 0, s.clamp(0.0, 1.0)));
    canvas.drawRect(rect, ui.Paint()..shader = spectrum);
    if (spec.region != WashRegion.stage) {
      canvas.drawRect(
          rect,
          ui.Paint()
            ..shader = _mask(rect)
            ..blendMode = ui.BlendMode.dstIn);
    }
    canvas.restore();
  }
}
