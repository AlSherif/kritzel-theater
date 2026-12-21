// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:kritzel_theater/core/crayon.dart';

import '../domain/effect_look.dart';
import '../domain/effect_palette.dart';

/// The cut-outs the paper effects are made of, drawn in code (no images in the repo); [heart]
/// and [spark] came with the looks spike's toolkit (plan looks-spike, item 8).
enum PaperShape {
  star,
  drop,
  flake,
  leaf,
  scrap,
  cloud,
  dash,
  dot,
  heart,
  spark
}

/// An atlas image of cut-outs: every shape in every palette colour in a few hand-drawn variants,
/// one square cell each, so a whole particle field draws in one `drawRawAtlas` call.
///
/// [EffectStyle.paper]: a crayon-scribbled fill with a darker crayon edge and a soft drop shadow,
/// like a paper cut-out lying on the stage. [EffectStyle.crayon]: crayon strokes only (outlines,
/// dashes, asterisks). The owner disposes [image].
final class PaperAtlas {
  PaperAtlas._(
      this.image, this._cells, this.cellSize, this._variants, this._colours);

  /// Builds the atlas of [shapes] × [palette] × [variants] at [cellSize] pixels per cell.
  factory PaperAtlas.build({
    required List<PaperShape> shapes,
    required List<int> palette,
    EffectStyle style = EffectStyle.paper,
    int variants = 3,
    double cellSize = 64,
    int seed = 0,
  }) {
    final colours = palette.isEmpty ? FallbackColours.sparkle : palette;
    final count = shapes.length * colours.length * variants;
    final columns = math.max(1, math.sqrt(count).ceil());
    final rows = (count / columns).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final cells = <PaperShape, List<ui.Rect>>{};
    var i = 0;
    for (final shape in shapes) {
      final list = cells[shape] = [];
      for (final colour in colours) {
        for (var v = 0; v < variants; v++) {
          final cell = ui.Rect.fromLTWH((i % columns) * cellSize,
              (i ~/ columns) * cellSize, cellSize, cellSize);
          list.add(cell);
          canvas
            ..save()
            ..translate(cell.left, cell.top);
          _paint(canvas, shape, ui.Color(colour), style, cellSize,
              math.Random(seed * 7919 + i));
          canvas.restore();
          i++;
        }
      }
    }
    final picture = recorder.endRecording();
    try {
      final image = picture.toImageSync(
          (columns * cellSize).ceil(), (rows * cellSize).ceil());
      return PaperAtlas._(image, cells, cellSize, variants, colours.length);
    } finally {
      picture.dispose();
    }
  }

  /// An atlas of a sprite (plan looks-spike, item 8: "use a figure of the background or other
  /// figure as sprite for an effect"): [source] (pixels) of [image] (a figure's cut-out or the
  /// backdrop), fitted into a square cell, once in its own colours and once washed toward each
  /// of [tints] (up to five); it answers [cell] for every one of [shapes]. [image] stays the
  /// caller's.
  factory PaperAtlas.sprite({
    required ui.Image image,
    required ui.Rect source,
    required List<PaperShape> shapes,
    List<int> tints = const [],
    double cellSize = 96,
  }) {
    final colours = [null, ...tints.take(5)];
    final columns = math.max(1, math.sqrt(colours.length).ceil());
    final rows = (colours.length / columns).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final list = <ui.Rect>[];
    final fit = math.min(cellSize / source.width, cellSize / source.height);
    final w = source.width * fit, h = source.height * fit;
    for (final (i, tint) in colours.indexed) {
      final cell = ui.Rect.fromLTWH((i % columns) * cellSize,
          (i ~/ columns) * cellSize, cellSize, cellSize);
      list.add(cell);
      final dst = ui.Rect.fromLTWH(
          cell.left + (cellSize - w) / 2, cell.top + (cellSize - h) / 2, w, h);
      final paint = ui.Paint()..filterQuality = ui.FilterQuality.medium;
      if (tint != null) {
        // Toward the tint, keeping the sprite's light and dark (half way).
        paint.colorFilter = ui.ColorFilter.mode(
            ui.Color(tint).withValues(alpha: 0.5), ui.BlendMode.srcATop);
      }
      canvas.drawImageRect(image, source, dst, paint);
    }
    final picture = recorder.endRecording();
    try {
      final atlas = picture.toImageSync(
          (columns * cellSize).ceil(), (rows * cellSize).ceil());
      return PaperAtlas._(atlas, {for (final s in shapes) s: list}, cellSize, 1,
          colours.length);
    } finally {
      picture.dispose();
    }
  }

  final ui.Image image;
  final Map<PaperShape, List<ui.Rect>> _cells;
  final double cellSize;
  final int _variants;
  final int _colours;

  /// The shapes in this atlas.
  Iterable<PaperShape> get shapes => _cells.keys;

  /// The cell of [shape] in palette colour [colour] (index, wraps) and [variant] (wraps).
  ui.Rect cell(PaperShape shape, int colour, int variant) =>
      _cells[shape]![(colour % _colours) * _variants + variant % _variants];

  /// How many colours and variants each shape has.
  int get colours => _colours;
  int get variants => _variants;

  void dispose() => image.dispose();
}

/// [color] darkened by [amount] (0..1), for a crayon edge or a shadow.
ui.Color darker(ui.Color color, double amount) =>
    ui.Color.lerp(color, const ui.Color(0xFF2A1E16), amount)!;

void _paint(ui.Canvas canvas, PaperShape shape, ui.Color colour,
    EffectStyle style, double size, math.Random random) {
  // Design box 64 × 64 (Crayon's wobble is tuned for strokes of about 2 units).
  final scale = size / 64;
  canvas.scale(scale);
  final path = shapePath(shape, random);
  final crayon = Crayon(canvas, seed: random.nextInt(1 << 30));
  final edge = darker(colour, 0.4);
  switch (style) {
    case EffectStyle.paper:
      if (shape == PaperShape.dash) {
        crayon.stroke(path, colour, width: 3.2);
        return;
      }
      // The shadow of the cut-out on the stage, then the paper, then its crayon edge.
      canvas.drawPath(
          path.shift(const ui.Offset(1.6, 2.2)),
          ui.Paint()
            ..color = const ui.Color(0x33000000)
            ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 1.2));
      crayon.shape(path, colour, edge, outlineWidth: 1.8);
      if (shape == PaperShape.leaf) {
        crayon.line(const [ui.Offset(18, 46), ui.Offset(46, 18)], edge,
            width: 1.4);
      }
    case EffectStyle.crayon:
      switch (shape) {
        case PaperShape.flake:
          // An asterisk of three crossing strokes with little branches.
          for (var arm = 0; arm < 3; arm++) {
            final a = arm * math.pi / 3 + random.nextDouble() * 0.2;
            final d = ui.Offset(math.cos(a), math.sin(a)) * 22;
            crayon.line([
              const ui.Offset(32, 32) - d,
              const ui.Offset(32, 32) + d
            ], colour, width: 3);
          }
        case PaperShape.dot || PaperShape.dash:
          crayon.stroke(path, colour, width: 3.6);
        case PaperShape.cloud:
          crayon.fill(path, colour.withValues(alpha: 0.55), spacing: 3.2);
          crayon.stroke(path, edge, width: 2.4);
        default:
          crayon.stroke(path, colour, width: 3.4);
          crayon.stroke(path, edge, width: 1.2);
      }
  }
}

/// The outline of [shape] in a 64 × 64 box, jittered by [random] (a hand-cut look).
ui.Path shapePath(PaperShape shape, math.Random random) {
  double j(double amount) => (random.nextDouble() * 2 - 1) * amount;
  const c = ui.Offset(32, 32);
  ui.Path polygon(int points, double outer, double inner, double turn) {
    final path = ui.Path();
    for (var i = 0; i < points * 2; i++) {
      final r = (i.isEven ? outer : inner) * (1 + j(0.1));
      final a = turn + i * math.pi / points;
      final p = c + ui.Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  switch (shape) {
    case PaperShape.star:
      return polygon(5, 27, 12, -math.pi / 2 + j(0.2));
    case PaperShape.flake:
      return polygon(6, 26, 11, j(0.3));
    case PaperShape.drop:
      return ui.Path()
        ..moveTo(32 + j(1.5), 6)
        ..cubicTo(40 + j(2), 22, 48 + j(2), 34, 46, 44)
        ..arcToPoint(const ui.Offset(18, 44),
            radius: const ui.Radius.circular(14.5))
        ..cubicTo(16 + j(2), 34, 24 + j(2), 22, 32 + j(1.5), 6)
        ..close();
    case PaperShape.leaf:
      return ui.Path()
        ..moveTo(12 + j(2), 52 + j(2))
        ..quadraticBezierTo(14 + j(3), 14 + j(3), 52 + j(2), 12 + j(2))
        ..quadraticBezierTo(50 + j(3), 50 + j(3), 12 + j(2), 52 + j(2))
        ..close();
    case PaperShape.scrap:
      return ui.Path()
        ..addPolygon([
          ui.Offset(14 + j(5), 18 + j(5)),
          ui.Offset(50 + j(5), 14 + j(5)),
          ui.Offset(48 + j(5), 46 + j(5)),
          ui.Offset(18 + j(5), 50 + j(5)),
        ], true);
    case PaperShape.cloud:
      // Overlapping round puffs on a flat-ish bottom.
      final puffs = [
        for (final (x, y, r) in [
          (18.0, 38.0, 12.0),
          (30.0, 28.0, 15.0),
          (44.0, 30.0, 13.0),
          (52.0, 40.0, 9.0),
          (34.0, 42.0, 12.0),
        ])
          ui.Path()
            ..addOval(ui.Rect.fromCircle(
                center: ui.Offset(x + j(1.5), y + j(1.5)), radius: r + j(1.5))),
      ];
      return puffs
          .reduce((a, b) => ui.Path.combine(ui.PathOperation.union, a, b));
    case PaperShape.dash:
      return ui.Path()
        ..moveTo(32 + j(1), 8)
        ..lineTo(32 + j(1.5), 56);
    case PaperShape.dot:
      return ui.Path()
        ..addOval(ui.Rect.fromCircle(center: c, radius: 9 + j(1.5)));
    case PaperShape.heart:
      return ui.Path()
        ..moveTo(32 + j(1), 54 + j(1.5))
        ..cubicTo(8 + j(2), 38 + j(2), 8 + j(2), 12 + j(2), 22 + j(1), 12)
        ..cubicTo(28, 12, 32, 18, 32 + j(1), 22)
        ..cubicTo(32, 18, 36, 12, 42 + j(1), 12)
        ..cubicTo(56 + j(2), 12 + j(2), 56 + j(2), 38 + j(2), 32 + j(1), 54)
        ..close();
    case PaperShape.spark:
      // A thin four-pointed glint.
      return polygon(4, 28, 6, j(0.15));
  }
}
