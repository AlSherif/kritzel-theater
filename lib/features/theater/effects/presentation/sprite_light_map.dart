// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/figure_light.dart';

/// A figure's light map (plan lit-figures-and-shadows, Decision 1; ADR-0036 option 3): baked
/// once per sprite into a small image whose channels are weights, R lit from the left, G lit
/// from the right, B lit from above, A the sprite's alpha (premultiplied, as every image). A
/// weight is the edge (the alpha minus the alpha shifted [FigureLightTuning.edgeWidth] stage
/// units away from that side, × [FigureLightTuning.edge]) plus, with [halves], the half ramp (a
/// linear ramp across the sprite's box toward that side, × [FigureLightTuning.litHalf]).
///
/// Drawing a lit figure is the sprite, then [draw]: the map with `BlendMode.plus` through a
/// colour matrix whose rows weigh the channels by the key's arc ([lightMapWeights]) in the
/// key's colour (the lit edge and the lit half), and with [halves] the map again with
/// `BlendMode.srcOver` through a matrix that turns the lit side's ramp around into black at
/// [FigureLightTuning.farHalf] × strength (the far half). No layer and no shader per figure:
/// the moving sun changes two matrices.
///
/// It owns its image: [dispose] releases it once, a second call does nothing.
final class SpriteLightMap {
  SpriteLightMap._(this.image, this.halves);

  /// The longest side of a baked map (pixels).
  static const int maxSide = 512;

  /// The baked map (pixels).
  final ui.Image image;

  /// Whether it carries the half ramps (full detail) or only the edges (lean).
  final bool halves;

  bool _disposed = false;

  /// Whether [dispose] released the image.
  bool get disposed => _disposed;

  /// How many maps were baked (for tests: a figure bakes once per level).
  static int baked = 0;

  /// Bakes the map of [art] (a figure's art component, anchored at its centre at 0,0, of
  /// [artSize] stage units) at [scale] of its sprite's resolution (its art size for art without
  /// a sprite), at most [maxSide] pixels on the longer side; with the half ramps for [halves].
  static SpriteLightMap bake(PositionComponent art, Vector2 artSize,
      {required double scale, required bool halves}) {
    final source = switch (art) {
      SpriteComponent(:final sprite?) => sprite.srcSize,
      _ => artSize,
    };
    final longest = math.max(1.0, math.max(source.x, source.y));
    final px = math.min(maxSide.toDouble(), longest * scale) / longest;
    final width = math.max(1, (source.x * px).round());
    final height = math.max(1, (source.y * px).round());
    // Map pixels per stage unit, and the edge's width in map pixels.
    final k = width / math.max(1.0, artSize.x);
    final shift = math.max(1.0, FigureLightTuning.edgeWidth * k);
    final bounds = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());

    void drawArt(ui.Canvas canvas, {double dx = 0, double dy = 0}) {
      canvas
        ..save()
        ..translate(dx, dy)
        ..scale(k, height / math.max(1.0, artSize.y))
        ..translate(artSize.x / 2, artSize.y / 2);
      art.renderTree(canvas);
      canvas.restore();
    }

    // Each channel is a layer whose alpha is its weight, added into an opaque black map
    // through a matrix that routes the alpha into the channel; the art's alpha then masks the
    // whole map.
    const channels = [
      (row: 0, dx: 1.0, dy: 0.0, from: ui.Offset(0, 0), to: ui.Offset(1, 0)),
      (row: 1, dx: -1.0, dy: 0.0, from: ui.Offset(1, 0), to: ui.Offset(0, 0)),
      (row: 2, dx: 0.0, dy: 1.0, from: ui.Offset(0, 0), to: ui.Offset(0, 1)),
    ];
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas
      ..saveLayer(bounds, ui.Paint())
      ..drawRect(bounds, ui.Paint()..color = const ui.Color(0xFF000000));
    for (final c in channels) {
      canvas.saveLayer(
          bounds,
          ui.Paint()
            ..blendMode = ui.BlendMode.plus
            ..colorFilter = ui.ColorFilter.matrix(<double>[
              for (var row = 0; row < 3; row++) ...[
                0, 0, 0, 0, row == c.row ? 255 : 0, //
              ],
              0, 0, 0, 1, 0, //
            ]));
      // The edge: the art at the edge's share, the art shifted away from the side cut out.
      canvas.saveLayer(
          bounds,
          ui.Paint()
            ..color = ui.Color.fromRGBO(0, 0, 0, FigureLightTuning.edge));
      drawArt(canvas);
      canvas.saveLayer(bounds, ui.Paint()..blendMode = ui.BlendMode.dstOut);
      drawArt(canvas, dx: c.dx * shift, dy: c.dy * shift);
      canvas
        ..restore()
        ..restore();
      if (halves) {
        canvas.drawRect(
            bounds,
            ui.Paint()
              ..blendMode = ui.BlendMode.plus
              ..shader = ui.Gradient.linear(
                  ui.Offset(c.from.dx * width, c.from.dy * height),
                  ui.Offset(c.to.dx * width, c.to.dy * height), [
                ui.Color.fromRGBO(0, 0, 0, FigureLightTuning.litHalf),
                const ui.Color(0x00000000),
              ]));
      }
      canvas.restore();
    }
    canvas.saveLayer(bounds, ui.Paint()..blendMode = ui.BlendMode.dstIn);
    drawArt(canvas);
    canvas
      ..restore()
      ..restore();
    final picture = recorder.endRecording();
    try {
      final image = picture.toImageSync(width, height);
      baked++;
      return SpriteLightMap._(image, halves);
    } finally {
      picture.dispose();
    }
  }

  /// The colour matrix of the lit pass for [light] (a sprite drawn [mirrored]): the channels
  /// weighed by the key's arc, in the key's colour, times its strength; the alpha kept.
  static List<double> litMatrix(FigureLight light, {bool mirrored = false}) {
    final w = lightMapWeights(light.arc, mirrored: mirrored);
    final c = ui.Color(light.colour);
    List<double> row(double channel) {
      final f = channel * light.strength;
      return [f * w.left, f * w.right, f * w.above, 0, 0];
    }

    return [...row(c.r), ...row(c.g), ...row(c.b), 0, 0, 0, 1, 0];
  }

  /// The colour matrix of the far half's pass for [light] (a sprite drawn [mirrored]), or null
  /// for a key overhead: black whose alpha is the lit side's ramp turned around (1 − the lit
  /// channel ÷ [FigureLightTuning.litHalf], inside the sprite), times
  /// [FigureLightTuning.farHalf] × strength × how far to the side the key stands. The lit edge
  /// itself stays undarkened (the matrix's result clamps at 0 there).
  static List<double>? farMatrix(FigureLight light, {bool mirrored = false}) {
    final cosine = math.cos(light.arc * math.pi / 180);
    final k = FigureLightTuning.farHalf * light.strength * cosine.abs();
    if (k <= 0.001) return null;
    // The lit side's channel: left for a key from the left, swapped for a mirrored sprite.
    final litLeft = (cosine >= 0) != mirrored;
    final per = -k / FigureLightTuning.litHalf;
    return [
      0, 0, 0, 0, 0, //
      0, 0, 0, 0, 0, //
      0, 0, 0, 0, 0, //
      litLeft ? per : 0, litLeft ? 0 : per, 0, k, 0, //
    ];
  }

  /// Draws the map over [dst] (where the sprite is drawn) for [light]: the lit pass, and with
  /// [halves] and [farHalf] the far half.
  void draw(ui.Canvas canvas, ui.Rect dst, FigureLight light,
      {bool mirrored = false, bool farHalf = true}) {
    if (_disposed || light.strength <= 0) return;
    final src =
        ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    canvas.drawImageRect(
        image,
        src,
        dst,
        ui.Paint()
          ..filterQuality = ui.FilterQuality.low
          ..blendMode = ui.BlendMode.plus
          ..colorFilter =
              ui.ColorFilter.matrix(litMatrix(light, mirrored: mirrored)));
    if (!halves || !farHalf) return;
    final far = farMatrix(light, mirrored: mirrored);
    if (far == null) return;
    canvas.drawImageRect(
        image,
        src,
        dst,
        ui.Paint()
          ..filterQuality = ui.FilterQuality.low
          ..colorFilter = ui.ColorFilter.matrix(far));
  }

  /// Releases the image (once).
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    image.dispose();
  }
}
