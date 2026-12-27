// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';

/// A shape's silhouette baked once into a small dark, blurred image (plan shadows, Decision 7):
/// a figure's art, a sprite or a paper-cut path, at most [maxSide] pixels on its longer side,
/// with a margin for the blur. Drawing it is one image draw with a matrix and an alpha, so a
/// shadow per figure costs no blurred layer per frame (theater.md, "The speaker's light").
///
/// It owns its image: [dispose] releases it once, a second call does nothing.
final class ShadowSilhouette {
  ShadowSilhouette._(this.image, this.art, this.size);

  /// The longest side of a baked image (pixels).
  static const int maxSide = 256;

  /// The baked image (pixels): the silhouette in black, blurred, on transparent.
  final ui.Image image;

  /// Where the shape lies in [image] (pixels; the rest is the blur's margin).
  final ui.Rect art;

  /// The shape's size as baked (its own units, e.g. the figure's art size in stage units).
  final ui.Size size;

  bool _disposed = false;

  /// Whether [dispose] released the image.
  bool get disposed => _disposed;

  /// How many silhouettes were baked (for tests: a figure bakes once).
  static int baked = 0;

  /// Bakes what [paint] draws into a box of [size] (its own units, from 0,0), blurred by
  /// [blurShare] of its height, at most [side] pixels on its longer side (a lean stage bakes
  /// at half of [maxSide], plan lit-figures-and-shadows).
  static ShadowSilhouette bake(
      ui.Size size, void Function(ui.Canvas canvas) paint,
      {double blurShare = 0.03, int side = maxSide}) {
    final longest = math.max(1.0, math.max(size.width, size.height));
    final k = math.max(8, side) / longest;
    final w = math.max(1.0, size.width * k), h = math.max(1.0, size.height * k);
    final sigma = math.max(0.5, blurShare * h);
    final pad = (sigma * 2.5).ceilToDouble() + 1;
    final width = (w + 2 * pad).ceil(), height = (h + 2 * pad).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.saveLayer(
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint()
          ..imageFilter = ui.ImageFilter.blur(
              sigmaX: sigma, sigmaY: sigma, tileMode: ui.TileMode.decal)
          ..colorFilter = const ui.ColorFilter.mode(
              ui.Color(0xFF000000), ui.BlendMode.srcIn));
    canvas
      ..translate(pad, pad)
      ..scale(k);
    paint(canvas);
    canvas.restore();
    final picture = recorder.endRecording();
    try {
      final image = picture.toImageSync(width, height);
      baked++;
      return ShadowSilhouette._(image, ui.Rect.fromLTWH(pad, pad, w, h), size);
    } finally {
      picture.dispose();
    }
  }

  /// Bakes [art] (a figure's art component, anchored at its centre at 0,0, of [artSize]).
  static ShadowSilhouette ofArt(PositionComponent art, Vector2 artSize,
          {double blurShare = 0.03, int side = maxSide}) =>
      bake(ui.Size(artSize.x, artSize.y), (canvas) {
        canvas.translate(artSize.x / 2, artSize.y / 2);
        art.renderTree(canvas);
      }, blurShare: blurShare, side: side);

  /// Bakes the sprite [image] (its source rect [src], drawn into [size]).
  static ShadowSilhouette ofImage(ui.Image image, ui.Rect src, ui.Size size,
          {double blurShare = 0.03}) =>
      bake(size, (canvas) {
        canvas.drawImageRect(image, src, ui.Offset.zero & size, ui.Paint());
      }, blurShare: blurShare);

  /// Bakes the path [path] (in a box of [size]).
  static ShadowSilhouette ofPath(ui.Path path, ui.Size size,
          {double blurShare = 0.03, int side = maxSide}) =>
      bake(size, (canvas) {
        canvas.drawPath(path, ui.Paint()..color = const ui.Color(0xFF000000));
      }, blurShare: blurShare, side: side);

  /// The silhouette turned around for a tinted draw, baked on the first one: white where the
  /// shape is empty, its alpha falling to `1 − m` where the silhouette's alpha is `m`.
  ui.Image? _light;

  ui.Image get _lightImage {
    final held = _light;
    if (held != null) return held;
    final bounds =
        ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..drawRect(bounds, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
      ..drawImage(
          image, ui.Offset.zero, ui.Paint()..blendMode = ui.BlendMode.dstOut);
    final picture = recorder.endRecording();
    try {
      return _light = picture.toImageSync(image.width, image.height);
    } finally {
      picture.dispose();
    }
  }

  /// The opaque colour `u = 1 − alpha·(1 − tint)` per channel a tinted draw multiplies the
  /// ground by where the silhouette is full; with the turned-around silhouette `1 − m` and a
  /// `dstOver` filter of this colour the factor is `(1 − m) + m·u = 1 − alpha·m·(1 − tint)`,
  /// white where the silhouette is empty. Drawn with [ui.BlendMode.modulate] it multiplies what
  /// lies under it as a multiply blend of [tint] at [alpha] would, but with the fixed-function
  /// blend: a multiply blend reads the destination back, which costs a copy per draw where the
  /// GPU can't fetch the framebuffer.
  ///
  /// A blend filter, not a colour matrix (fix lit-figure-blends): Impeller draws an image with
  /// a matrix colour filter on a fast path that ignores the paint's blend mode, so the
  /// modulate became source-over and the white showed as a rectangle; a Porter-Duff blend
  /// filter (up to `modulate`) keeps the paint's blend mode.
  static ui.Color tintColour(int tint, double alpha) {
    final k = alpha.clamp(0.0, 1.0);
    double keep(int shift) => 1 - k * (1 - ((tint >> shift) & 0xFF) / 255);
    return ui.Color.from(
        alpha: 1, red: keep(16), green: keep(8), blue: keep(0));
  }

  /// Draws the silhouette with the affine map of the shape's normalised box (s, t in 0..1, t
  /// down) onto the canvas: X = a·s + b·t + c, Y = d·s + e·t + f; at [alpha]. Black, or with a
  /// [tint] (opaque ARGB) multiplied into what lies under it (plan lit-figures-and-shadows: a
  /// key's shadow in the ambient's colour).
  void draw(ui.Canvas canvas,
      {required double a,
      required double b,
      required double c,
      required double d,
      required double e,
      required double f,
      required double alpha,
      int? tint,
      ui.Paint? paint}) {
    if (_disposed || alpha <= 0) return;
    // Pixels → the normalised box → the canvas.
    final sx = 1 / art.width, sy = 1 / art.height;
    final m00 = a * sx, m01 = b * sy;
    final m10 = d * sx, m11 = e * sy;
    final tx = c - m00 * art.left - m01 * art.top;
    final ty = f - m10 * art.left - m11 * art.top;
    final matrix = Float64List(16)
      ..[0] = m00
      ..[1] = m10
      ..[4] = m01
      ..[5] = m11
      ..[10] = 1
      ..[12] = tx
      ..[13] = ty
      ..[15] = 1;
    final p = (paint ?? ui.Paint())..filterQuality = ui.FilterQuality.low;
    final ui.Image drawn;
    if (tint == null) {
      p.color = ui.Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0));
      drawn = image;
    } else {
      p
        ..color = const ui.Color(0xFF000000)
        ..colorFilter =
            ui.ColorFilter.mode(tintColour(tint, alpha), ui.BlendMode.dstOver)
        ..blendMode = ui.BlendMode.modulate;
      drawn = _lightImage;
    }
    canvas
      ..save()
      ..transform(matrix)
      ..drawImage(drawn, ui.Offset.zero, p)
      ..restore();
  }

  /// Releases the image (once).
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    image.dispose();
    _light?.dispose();
    _light = null;
  }
}
