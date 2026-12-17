// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:kritzel_theater/app/demo/crayon.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

/// Synthetic children's drawings with known figure masks, for the segmentation tests (see
/// README.md next to this file). Painted with the demo painters (`lib/app/demo/`), so every
/// figure's exact pixels are known: each figure is also painted alone, and its alpha channel is
/// its mask. Seeded: the same case always gives the same sheet.
///
/// Uses `dart:ui`; call it in `setUpAll` or inside `tester.runAsync` in widget tests.

/// One figure on a sheet: its name and its visible pixels (sheet-sized mask; parts hidden
/// behind a figure painted later are not included).
typedef SyntheticFigure = ({String name, Mask mask});

/// A rendered sheet: the drawing as JPEG (quality 90, like a saved drawing) and as lossless
/// PNG, and its figures in painting order.
final class SyntheticSheet {
  SyntheticSheet({
    required this.name,
    required this.width,
    required this.height,
    required this.png,
    required this.jpeg,
    required this.figures,
    this.touchingPairs = const [],
  });

  final String name;
  final int width;
  final int height;
  final Uint8List png;
  final Uint8List jpeg;
  final List<SyntheticFigure> figures;

  /// Indices into [figures] of figures that touch or overlap each other.
  final List<(int, int)> touchingPairs;
}

/// How a figure is painted onto a sheet (made by the sheet builders below).
final class SheetItem {
  SheetItem(this.name, this.paint, {void Function(ui.Canvas canvas)? paintMask})
      : paintMask = paintMask ?? paint;

  final String name;
  final void Function(ui.Canvas canvas) paint;

  /// Paints the figure's silhouette (opaque where it is): the figure itself for filled
  /// figures, the filled outline for outline-only figures.
  final void Function(ui.Canvas canvas) paintMask;
}

const _demoFigures = <String, (DemoPainter, double)>{
  'fox': (paintFox, foxAspectRatio),
  'hedgehog': (paintHedgehog, hedgehogAspectRatio),
  'owl': (paintOwl, owlAspectRatio),
  'tree': (paintTree, treeAspectRatio),
  'oak': (paintOak, oakAspectRatio),
};

/// A demo figure [height] high with its top left at ([x], [y]).
SheetItem _demo(String figure, double x, double y, double height,
    {int seed = 1}) {
  final (painter, aspect) = _demoFigures[figure]!;
  return SheetItem(figure, (canvas) {
    canvas
      ..save()
      ..translate(x, y);
    painter(canvas, ui.Size(aspect * height, height), seed: seed);
    canvas.restore();
  });
}

/// Coloured fill without an outline (scribbled paint), in the shape of [path].
SheetItem _fillOnly(String name, ui.Path path, ui.Color color,
        {int seed = 1}) =>
    SheetItem(name, (canvas) => Crayon(canvas, seed: seed).fill(path, color));

/// A thin pencil outline of [path] with nothing inside: the figure is the outlined area.
SheetItem _pencil(String name, ui.Path path,
    {int seed = 1, double width = 2.6}) {
  const pencil = ui.Color(0xFF7D7D7D);
  void stroke(ui.Canvas canvas) =>
      Crayon(canvas, seed: seed).stroke(path, pencil, width: width);
  return SheetItem(name, stroke, paintMask: (canvas) {
    canvas.drawPath(path, ui.Paint()..color = const ui.Color(0xFF000000));
    stroke(canvas);
  });
}

ui.Path _circle(double x, double y, double r) =>
    ui.Path()..addOval(ui.Rect.fromCircle(center: ui.Offset(x, y), radius: r));

ui.Path _polygon(List<(double, double)> points) =>
    ui.Path()..addPolygon([for (final (x, y) in points) ui.Offset(x, y)], true);

ui.Path _star(double cx, double cy, double outer, double inner) => _polygon([
      for (var i = 0; i < 10; i++)
        (
          cx +
              math.cos(-math.pi / 2 + i * math.pi / 5) *
                  (i.isEven ? outer : inner),
          cy +
              math.sin(-math.pi / 2 + i * math.pi / 5) *
                  (i.isEven ? outer : inner),
        )
    ]);

/// Sheets with well separated figures: filled crayon figures, a figure with holes (the owl's
/// eyes are lighter than the paper), coloured fill without outline and thin pencil outlines.
/// Each sheet is [width] × [height] (default 1400 × 1000).
Future<List<SyntheticSheet>> separateSheets(
    {int width = 1400, int height = 1000}) async {
  final s = width / 1400;
  return [
    await renderSheet('separate-crayon', width, height, [
      _demo('fox', 60 * s, 520 * s, 300 * s),
      _demo('owl', 560 * s, 120 * s, 380 * s),
      _demo('tree', 1000 * s, 420 * s, 520 * s),
    ]),
    await renderSheet('separate-holes', width, height, [
      _demo('owl', 80 * s, 80 * s, 700 * s, seed: 3),
      _demo('hedgehog', 760 * s, 560 * s, 320 * s, seed: 2),
    ]),
    await renderSheet('separate-fill-only', width, height, [
      _fillOnly('sun', _circle(260 * s, 260 * s, 150 * s),
          const ui.Color(0xFFF5C518)),
      _fillOnly(
          'cloud',
          ui.Path.combine(
              ui.PathOperation.union,
              _circle(820 * s, 300 * s, 120 * s),
              _circle(980 * s, 320 * s, 100 * s)),
          const ui.Color(0xFF3F7FD8),
          seed: 2),
      _fillOnly(
          'leaf',
          ui.Path()
            ..addOval(ui.Rect.fromLTWH(450 * s, 620 * s, 420 * s, 220 * s)),
          const ui.Color(0xFF4CAF50),
          seed: 3),
    ]),
    await renderSheet('separate-pencil', width, height, [
      _pencil(
          'house',
          _polygon([
            (120 * s, 820 * s),
            (120 * s, 480 * s),
            (300 * s, 300 * s),
            (480 * s, 480 * s),
            (480 * s, 820 * s),
          ])),
      _pencil('balloon', _circle(760 * s, 360 * s, 170 * s), seed: 2),
      _pencil('star', _star(1140 * s, 560 * s, 200 * s, 90 * s), seed: 3),
    ]),
  ];
}

/// [count] sheets, each with one pair of demo figures standing side by side, the right one
/// pushed over the left one by 5–25 % of the narrower one's width beyond the point where they
/// first touch, plus a separate figure.
Future<List<SyntheticSheet>> touchingSheets(
    {int count = 10, int width = 1400, int height = 1000}) async {
  final names = _demoFigures.keys.toList();
  final sheets = <SyntheticSheet>[];
  for (var i = 0; i < count; i++) {
    final random = math.Random(100 + i);
    final s = width / 1400;
    final a = names[random.nextInt(names.length)];
    var b = names[random.nextInt(names.length)];
    if (b == a) b = names[(names.indexOf(a) + 1) % names.length];
    final heightA = (330 + random.nextInt(140)) * s;
    final heightB = (330 + random.nextInt(140)) * s;
    final overlap = 0.05 + 0.20 * i / math.max(1, count - 1);
    final ground = 900 * s;
    final xA = 80 * s;
    final yA = ground - heightA;
    final yB = ground - heightB + random.nextInt(30) * s;
    // Move b left from the right edge until it touches a, then on by the overlap.
    final extentsA = _rowExtents(
        await _render(
            width, height, _demo(a, xA, yA, heightA, seed: i + 1).paintMask),
        width,
        height);
    final extentsB = _rowExtents(
        await _render(
            width, height, _demo(b, 0, yB, heightB, seed: i + 2).paintMask),
        width,
        height);
    var touchAt = -width;
    for (var y = 0; y < height; y++) {
      if (extentsA.right[y] < 0 || extentsB.left[y] < 0) continue;
      touchAt = math.max(touchAt, extentsA.right[y] - extentsB.left[y] + 1);
    }
    final narrower = math.min(extentsA.width, extentsB.width);
    final xB = touchAt - overlap * narrower;
    final lonely = names[(names.indexOf(a) + 2) % names.length];
    sheets.add(await renderSheet(
      'touching-$i-$a-$b-${(overlap * 100).round()}',
      width,
      height,
      [
        _demo(a, xA, yA, heightA, seed: i + 1),
        _demo(b, xB, yB, heightB, seed: i + 2),
        _demo(lonely, 1050 * s, 120 * s, 260 * s, seed: i + 3),
      ],
      touchingPairs: const [(0, 1)],
    ));
  }
  return sheets;
}

/// Sheets with paper texture, noise and a lighting gradient: a mix of the cases above.
Future<List<SyntheticSheet>> noisySheets(
    {int width = 1400, int height = 1000}) async {
  final s = width / 1400;
  return [
    for (var i = 0; i < 4; i++)
      await renderSheet(
        'noisy-$i',
        width,
        height,
        [
          _demo(['fox', 'hedgehog', 'owl', 'oak'][i], 80 * s, 420 * s, 380 * s,
              seed: i + 5),
          _demo(['tree', 'owl', 'fox', 'hedgehog'][i], 620 * s, 80 * s, 360 * s,
              seed: i + 6),
          _fillOnly('sun', _circle(1260 * s, 170 * s, 90 * s),
              const ui.Color(0xFFF5C518),
              seed: i),
          _pencil('star', _star(1080 * s, 700 * s, 170 * s, 80 * s),
              seed: i + 7),
        ],
        noise: true,
        seed: 40 + i,
      ),
  ];
}

/// A blank sheet of paper (texture, noise and gradient, no figure).
Future<SyntheticSheet> blankSheet({int width = 1400, int height = 1000}) =>
    renderSheet('blank', width, height, const [], noise: true, seed: 7);

/// A sheet with [count] small separate filled squares in a grid (for the candidate cap).
Future<SyntheticSheet> manyFiguresSheet(int count,
    {int width = 1400, int height = 1000}) {
  final columns = math.sqrt(count).ceil();
  final rows = (count / columns).ceil();
  final cellW = width / columns, cellH = height / rows;
  final side = math.min(cellW, cellH) * 0.5;
  return renderSheet('many-$count', width, height, [
    for (var i = 0; i < count; i++)
      SheetItem('square-$i', (canvas) {
        final x = (i % columns + 0.25) * cellW,
            y = (i ~/ columns + 0.25) * cellH;
        Crayon(canvas, seed: i).shape(
            ui.Path()..addRect(ui.Rect.fromLTWH(x, y, side, side)),
            const ui.Color(0xFFE53935),
            const ui.Color(0xFF3A2A1E));
      }),
  ]);
}

/// A large filled figure that runs off three sheet borders (a figure filling the page, to be
/// kept) next to a small separate figure.
Future<SyntheticSheet> pageFillingFigureSheet(
        {int width = 1400, int height = 1000}) =>
    renderSheet('page-filling', width, height, [
      SheetItem('big', (canvas) {
        Crayon(canvas, seed: 3).shape(
            _polygon([
              (-20, height * 0.25),
              (width * 0.45, height * 0.15),
              (width * 0.62, height * 0.5),
              (width * 0.5, height + 20.0),
              (-20, height + 20.0),
            ]),
            const ui.Color(0xFF43A047),
            const ui.Color(0xFF3A2A1E));
      }),
      SheetItem('small', (canvas) {
        Crayon(canvas, seed: 4).shape(_circle(width * 0.82, height * 0.4, 90),
            const ui.Color(0xFFE53935), const ui.Color(0xFF3A2A1E));
      }),
    ]);

/// A dark band along three sheet borders (the table or a drawn frame, to be dropped) around a
/// small figure.
Future<SyntheticSheet> borderFrameSheet(
        {int width = 1400, int height = 1000}) =>
    renderSheet('border-frame', width, height, [
      SheetItem('frame', (canvas) {
        final band = width * 0.025;
        final paint = ui.Paint()..color = const ui.Color(0xFF4E3B2A);
        canvas
          ..drawRect(ui.Rect.fromLTWH(0, 0, band, height.toDouble()), paint)
          ..drawRect(ui.Rect.fromLTWH(0, 0, width.toDouble(), band), paint)
          ..drawRect(ui.Rect.fromLTWH(width - band, 0, band, height.toDouble()),
              paint);
      }),
      SheetItem('small', (canvas) {
        Crayon(canvas, seed: 5).shape(_circle(width * 0.5, height * 0.55, 110),
            const ui.Color(0xFF1E88E5), const ui.Color(0xFF3A2A1E));
      }),
    ]);

/// Paints [items] in order on paper ([width] × [height]) and works out each one's visible mask.
/// [noise] adds a stronger paper grain, speckle noise and a lighting gradient; without it the
/// paper has its usual faint grain, and with [texture] false it is plain.
Future<SyntheticSheet> renderSheet(
  String name,
  int width,
  int height,
  List<SheetItem> items, {
  List<(int, int)> touchingPairs = const [],
  bool noise = false,
  bool texture = true,
  int seed = 1,
}) async {
  final size = ui.Size(width.toDouble(), height.toDouble());
  final sheetPng = await _render(width, height, (canvas) {
    if (texture) {
      paintPaper(canvas, size, seed: seed);
    } else {
      canvas.drawRect(ui.Offset.zero & size, ui.Paint()..color = paperColor);
    }
    for (final item in items) {
      item.paint(canvas);
    }
    if (noise) _paintNoise(canvas, size, seed);
  }, png: true);

  final alphas = [
    for (final item in items) await _render(width, height, item.paintMask)
  ];
  final figures = <SyntheticFigure>[];
  for (var i = 0; i < items.length; i++) {
    final pixels = Uint8List(width * height);
    for (var p = 0; p < pixels.length; p++) {
      if (alphas[i][p * 4 + 3] < _maskAlpha) continue;
      var hidden = false;
      for (var j = i + 1; j < items.length && !hidden; j++) {
        hidden = alphas[j][p * 4 + 3] >= _maskAlpha;
      }
      if (!hidden) pixels[p] = 255;
    }
    figures.add((name: items[i].name, mask: Mask(width, height, pixels)));
  }

  final (_, jpeg) = cv.imencode('.jpg', cv.imdecode(sheetPng, cv.IMREAD_COLOR),
      params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, 90]));
  return SyntheticSheet(
    name: name,
    width: width,
    height: height,
    png: sheetPng,
    jpeg: jpeg,
    figures: figures,
    touchingPairs: touchingPairs,
  );
}

/// Alpha from which a pixel belongs to a figure: includes the crayon's lighter passes (45 %).
const _maskAlpha = 64;

/// Per row, the leftmost and rightmost pixel with at least [_maskAlpha] (-1 for an empty row),
/// and the width between the overall leftmost and rightmost pixel.
({List<int> left, List<int> right, int width}) _rowExtents(
    Uint8List rgba, int width, int height) {
  final left = List.filled(height, -1), right = List.filled(height, -1);
  var minX = width, maxX = -1;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (rgba[(y * width + x) * 4 + 3] < _maskAlpha) continue;
      if (left[y] < 0) left[y] = x;
      right[y] = x;
    }
    if (left[y] >= 0) {
      minX = math.min(minX, left[y]);
      maxX = math.max(maxX, right[y]);
    }
  }
  return (left: left, right: right, width: math.max(0, maxX - minX + 1));
}

/// Grain, speckles and a light falling off towards the bottom right.
void _paintNoise(ui.Canvas canvas, ui.Size size, int seed) {
  final random = math.Random(seed);
  final count = (size.width * size.height / 60).round();
  for (final color in const [ui.Color(0x22000000), ui.Color(0x30FFFFFF)]) {
    canvas.drawPoints(
        ui.PointMode.points,
        [
          for (var i = 0; i < count ~/ 2; i++)
            ui.Offset(random.nextDouble() * size.width,
                random.nextDouble() * size.height),
        ],
        ui.Paint()
          ..color = color
          ..strokeWidth = 1.2);
  }
  canvas.drawRect(
      ui.Offset.zero & size,
      ui.Paint()
        ..shader = ui.Gradient.linear(
            ui.Offset.zero,
            ui.Offset(size.width, size.height),
            const [ui.Color(0x00000000), ui.Color(0x38000000)]));
}

/// Renders [paint] at [width] × [height]: raw RGBA bytes, or PNG with [png].
Future<Uint8List> _render(
    int width, int height, void Function(ui.Canvas canvas) paint,
    {bool png = false}) async {
  final recorder = ui.PictureRecorder();
  paint(ui.Canvas(
      recorder, ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble())));
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(width, height);
    try {
      final data = await image.toByteData(
          format: png ? ui.ImageByteFormat.png : ui.ImageByteFormat.rawRgba);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

/// Intersection over union of [candidate] (placed at its box) and a sheet-sized [truth] mask.
double iou(Candidate candidate, Mask truth) {
  final box = candidate.box;
  var intersection = 0;
  for (var y = 0; y < box.height; y++) {
    for (var x = 0; x < box.width; x++) {
      if (candidate.mask.pixels[y * box.width + x] != 0 &&
          truth.isSet(box.x + x, box.y + y)) {
        intersection++;
      }
    }
  }
  final union = candidate.mask.area + truth.area - intersection;
  return union == 0 ? 0 : intersection / union;
}

/// The best IoU of [truth] with any of [candidates] (0 without candidates).
double bestIou(List<Candidate> candidates, Mask truth) =>
    candidates.fold(0.0, (best, c) => math.max(best, iou(c, truth)));

/// A hole-filling case (background-plates, T4): a BGR image [width] × [height] without the
/// figure ([truth]), and the figure's mask (255 = hole, before the remover's dilation).
typedef FillCase = ({
  String name,
  int width,
  int height,
  Uint8List truth,
  Uint8List hole,
});

/// The paper colour of the fill cases (BGR).
const fillPaper = (232, 242, 248);

/// The three synthetic hole-filling cases, seeded: a hole across the boundary of a blue sky and
/// green grass (the horizon at half height), a hole inside vertical hatching (period
/// [fillHatchPeriod]) and a hole on plain paper with noise. Each hole is a disc of radius 40
/// in the middle of a 480 × 360 image; pure Dart, no `dart:ui`.
List<FillCase> fillCases() {
  const width = 480, height = 360;
  final random = math.Random(7);
  int noise() => random.nextInt(9) - 4;
  int clamp(int v) => v.clamp(0, 255);
  Uint8List paint((int, int, int) Function(int x, int y) colour) {
    final bgr = Uint8List(width * height * 3);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final (b, g, r) = colour(x, y);
        final i = 3 * (y * width + x);
        bgr[i] = clamp(b + noise());
        bgr[i + 1] = clamp(g + noise());
        bgr[i + 2] = clamp(r + noise());
      }
    }
    return bgr;
  }

  final hole = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final dx = x - width / 2, dy = y - height / 2;
      if (dx * dx + dy * dy <= 40 * 40) hole[y * width + x] = 255;
    }
  }
  return [
    (
      name: 'synthetic-colour-boundary',
      width: width,
      height: height,
      truth: paint((x, y) => y < height ~/ 2 ? (220, 170, 90) : (60, 170, 70)),
      hole: hole,
    ),
    (
      name: 'synthetic-hatching',
      width: width,
      height: height,
      truth: paint((x, y) => x % fillHatchPeriod < fillHatchPeriod ~/ 3
          ? (60, 60, 200)
          : fillPaper),
      hole: hole,
    ),
    (
      name: 'synthetic-plain-paper',
      width: width,
      height: height,
      truth: paint((x, y) => fillPaper),
      hole: hole,
    ),
  ];
}

/// The stripe period of the hatching case, in pixels.
const fillHatchPeriod = 12;
