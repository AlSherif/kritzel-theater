// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../domain/light_bow.dart';
import '../domain/stage_detail.dart';

/// A sprite of the weather atlas.
enum WeatherSprite {
  /// A soft streak of light with a bright head (rain, a spark).
  streak,

  /// Soft discs at three focus levels (snow, a glint's point).
  sharpDisc,
  disc,
  softDisc,

  /// A four-point glint.
  glint,

  /// A small hot dot (an ember, a sparkle's point).
  dot,

  /// A bright hail pellet with a highlight.
  pellet,

  /// The four frames of a splash ring.
  splash0,
  splash1,
  splash2,
  splash3,

  /// A very large soft disc (fog).
  fog,
}

/// The weather renderers' sprites (plan weather-renderers, T2): one white image drawn once per
/// stage from pictures before the curtain opens (no first-use stall), coloured per sprite by the
/// atlas draw. A renderer takes its cells from [rectOf] and anchors them at [anchorOf] (a
/// streak's head, a disc's centre). A family's own piece for a kind (plan B "Effect pieces and
/// props") replaces the renderer's cells, not this image.
///
/// It also holds the rainbow's colour ramps ([ramp]: `bowRamp` per variant, level and moon, each
/// 256 × 2 pixels), built with it by [warm].
final class WeatherAtlas {
  WeatherAtlas._(this.image);

  /// The share of the streak's cell width its bright core fills (the line's width at half
  /// its peak: the across profile `exp(−4.5 d²)`), so a streak `w` wide is drawn at
  /// `w ÷ (cell width × streakCore)`.
  static const double streakCore = 0.4;

  /// The streak in four lengths (128, 64, 32 and 16 rows, 8 wide), each with its whole fade: a
  /// renderer cuts the shortest one at least as long as it needs to its head end, so the cut
  /// keeps at least half of its fade and a short streak still starts clear.
  static const List<ui.Rect> streakCells = [
    ui.Rect.fromLTWH(0, 0, 8, 128),
    ui.Rect.fromLTWH(8, 0, 8, 64),
    ui.Rect.fromLTWH(8, 64, 8, 32),
    ui.Rect.fromLTWH(8, 96, 8, 16),
  ];

  /// Draws the sprites (a few milliseconds, once).
  factory WeatherAtlas.build() {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    const white = ui.Color(0xFFFFFFFF);
    ui.Color w(double a) => white.withValues(alpha: a.clamp(0.0, 1.0));

    // The streaks: vertical lines, clear at their tail (top), brightest at their head (bottom).
    for (final s in streakCells) {
      for (var x = 0; x < s.width; x++) {
        final d = (x + 0.5 - s.width / 2).abs() / (s.width / 2);
        final across = math.exp(-d * d * 4.5);
        canvas.drawRect(
            ui.Rect.fromLTWH(s.left + x, s.top, 1, s.height),
            ui.Paint()
              ..shader = ui.Gradient.linear(
                  ui.Offset(0, s.top), ui.Offset(0, s.bottom), [
                w(0),
                w(0.35 * across),
                w(across),
              ], const [
                0,
                0.55,
                1
              ]));
      }
    }
    void disc(WeatherSprite sprite, List<double> stops, List<double> alphas) {
      final r = rects[sprite]!;
      final c = r.center;
      canvas.drawCircle(
          c,
          r.width / 2,
          ui.Paint()
            ..shader = ui.Gradient.radial(
                c, r.width / 2, [for (final a in alphas) w(a)], stops));
    }

    disc(
        WeatherSprite.sharpDisc, const [0, 0.6, 0.85, 1], const [1, 1, 0.5, 0]);
    disc(WeatherSprite.disc, const [0, 0.3, 1], const [1, 0.7, 0]);
    disc(WeatherSprite.softDisc, const [0, 0.55, 1], const [0.8, 0.55, 0]);
    disc(WeatherSprite.dot, const [0, 0.35, 1], const [1, 0.8, 0]);
    disc(WeatherSprite.fog, const [0, 0.5, 1], const [1, 0.55, 0]);
    // The glint: a soft core and four thin rays.
    final g = rects[WeatherSprite.glint]!;
    final gc = g.center;
    canvas.drawCircle(
        gc,
        g.width * 0.22,
        ui.Paint()
          ..shader = ui.Gradient.radial(
              gc, g.width * 0.22, [w(1), w(0.45), w(0)], const [0, 0.3, 1]));
    for (final vertical in [false, true]) {
      final half = g.width / 2;
      final a = vertical ? gc.translate(0, -half) : gc.translate(-half, 0);
      final b = vertical ? gc.translate(0, half) : gc.translate(half, 0);
      canvas.drawLine(
          a,
          b,
          ui.Paint()
            ..strokeWidth = 2
            ..strokeCap = ui.StrokeCap.round
            ..shader = ui.Gradient.linear(
                a, b, [w(0), w(1), w(0)], const [0, 0.5, 1]));
    }
    // The pellet: a bright ball with a highlight and a soft rim.
    final p = rects[WeatherSprite.pellet]!;
    canvas
      ..drawCircle(
          p.center,
          p.width / 2,
          ui.Paint()
            ..shader = ui.Gradient.radial(p.center, p.width / 2,
                [w(0.95), w(0.85), w(0)], const [0, 0.7, 1]))
      ..drawCircle(p.center.translate(-p.width * 0.14, -p.width * 0.14),
          p.width * 0.12, ui.Paint()..color = w(1));
    // The splash ring: a widening, flattening ellipse with two droplets.
    for (var i = 0; i < 4; i++) {
      final r = rects[WeatherSprite.values[WeatherSprite.splash0.index + i]]!;
      final k = (i + 1) / 4;
      final rx = r.width * (0.12 + 0.36 * k), ry = r.height * (0.12 + 0.2 * k);
      final c = ui.Offset(r.center.dx, r.bottom - r.height * 0.3);
      canvas.drawOval(
          ui.Rect.fromCenter(center: c, width: rx * 2, height: ry * 2),
          ui.Paint()
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = w(1 - 0.5 * k));
      final lift = r.height * 0.55 * (k - k * k) * 4;
      for (final side in [-1.0, 1.0]) {
        canvas.drawCircle(c.translate(side * rx * 0.75, -lift), 1.4,
            ui.Paint()..color = w(1 - 0.6 * k));
      }
    }
    final picture = recorder.endRecording();
    try {
      return WeatherAtlas._(
          picture.toImageSync(size.width.toInt(), size.height.toInt()));
    } finally {
      picture.dispose();
    }
  }

  /// The atlas image (white sprites, premultiplied).
  final ui.Image image;

  /// The atlas's size (pixels).
  static const ui.Size size = ui.Size(384, 128);

  /// Each sprite's cell (pixels).
  static final Map<WeatherSprite, ui.Rect> rects = {
    WeatherSprite.streak: const ui.Rect.fromLTWH(0, 0, 8, 128),
    WeatherSprite.sharpDisc: const ui.Rect.fromLTWH(16, 0, 32, 32),
    WeatherSprite.disc: const ui.Rect.fromLTWH(48, 0, 32, 32),
    WeatherSprite.softDisc: const ui.Rect.fromLTWH(80, 0, 32, 32),
    WeatherSprite.glint: const ui.Rect.fromLTWH(112, 0, 64, 64),
    WeatherSprite.dot: const ui.Rect.fromLTWH(176, 0, 16, 16),
    WeatherSprite.pellet: const ui.Rect.fromLTWH(192, 0, 24, 24),
    for (var i = 0; i < 4; i++)
      WeatherSprite.values[WeatherSprite.splash0.index + i]:
          ui.Rect.fromLTWH(16 + i * 48.0, 64, 48, 24),
    WeatherSprite.fog: const ui.Rect.fromLTWH(256, 0, 128, 128),
  };

  /// [sprite]'s cell.
  ui.Rect rectOf(WeatherSprite sprite) => rects[sprite]!;

  /// Where [sprite] is anchored in its cell (pixels from its top left): a streak at its head, a
  /// splash at its ring's centre, every other sprite at its centre.
  static ui.Offset anchorOf(WeatherSprite sprite) {
    final r = rects[sprite]!;
    return switch (sprite) {
      WeatherSprite.streak => ui.Offset(r.width / 2, r.height - 2),
      WeatherSprite.splash0 ||
      WeatherSprite.splash1 ||
      WeatherSprite.splash2 ||
      WeatherSprite.splash3 =>
        ui.Offset(r.width / 2, r.height * 0.7),
      _ => ui.Offset(r.width / 2, r.height / 2),
    };
  }

  final Map<String, ui.Image> _ramps = {};

  /// How much brighter than the bow at strength 1 its ramp image is stored: `LightBow` scales it
  /// down by its vertex colours, which leaves room for the bloom (up to 2×) and the night's
  /// 1.5× without a second ramp.
  static const double rampHeadroom = 2;

  /// The rainbow's colour ramp of [look] at [level] (under a [moon]; with its second bow when
  /// [second]): 256 × 2 pixels, premultiplied, [rampHeadroom] times as strong; built once and
  /// kept.
  ui.Image ramp(BowLook look, StageDetail level,
      {bool moon = false, bool second = true}) {
    final key = '${_lookKey(look)}|${level.name}|$moon|$second';
    return _ramps[key] ??=
        _rampImage(bowRamp(look, level, moon: moon, second: second));
  }

  /// How many rainbow ramps are built and kept (tests: what [warm] built).
  int get rampCount => _ramps.length;

  /// Builds the ramps [looks] can need at every level, so a bow's first use builds nothing.
  void warm(Iterable<BowLook> looks) {
    for (final look in looks) {
      for (final level in StageDetail.values) {
        for (final moon in [false, true]) {
          for (final second in [false, true]) {
            ramp(look, level, moon: moon, second: second);
          }
        }
      }
    }
  }

  static String _lookKey(BowLook l) => [
        l.strength, l.secondary, l.secondaryLean, l.band, l.lift, l.width, //
        l.soft, l.pale,
      ].join(',');

  static ui.Image _rampImage(Float32List texels) {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint()..blendMode = ui.BlendMode.src;
    final n = texels.length ~/ 4;
    for (var i = 0; i < n; i++) {
      final a = (texels[i * 4 + 3] * rampHeadroom).clamp(0.0, 1.0);
      // Premultiplied texels back to a colour with alpha (src keeps it exactly).
      double un(double v) =>
          a <= 1e-6 ? 0 : (v * rampHeadroom / a).clamp(0.0, 1.0);
      paint.color = ui.Color.from(
          alpha: a,
          red: un(texels[i * 4]),
          green: un(texels[i * 4 + 1]),
          blue: un(texels[i * 4 + 2]));
      canvas.drawRect(ui.Rect.fromLTWH(i.toDouble(), 0, 1, 2), paint);
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(n, 2);
    } finally {
      picture.dispose();
    }
  }

  /// Frees the image and the ramps.
  void dispose() {
    image.dispose();
    for (final r in _ramps.values) {
      r.dispose();
    }
    _ramps.clear();
  }
}
