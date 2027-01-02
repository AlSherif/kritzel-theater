// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../domain/light_rules.dart';
import 'stage_geometry.dart';
import 'stage_light.dart' show Fading;

/// The glow of one light source (plan lighting-spike, item 1, Decision 3; mounted by the stage's
/// light layer since plan lights-and-toolkit), drawn over the graded stage, undimmed by the
/// night.
///
/// Two shapes are tried:
/// - around the source's [box] (stage units; a light source painted on the plate, or any
///   figure): a soft disc reaching [GlowLook.reach] times the box's half size beyond it;
/// - from a [mask] (the cut-out's art, or the plate cut at the box with its ink kept): the
///   silhouette widened, tinted and blurred, so the glow follows the drawn shape (drawn
///   [mirrored] for a figure looking left). The glow owns the [mask] and disposes it when
///   removed, unless [ownsMask] is false (a sprite the stage holds).
///
/// A lamp's, a window's or a moon's middle is never burnt out to white (ADR-0036 "Amendment: a
/// light takes its share"): its core is screened over the drawing in a deeper tone, near white
/// only in its very middle, and a cut-out is drawn itself over its halo, so its strokes stay
/// seen. The sun and the stars keep the light added.
///
/// A smooth glow: no crayon strokes since plan lights-quick-wins, and
/// no rays around a sun (owner, 2026-12-30: its glow alone). Stars twinkle slowly (0.3 Hz),
/// flames breathe (0.8 Hz, never a flicker), in steps of 1/12 s; nothing moves under
/// [reduceMotion].
class LightGlow extends PositionComponent with Fading {
  LightGlow({
    required this.look,
    required this.box,
    this.mask,
    this.ownsMask = true,
    this.mirrored = false,
    this.reduceMotion = false,
    this.fadeSeconds = 1.2,
    int seed = 0,
    super.priority,
  })  : _seed = seed,
        super(size: Vector2(StageGeometry.width, StageGeometry.height));

  /// The look (day and night, weather, strength); the host may change it, the strength eases
  /// over 0.8 s.
  GlowLook look;

  /// The source's box (stage units); the host may move it.
  ui.Rect box;
  final ui.Image? mask;
  final bool ownsMask;
  final bool mirrored;
  final bool reduceMotion;
  @override
  final double fadeSeconds;
  final int _seed;

  /// The soft glow's halo and core, drawn once per colour and shape (at full strength) and
  /// then only scaled and faded: a gradient drawn anew each frame costs too much on a slow
  /// GPU (the emulators' software rendering, plan lights-and-toolkit).
  ({String key, ui.Image halo, ui.Image core})? _soft;
  double _clock = 0;
  double _shownClock = 0;
  double _strength = -1;

  /// The radius of the source (stage units): half its box's longer side.
  double get sourceRadius => math.max(box.width, box.height) / 2;

  /// The glow's outer radius (stage units).
  double get outerRadius => sourceRadius * (1 + look.reach);

  /// The strength drawn now (eased, with the twinkle or the breathing).
  double get shownStrength {
    var s = math.max(0.0, _strength) * level;
    if (reduceMotion) return s;
    final t = _shownClock;
    if (look.twinkleHz > 0) {
      s *= 0.72 + 0.28 * math.sin(t * 2 * math.pi * look.twinkleHz + _seed);
    }
    if (look.flickerHz > 0) {
      s *= 0.88 +
          0.08 * math.sin(t * 2 * math.pi * look.flickerHz) +
          0.04 * math.sin(t * 2 * math.pi * look.flickerHz * 2.3 + 1);
    }
    return s;
  }

  @override
  void update(double dt) {
    if (!fade(dt)) return;
    _clock += dt;
    _strength = _strength < 0
        ? look.strength
        : _strength + (look.strength - _strength) * math.min(1, dt / 0.8);
    // It moves in steps of 1/12 s.
    if (_clock - _shownClock >= 1 / 12) {
      _shownClock = _clock;
    }
  }

  bool _maskReleased = false;

  @override
  void onRemove() {
    // Safe to run twice: Flame may remove a glow that is fading out itself and, in the same
    // frame, with its parent (seen on a slow emulator at a scene change).
    _disposeSoft();
    if (ownsMask && !_maskReleased) {
      _maskReleased = true;
      mask?.dispose();
    }
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final s = shownStrength;
    if (s <= 0.005) return;
    final colour = ui.Color(look.colour);
    if (mask != null) {
      _maskGlow(canvas, colour, s);
    } else {
      _softGlow(canvas, colour, s);
    }
    if (look.kind == LightSourceKind.star) _sparkle(canvas, colour, s);
  }

  void _softGlow(ui.Canvas canvas, ui.Color colour, double s) {
    final c = box.center;
    final r0 = sourceRadius, r = outerRadius;
    if (r <= 0) return;
    final inner = (r0 * look.core / r).clamp(0.0, 0.9);
    final ring = math.max(inner, r0 / r);
    final key =
        '${look.kind.name}/${colour.toARGB32()}/${ring.toStringAsFixed(3)}';
    final soft = _soft?.key == key ? _soft! : _paintSoft(key, colour, ring);
    // A coloured halo over the paper (shows by day), then light added in its middle (shows at
    // night); both at full strength in their images, faded to [s] here (a lamp's halo less, so a
    // lamp by day still glows faintly).
    ui.Paint at(double alpha) => ui.Paint()
      ..color = ui.Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0))
      ..filterQuality = ui.FilterQuality.low;
    canvas
      ..drawImageRect(soft.halo, _softSource,
          ui.Rect.fromCircle(center: c, radius: r), at(_adds ? s : 1.8 * s))
      ..drawImageRect(
          soft.core,
          _softSource,
          ui.Rect.fromCircle(center: c, radius: r * 0.6),
          at(s)..blendMode = _adds ? ui.BlendMode.plus : ui.BlendMode.screen);
  }

  /// Whether its light is added up to white (the sun's and the stars').
  bool get _adds =>
      look.kind == LightSourceKind.sun || look.kind == LightSourceKind.star;

  /// [c] with its weaker channels weaker still: screened it warms more than it whitens.
  static ui.Color _deep(ui.Color c) => ui.Color.from(
      alpha: 1, red: c.r * c.r, green: c.g * c.g, blue: c.b * c.b);

  /// The soft glow's halo image now (null before the first frame or with a mask).
  @visibleForTesting
  ui.Image? get softHalo => _soft?.halo;

  static const double _softSize = 128;
  static const ui.Rect _softSource =
      ui.Rect.fromLTWH(0, 0, _softSize, _softSize);

  ({String key, ui.Image halo, ui.Image core}) _paintSoft(
      String key, ui.Color colour, double ring) {
    _disposeSoft();
    ui.Image circle(List<ui.Color> colours, List<double>? stops) {
      const half = _softSize / 2;
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawCircle(
          const ui.Offset(half, half),
          half,
          ui.Paint()
            ..shader = ui.Gradient.radial(
                const ui.Offset(half, half), half, colours, stops));
      final picture = recorder.endRecording();
      try {
        return picture.toImageSync(_softSize.toInt(), _softSize.toInt());
      } finally {
        picture.dispose();
      }
    }

    // A window's pale yellow would turn green over the blue night: deeper still.
    final window = look.kind == LightSourceKind.window;
    final deep = window ? _deep(_deep(colour)) : _deep(colour);
    // A moon's colour is nearly white already, a window has no lamp in its middle.
    final most = look.kind == LightSourceKind.moon
        ? 0.5
        : window
            ? 0.6
            : 0.95;
    final white = window ? 0.0 : 0.45;
    final soft = _adds
        ? (
            key: key,
            halo: circle([
              colour.withValues(alpha: 0.45),
              colour.withValues(alpha: 0.22),
              colour.withValues(alpha: 0.06),
              colour.withValues(alpha: 0),
            ], [
              0,
              ring,
              0.7,
              1
            ]),
            core: circle([
              colour.withValues(alpha: 0.32),
              colour.withValues(alpha: 0),
            ], null),
          )
        : (
            key: key,
            halo: circle([
              for (final a in const [0.34, 0.32, 0.2, 0.09, 0.03, 0.0])
                (window ? _deep(colour) : colour).withValues(alpha: a),
            ], const [
              0,
              0.14,
              0.34,
              0.55,
              0.78,
              1
            ]),
            core: circle([
              ui.Color.lerp(deep, const ui.Color(0xFFFFFFFF), white)!
                  .withValues(alpha: most),
              deep.withValues(alpha: 0.95 * most),
              deep.withValues(alpha: 0.4 * most),
              deep.withValues(alpha: 0),
            ], const [
              0,
              0.3,
              0.62,
              1
            ]),
          );
    _soft = soft;
    return soft;
  }

  void _disposeSoft() {
    _soft?.halo.dispose();
    _soft?.core.dispose();
    _soft = null;
  }

  /// The silhouette widened by the reach, tinted and blurred, twice: a wide soft halo and a
  /// tight bright rim (like the stage's speaker glow).
  void _maskGlow(ui.Canvas canvas, ui.Color colour, double s) {
    final image = mask!;
    final reach = sourceRadius * look.reach;
    void layer(double radius, double alpha, ui.BlendMode mode) {
      final sigma = radius * 0.5 + 0.5;
      canvas.saveLayer(
        box.inflate(radius * 3),
        ui.Paint()
          ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
          ..colorFilter = ui.ColorFilter.mode(
              colour.withValues(alpha: alpha.clamp(0.0, 1.0)),
              ui.BlendMode.srcIn)
          ..blendMode = mode,
      );
      final grown = box.inflate(radius * 0.3);
      canvas.drawImageRect(
          image,
          ui.Offset.zero &
              ui.Size(image.width.toDouble(), image.height.toDouble()),
          grown,
          ui.Paint()..filterQuality = ui.FilterQuality.low);
      canvas.restore();
    }

    if (mirrored) {
      canvas
        ..save()
        ..translate(box.center.dx, 0)
        ..scale(-1, 1)
        ..translate(-box.center.dx, 0);
    }
    if (_adds) {
      // Line art has little ink to grow from: the halo is drawn three times over.
      layer(reach, 0.9 * s, ui.BlendMode.srcOver);
      layer(reach * 0.6, 0.8 * s, ui.BlendMode.srcOver);
      layer(reach * 0.25, 0.8 * s, ui.BlendMode.plus);
    } else {
      layer(reach, 0.95 * s, ui.BlendMode.srcOver);
      layer(reach * 0.5, 0.9 * s, ui.BlendMode.srcOver);
      _litArt(canvas, image, colour, s);
    }
    if (mirrored) canvas.restore();
  }

  /// The cut-out [image] itself over its halo, lit in the glow's [colour], with a small soft core
  /// inside its shape.
  void _litArt(ui.Canvas canvas, ui.Image image, ui.Color colour, double s) {
    final source = ui.Offset.zero &
        ui.Size(image.width.toDouble(), image.height.toDouble());
    final r = math.max(1.0, sourceRadius * 0.9);
    canvas
      ..drawImageRect(
          image,
          source,
          box,
          ui.Paint()
            ..color = ui.Color.fromRGBO(0, 0, 0, s.clamp(0.0, 1.0))
            ..colorFilter = ui.ColorFilter.mode(colour, ui.BlendMode.modulate)
            ..filterQuality = ui.FilterQuality.medium)
      ..saveLayer(box, ui.Paint()..blendMode = ui.BlendMode.screen)
      ..drawCircle(
          box.center,
          r,
          ui.Paint()
            ..shader = ui.Gradient.radial(box.center, r, [
              ui.Color.lerp(colour, const ui.Color(0xFFFFFFFF), 0.5)!
                  .withValues(alpha: (0.75 * s).clamp(0.0, 1.0)),
              colour.withValues(alpha: (0.5 * s).clamp(0.0, 1.0)),
              colour.withValues(alpha: (0.3 * s).clamp(0.0, 1.0)),
            ], const [
              0,
              0.4,
              1
            ]))
      ..drawImageRect(
          image, source, box, ui.Paint()..blendMode = ui.BlendMode.dstIn)
      ..restore();
  }

  /// A star's tight four-pointed sparkle.
  void _sparkle(ui.Canvas canvas, ui.Color colour, double s) {
    final c = box.center;
    final r = outerRadius * 0.9;
    final paint = ui.Paint()
      ..color = const ui.Color(0xFFFFFFFF).withValues(alpha: 0.8 * s)
      ..blendMode = ui.BlendMode.plus;
    for (final (dx, dy) in [(1.0, 0.0), (0.0, 1.0)]) {
      final path = ui.Path()
        ..moveTo(c.dx - dx * r, c.dy - dy * r)
        ..lineTo(c.dx + dy * r * 0.08, c.dy + dx * r * 0.08)
        ..lineTo(c.dx + dx * r, c.dy + dy * r)
        ..lineTo(c.dx - dy * r * 0.08, c.dy - dx * r * 0.08)
        ..close();
      canvas.drawPath(path, paint);
    }
  }
}
