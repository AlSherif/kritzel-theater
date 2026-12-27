// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/figure_light.dart';

/// A figure's light map (plan lit-figures-and-shadows, Decision 1; ADR-0036 option 3): baked
/// once per sprite into a small image of three grey tiles side by side, each a weight map:
/// tile [left] lit from the left, [right] lit from the right, [above] lit from above, its grey
/// the weight and its alpha the sprite's alpha (premultiplied, as every image), with a
/// transparent [gap] between the tiles. A weight is the edge (the alpha minus the alpha shifted
/// [FigureLightTuning.edgeWidth] stage units away from that side, × [FigureLightTuning.edge])
/// plus, with [halves], the half ramp (a linear ramp across the sprite's box toward that side,
/// × [FigureLightTuning.litHalf]).
///
/// Drawing a lit figure is the sprite, then [draw]: each tile the key's arc weighs
/// ([lightMapWeights]) with `BlendMode.plus` through a `modulate` colour filter in the key's
/// colour times that weight ([litPasses]: the lit edge and the lit half), and with [halves] the
/// lit side's tile again with `BlendMode.srcOver` through a matrix that turns its ramp around
/// into black at [FigureLightTuning.farHalf] × strength ([farPass]: the far half). No layer
/// and no shader per figure: the moving sun changes two colours and a matrix.
///
/// Why grey tiles and blend filters (fix lit-figure-blends): Impeller draws an image with a
/// matrix colour filter on a fast path that ignores the paint's blend mode (its
/// `ColorFilterAtlasContents` takes the pipeline options from the pass alone, so every such
/// draw is source-over), while an image with a Porter-Duff blend filter (up to `modulate`)
/// keeps it. A matrix filter is therefore only drawn with source-over here, and the key's
/// colour reaches the map through `ColorFilter.mode(…, modulate)`, which can't move one
/// channel into another, hence one grey tile per side.
///
/// It owns its image: [dispose] releases it once, a second call does nothing.
final class SpriteLightMap {
  SpriteLightMap._(this.image, this.halves, this.tileWidth, this.tileHeight);

  /// The longest side of a baked tile (pixels).
  static const int maxSide = 512;

  /// The tiles: lit from the left, from the right, from above.
  static const int left = 0, right = 1, above = 2;

  /// The transparent pixels between two tiles (no bleeding when sampled smoothly).
  static const int gap = 2;

  /// The baked map (pixels): three tiles of [tileWidth] × [tileHeight], [gap] apart.
  final ui.Image image;

  /// Whether it carries the half ramps (full detail) or only the edges (lean).
  final bool halves;

  /// One tile's size (pixels).
  final int tileWidth, tileHeight;

  bool _disposed = false;

  /// Whether [dispose] released the image.
  bool get disposed => _disposed;

  /// How many maps were baked (for tests: a figure bakes once per level).
  static int baked = 0;

  /// Where tile [index] ([left], [right], [above]) lies in [image].
  ui.Rect tile(int index) => ui.Rect.fromLTWH(
      (index * (tileWidth + gap)).toDouble(),
      0,
      tileWidth.toDouble(),
      tileHeight.toDouble());

  /// Bakes the map of [art] (a figure's art component, anchored at its centre at 0,0, of
  /// [artSize] stage units) at [scale] of its sprite's resolution (its art size for art without
  /// a sprite), at most [maxSide] pixels on a tile's longer side; with the half ramps for
  /// [halves].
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

    // Each tile: its weight as white at that alpha (the edge, then the ramp added), black
    // filled in under it, then masked by the art's alpha. Plain blends only (no colour matrix
    // with a blend mode, see the class comment).
    const tiles = [
      (dx: 1.0, dy: 0.0, from: ui.Offset(0, 0), to: ui.Offset(1, 0)),
      (dx: -1.0, dy: 0.0, from: ui.Offset(1, 0), to: ui.Offset(0, 0)),
      (dx: 0.0, dy: 1.0, from: ui.Offset(0, 0), to: ui.Offset(0, 1)),
    ];
    const white = ui.Color(0xFFFFFFFF);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    for (var i = 0; i < tiles.length; i++) {
      final t = tiles[i];
      canvas
        ..save()
        ..translate((i * (width + gap)).toDouble(), 0)
        ..clipRect(bounds);
      // The edge: the art in white at the edge's share, the art shifted away from the side cut
      // out.
      canvas.saveLayer(
          bounds,
          ui.Paint()
            ..color = ui.Color.fromRGBO(0, 0, 0, FigureLightTuning.edge)
            ..colorFilter =
                const ui.ColorFilter.mode(white, ui.BlendMode.srcIn));
      drawArt(canvas);
      canvas.saveLayer(bounds, ui.Paint()..blendMode = ui.BlendMode.dstOut);
      drawArt(canvas, dx: t.dx * shift, dy: t.dy * shift);
      canvas
        ..restore()
        ..restore();
      if (halves) {
        canvas.drawRect(
            bounds,
            ui.Paint()
              ..blendMode = ui.BlendMode.plus
              ..shader = ui.Gradient.linear(
                  ui.Offset(t.from.dx * width, t.from.dy * height),
                  ui.Offset(t.to.dx * width, t.to.dy * height), [
                ui.Color.fromRGBO(255, 255, 255, FigureLightTuning.litHalf),
                const ui.Color(0x00FFFFFF),
              ]));
      }
      canvas
        ..drawRect(
            bounds,
            ui.Paint()
              ..color = const ui.Color(0xFF000000)
              ..blendMode = ui.BlendMode.dstOver)
        ..saveLayer(bounds, ui.Paint()..blendMode = ui.BlendMode.dstIn);
      drawArt(canvas);
      canvas
        ..restore()
        ..restore();
    }
    final picture = recorder.endRecording();
    try {
      final image = picture.toImageSync(3 * width + 2 * gap, height);
      baked++;
      return SpriteLightMap._(image, halves, width, height);
    } finally {
      picture.dispose();
    }
  }

  /// The lit passes for [light] (a sprite drawn [mirrored]): per tile the key's arc weighs,
  /// the colour a `modulate` filter multiplies that tile by: the key's colour × the tile's
  /// weight × the key's strength, premultiplied by the smallest alpha that holds it (so the
  /// pass adds as little alpha as it can). Tiles that add nothing are left out.
  static List<({int tile, ui.Color colour})> litPasses(FigureLight light,
      {bool mirrored = false}) {
    final w = lightMapWeights(light.arc, mirrored: mirrored);
    final c = ui.Color(light.colour);
    return [
      for (final (tile, weight) in [
        (left, w.left),
        (right, w.right),
        (above, w.above),
      ])
        if (_litColour(c, weight * light.strength) case final colour?)
          (tile: tile, colour: colour),
    ];
  }

  static ui.Color? _litColour(ui.Color key, double f) {
    final r = key.r * f, g = key.g * f, b = key.b * f;
    final a = math.max(r, math.max(g, b));
    if (a <= 0.5 / 255) return null;
    return ui.Color.from(alpha: a, red: r / a, green: g / a, blue: b / a);
  }

  /// The far half's pass for [light] (a sprite drawn [mirrored]), or null for a key overhead:
  /// the lit side's tile through a matrix giving black whose alpha is its ramp turned around
  /// (1 − the weight ÷ [FigureLightTuning.litHalf], inside the sprite), times
  /// [FigureLightTuning.farHalf] × strength × how far to the side the key stands. The lit edge
  /// itself stays undarkened (the matrix's result clamps at 0 there). Drawn with source-over.
  static ({int tile, List<double> matrix})? farPass(FigureLight light,
      {bool mirrored = false}) {
    final cosine = math.cos(light.arc * math.pi / 180);
    final k = FigureLightTuning.farHalf * light.strength * cosine.abs();
    if (k <= 0.001) return null;
    // The lit side: left for a key from the left, swapped for a mirrored sprite.
    final litLeft = (cosine >= 0) != mirrored;
    final per = -k / FigureLightTuning.litHalf;
    return (
      tile: litLeft ? left : right,
      matrix: <double>[
        0, 0, 0, 0, 0, //
        0, 0, 0, 0, 0, //
        0, 0, 0, 0, 0, //
        per, 0, 0, k, 0, //
      ],
    );
  }

  /// Draws the map over [dst] (where the sprite is drawn) for [light]: the lit passes, and
  /// with [halves] and [farHalf] the far half.
  void draw(ui.Canvas canvas, ui.Rect dst, FigureLight light,
      {bool mirrored = false, bool farHalf = true}) {
    if (_disposed || light.strength <= 0) return;
    for (final (:tile, :colour) in litPasses(light, mirrored: mirrored)) {
      canvas.drawImageRect(
          image,
          this.tile(tile),
          dst,
          ui.Paint()
            ..filterQuality = ui.FilterQuality.low
            ..blendMode = ui.BlendMode.plus
            ..colorFilter = ui.ColorFilter.mode(colour, ui.BlendMode.modulate));
    }
    if (!halves || !farHalf) return;
    final far = farPass(light, mirrored: mirrored);
    if (far == null) return;
    canvas.drawImageRect(
        image,
        tile(far.tile),
        dst,
        ui.Paint()
          ..filterQuality = ui.FilterQuality.low
          ..colorFilter = ui.ColorFilter.matrix(far.matrix));
  }

  /// Releases the image (once).
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    image.dispose();
  }
}
