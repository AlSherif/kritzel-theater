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

/// Thunder (plan lighting-spike, item 5; a prototype, not mounted by the stage): at most two
/// soft white flashes over the stage ([ThunderRules]; no strobe) and a short sideways shake that
/// the host applies to the stage through [onShake] (stage units; 0 at the end). A paper zigzag
/// bolt shows in the sky during the first flash ([bolt]: its top, stage units). Under
/// [reduceMotion] one weak flash and no shake. The rumble comes later with sounds.
class ThunderFlash extends PositionComponent {
  ThunderFlash({
    this.strength = LightStrength.normal,
    this.onShake,
    this.bolt,
    this.style = EffectStyle.paper,
    this.reduceMotion = false,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final LightStrength strength;
  final void Function(double dx)? onShake;
  final ui.Offset? bolt;
  final EffectStyle style;
  final bool reduceMotion;
  final int _seed;

  double _t = 0;
  ui.Picture? _bolt;

  /// Seconds until it removes itself.
  static double get seconds => math.max(
      ThunderRules.shakeSeconds,
      ThunderRules.flashes *
          (ThunderRules.flashSeconds + ThunderRules.flashGapSeconds));

  /// The flash's brightness now.
  double get flash => reduceMotion
      ? ThunderRules.flashAt(_t, strength) *
          (_t < ThunderRules.flashSeconds ? 0.5 : 0)
      : ThunderRules.flashAt(_t, strength);

  @override
  Future<void> onLoad() async {
    final top = bolt;
    if (top == null) return;
    final recorder = ui.PictureRecorder();
    final crayon = Crayon(ui.Canvas(recorder), seed: _seed);
    final random = math.Random(_seed);
    final points = <ui.Offset>[top];
    var p = top;
    for (var i = 0; i < 5; i++) {
      p += ui.Offset((i.isEven ? 1 : -1) * (24 + random.nextDouble() * 20),
          40 + random.nextDouble() * 20);
      points.add(p);
    }
    final path = ui.Path()
      ..addPolygon([
        ...points,
        for (final q in points.reversed) q + const ui.Offset(16, -4),
      ], true);
    if (style == EffectStyle.paper) {
      crayon.shape(path, const ui.Color(0xFFFFE45C), const ui.Color(0xFFE0A21A),
          outlineWidth: 2.5);
    } else {
      crayon.line(points, const ui.Color(0xFFFFD23F), width: 7);
    }
    _bolt = recorder.endRecording();
  }

  @override
  void update(double dt) {
    _t += dt;
    if (!reduceMotion) onShake?.call(ThunderRules.shakeAt(_t, strength));
    if (_t > seconds) {
      onShake?.call(0);
      removeFromParent();
    }
  }

  @override
  void onRemove() {
    _bolt?.dispose();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final f = flash;
    if (_bolt case final bolt? when _t < ThunderRules.flashSeconds * 2.5) {
      canvas.drawPicture(bolt);
    }
    if (f <= 0) return;
    canvas.drawRect(
        ui.Offset.zero & size.toSize(),
        ui.Paint()
          ..color = ui.Color.fromRGBO(255, 253, 240, f)
          ..blendMode = ui.BlendMode.screen);
  }
}

/// A rainbow (plan lighting-spike, item 5; a prototype, not mounted by the stage): an arc of
/// seven bands over the stage behind the figures, fading in; [EffectStyle.paper]: bands of paper
/// cut-outs with a crayon edge and a soft shadow; [EffectStyle.crayon]: crayon strokes along
/// each band. [arc] is the outer circle's bounds (stage units; default a wide arc from the
/// left third to the right third, its foot on the stage's lower third).
class PaperRainbow extends PositionComponent with Fading {
  PaperRainbow({
    this.arc,
    this.style = EffectStyle.paper,
    this.strength = LightStrength.normal,
    this.fadeSeconds = 2.0,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  final ui.Rect? arc;
  final EffectStyle style;
  final LightStrength strength;
  @override
  final double fadeSeconds;
  final int _seed;

  ui.Picture? _picture;

  static const List<int> colours = [
    0xFFE85D5D,
    0xFFF29D3A,
    0xFFF6D55C,
    0xFF7CC36B,
    0xFF5DA9DD,
    0xFF6C6FD1,
    0xFFA66CC9,
  ];

  ui.Rect get _arc =>
      arc ??
      ui.Rect.fromCenter(
          center: const ui.Offset(
              StageGeometry.width / 2, StageGeometry.height * 0.72),
          width: StageGeometry.width * 0.8,
          height: StageGeometry.height * 1.1);

  @override
  Future<void> onLoad() async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final crayon = Crayon(canvas, seed: _seed);
    final outer = _arc;
    final band = outer.width * 0.022;
    for (final (i, c) in colours.indexed) {
      final r = outer.deflate(band * i);
      final inner = r.deflate(band);
      final path = ui.Path()
        ..addArc(r, math.pi, math.pi)
        ..arcTo(inner, 0, -math.pi, false)
        ..close();
      final colour = ui.Color(c);
      if (style == EffectStyle.paper) {
        canvas.drawPath(
            path.shift(const ui.Offset(3, 5)),
            ui.Paint()
              ..color = const ui.Color(0x22000000)
              ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3));
        crayon.shape(path, colour, darker(colour, 0.3), outlineWidth: 1.6);
      } else {
        final mid = r.deflate(band / 2);
        for (var k = 0; k < 3; k++) {
          final wobble = mid.inflate((k - 1) * band * 0.25);
          final points = [
            for (var a = math.pi; a <= 2 * math.pi + 0.001; a += math.pi / 40)
              wobble.center +
                  ui.Offset(math.cos(a) * wobble.width / 2,
                      math.sin(a) * wobble.height / 2),
          ];
          crayon.line(points, colour.withValues(alpha: 0.85),
              width: band * 0.45);
        }
      }
    }
    _picture = recorder.endRecording();
  }

  @override
  void update(double dt) => fade(dt);

  @override
  void onRemove() {
    _picture?.dispose();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final picture = _picture;
    if (picture == null || level <= 0) return;
    final alpha = level * (0.55 + 0.45 * strength.value);
    canvas.saveLayer(ui.Offset.zero & size.toSize(),
        ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, alpha));
    canvas.drawPicture(picture);
    canvas.restore();
  }
}
