// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';

/// A figure's soft glow along its contour in the dark, baked once (plan
/// light-sources-and-shapes, pitch black; Decision 12): the figure's mask in white at a quarter
/// of its size (an eighth at the lean and minimal levels), blurred by a sigma of
/// `glowWidth` × the stage height with a margin of three sigma, then thinned inside the figure
/// (the mask again with [ui.BlendMode.dstOut] at 0.8). What is left is a band strongest just
/// outside the contour, fading outward and lying only faintly on the figure: a dark shape with
/// a lit edge, no stroked line. Drawing it is one image draw ([draw]): no layer, no shader.
///
/// It owns its image: [dispose] releases it once, a second call does nothing.
final class ContourGlow {
  ContourGlow._(this.image, this.art);

  /// The baked image (pixels): the band in white on transparent.
  final ui.Image image;

  /// Where the figure lies in [image] (pixels; the rest is the blur's margin).
  final ui.Rect art;

  bool _disposed = false;

  /// Whether [dispose] released the image.
  bool get disposed => _disposed;

  /// How many glows were baked (tests: a figure bakes once per scale).
  static int baked = 0;

  /// The bake's scale at the full level, and at the lean and minimal ones.
  static const double fullScale = 0.25, leanScale = 0.125;

  /// Bakes what [paint] draws into a box of [size] (stage units, from 0,0) at [scale], blurred
  /// by [sigma] stage units.
  static ContourGlow bake(ui.Size size, void Function(ui.Canvas canvas) paint,
      {required double sigma, double scale = fullScale}) {
    final k = scale;
    final w = math.max(1.0, size.width * k), h = math.max(1.0, size.height * k);
    final s = math.max(0.5, sigma * k);
    final pad = (s * 3).ceilToDouble() + 1;
    final width = (w + 2 * pad).ceil(), height = (h + 2 * pad).ceil();
    final bounds = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    void mask() {
      canvas.save();
      canvas
        ..translate(pad, pad)
        ..scale(k);
      paint(canvas);
      canvas.restore();
    }

    // The blurred white mask.
    canvas.saveLayer(
        bounds,
        ui.Paint()
          ..imageFilter = ui.ImageFilter.blur(
              sigmaX: s, sigmaY: s, tileMode: ui.TileMode.decal)
          ..colorFilter = const ui.ColorFilter.mode(
              ui.Color(0xFFFFFFFF), ui.BlendMode.srcIn));
    mask();
    canvas.restore();
    // Thinned inside the figure.
    canvas.saveLayer(
        bounds,
        ui.Paint()
          ..blendMode = ui.BlendMode.dstOut
          ..colorFilter = const ui.ColorFilter.mode(
              ui.Color(0xCC000000), ui.BlendMode.srcIn));
    mask();
    canvas.restore();
    final picture = recorder.endRecording();
    try {
      final image = picture.toImageSync(width, height);
      baked++;
      return ContourGlow._(image, ui.Rect.fromLTWH(pad, pad, w, h));
    } finally {
      picture.dispose();
    }
  }

  /// Bakes [art] (a figure's art component, anchored at its centre at 0,0, of [artSize]).
  static ContourGlow ofArt(PositionComponent art, Vector2 artSize,
          {required double sigma, double scale = fullScale}) =>
      bake(ui.Size(artSize.x, artSize.y), (canvas) {
        canvas.translate(artSize.x / 2, artSize.y / 2);
        art.renderTree(canvas);
      }, sigma: sigma, scale: scale);

  /// Draws the glow over the figure in [colour] at [strength] (the blurred mask is one half at
  /// the contour: alpha 2 × strength), added to what lies under it. The figure's art lies on the
  /// stage as an affine map of its local box: its top left corner at [origin], its top edge
  /// along [xAxis] and its left edge along [yAxis] (stage units), so a turned, tilted or
  /// mirrored figure keeps its glow on its contour (code review).
  void draw(ui.Canvas canvas,
      {required ui.Offset origin,
      required ui.Offset xAxis,
      required ui.Offset yAxis,
      required int colour,
      required double strength}) {
    if (_disposed || strength <= 0) return;
    final c = ui.Color(colour);
    final paint = ui.Paint()
      ..blendMode = ui.BlendMode.plus
      ..filterQuality = ui.FilterQuality.low
      ..colorFilter = ui.ColorFilter.mode(
          c.withValues(alpha: math.min(1.0, 2 * strength)), ui.BlendMode.srcIn);
    final src =
        ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    // In the art's pixels: the art's box is the unit square, the margin around it.
    final dst = ui.Rect.fromLTWH(-art.left / art.width, -art.top / art.height,
        image.width / art.width, image.height / art.height);
    canvas
      ..save()
      ..transform(Float64List.fromList([
        xAxis.dx, xAxis.dy, 0, 0, //
        yAxis.dx, yAxis.dy, 0, 0, //
        0, 0, 1, 0, //
        origin.dx, origin.dy, 0, 1,
      ]))
      ..drawImageRect(image, src, dst, paint)
      ..restore();
  }

  /// Releases the image (once).
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    image.dispose();
  }
}
