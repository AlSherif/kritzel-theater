// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/mask.dart';
import '../domain/mask_ops.dart';
import '../domain/review.dart';
import 'review_controller.dart';

/// Kid-friendly outline colours; figure keys cycle through them.
const reviewPalette = [
  Color(0xFFE6194B), // red
  Color(0xFF3CB44B), // green
  Color(0xFF4363D8), // blue
  Color(0xFFF58231), // orange
  Color(0xFF911EB4), // purple
  Color(0xFF00A3A3), // teal
  Color(0xFFF032E6), // pink
  Color(0xFF9A6324), // brown
  Color(0xFF808000), // olive
  Color(0xFF000075), // navy
];

Color reviewColorOf(int key) => reviewPalette[key % reviewPalette.length];

/// Largest zoom.
const reviewMaxZoom = 8.0;

/// The drawing with the figures' outlines (selected ones filled half-transparent), zoomable to
/// [reviewMaxZoom]; taps select with the select tool, one-finger strokes use the other tools,
/// two fingers always zoom and pan. All coordinates go to the controller in working pixels.
class ReviewCanvas extends StatefulWidget {
  const ReviewCanvas({super.key, required this.controller});

  final ReviewController controller;

  @override
  State<ReviewCanvas> createState() => _ReviewCanvasState();
}

/// Radius of a seed dot of "tap figures", in logical pixels.
const _seedRadius = 14.0;

class _ReviewCanvasState extends State<ReviewCanvas> {
  final _transform = TransformationController();
  final _stroke = ValueNotifier<List<MaskPoint>>(const []);
  final Set<int> _pointers = {};
  int? _drawingPointer;
  double _fit = 1;

  @override
  void dispose() {
    _transform.dispose();
    _stroke.dispose();
    super.dispose();
  }

  double get _zoom => _transform.value.getMaxScaleOnAxis();

  MaskPoint _toImage(Offset local) => (x: local.dx / _fit, y: local.dy / _fit);

  // The Listener stays mounted for every tool, so the set of fingers on the canvas is always
  // right; a stroke counts only for the drawing tool it started with.
  ReviewTool? _strokeTool;

  void _down(PointerDownEvent event) {
    _pointers.add(event.pointer);
    final tool = widget.controller.tool;
    if (_pointers.length == 1 && !tool.takesTaps) {
      _drawingPointer = event.pointer;
      _strokeTool = tool;
      _stroke.value = [_toImage(event.localPosition)];
    } else {
      // A second finger: zooming, not drawing.
      _endStroke();
    }
  }

  void _endStroke() {
    _drawingPointer = null;
    _strokeTool = null;
    _stroke.value = const [];
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _drawingPointer) return;
    _stroke.value = [..._stroke.value, _toImage(event.localPosition)];
  }

  void _up(PointerUpEvent event) {
    _pointers.remove(event.pointer);
    if (event.pointer != _drawingPointer) return;
    final points = _stroke.value;
    final sameTool = _strokeTool == widget.controller.tool;
    _endStroke();
    if (!sameTool) return;
    widget.controller.stroke(points, pixelsPerScreenPoint: 1 / (_fit * _zoom));
  }

  void _cancel(PointerCancelEvent event) {
    _pointers.remove(event.pointer);
    if (event.pointer == _drawingPointer) _endStroke();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final image = controller.image!;
    final session = controller.session!;
    final bytes = controller.drawingBytes!;
    final tool = controller.tool;
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      _fit = math.min(constraints.maxWidth / image.width,
          constraints.maxHeight / image.height);
      final size = Size(image.width * _fit, image.height * _fit);
      final drawing = Stack(
        children: [
          Positioned.fill(
            child: Image.memory(
              bytes,
              key: const ValueKey('reviewDrawing'),
              fit: BoxFit.fill,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: Colors.white),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _FiguresPainter(
                references: controller.references,
                figures: session.figures,
                selected: session.selected,
                fit: _fit,
                transform: _transform,
                stroke: _stroke,
                tool: tool,
                brushRadius: controller.brushSize.screenRadius,
              ),
            ),
          ),
          for (final figure in session.figures)
            if (figure.fromSplit)
              if (figure.mask.bounds case final box?)
                Positioned(
                  left: math.min(
                      size.width - 28, (box.x + box.width) * _fit - 14),
                  top: math.max(0, box.y * _fit - 14),
                  child: Tooltip(
                    message: l10n.reviewSplitBadge,
                    child: CircleAvatar(
                      key: ValueKey('splitBadge-${figure.key}'),
                      radius: 14,
                      backgroundColor: reviewColorOf(figure.key),
                      child: const Icon(Icons.content_cut,
                          size: 16, color: Colors.white),
                    ),
                  ),
                ),
          // "Cut more": the existing figures, dimmed and numbered (never part of the session).
          for (final (i, reference) in controller.references.indexed)
            if (reference.mask.bounds case final box?)
              Positioned(
                left: math.max(0, box.x * _fit - 12),
                top: math.max(0, box.y * _fit - 12),
                child: IgnorePointer(
                  child: CircleAvatar(
                    key: ValueKey('reference-$i'),
                    radius: 12,
                    backgroundColor: Colors.black45,
                    child: Text('${i + 1}',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
          // "Tap figures": numbered dots; a tap on a dot removes it (ReviewController.tapAt).
          for (final (i, seed) in controller.seeds.indexed)
            Positioned(
              left: seed.x * _fit - _seedRadius,
              top: seed.y * _fit - _seedRadius,
              child: IgnorePointer(
                child: CircleAvatar(
                  key: ValueKey('seed-$i'),
                  radius: _seedRadius,
                  backgroundColor: reviewColorOf(i),
                  child: Text('${i + 1}',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
        ],
      );
      final Widget input = Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _cancel,
        child: tool.takesTaps
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final p = _toImage(details.localPosition);
                  controller.tapAt(p.x, p.y,
                      // The dots are drawn on the canvas, so they grow with the zoom.
                      seedHitRadius: _seedRadius / _fit);
                },
                child: drawing,
              )
            : drawing,
      );
      return ClipRect(
        child: InteractiveViewer(
          transformationController: _transform,
          maxScale: reviewMaxZoom,
          panEnabled: tool.takesTaps,
          child: Center(
            child: SizedBox(
              key: const ValueKey('reviewCanvas'),
              width: size.width,
              height: size.height,
              child: input,
            ),
          ),
        ),
      );
    });
  }
}

/// A figure's outline (its edge pixels' centres) and fill (its pixel runs), cached per mask.
final class _Shape {
  _Shape(Mask mask)
      : edge = _edgePoints(mask),
        fill = _fillPath(mask);

  final Float32List edge;
  final ui.Path fill;

  static final _cache = Expando<_Shape>();

  static _Shape of(Mask mask) => _cache[mask] ??= _Shape(mask);

  static Float32List _edgePoints(Mask mask) {
    final points = <double>[];
    final w = mask.width, h = mask.height;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (!mask.isSet(x, y)) continue;
        if (!mask.isSet(x - 1, y) ||
            !mask.isSet(x + 1, y) ||
            !mask.isSet(x, y - 1) ||
            !mask.isSet(x, y + 1)) {
          points
            ..add(x + 0.5)
            ..add(y + 0.5);
        }
      }
    }
    return Float32List.fromList(points);
  }

  static ui.Path _fillPath(Mask mask) {
    final path = ui.Path();
    final w = mask.width;
    for (var y = 0; y < mask.height; y++) {
      var x = 0;
      while (x < w) {
        while (x < w && mask.pixels[y * w + x] == 0) {
          x++;
        }
        final start = x;
        while (x < w && mask.pixels[y * w + x] != 0) {
          x++;
        }
        if (x > start) {
          path.addRect(Rect.fromLTRB(
              start.toDouble(), y.toDouble(), x.toDouble(), y + 1.0));
        }
      }
    }
    return path;
  }
}

class _FiguresPainter extends CustomPainter {
  _FiguresPainter({
    required this.references,
    required this.figures,
    required this.selected,
    required this.fit,
    required this.transform,
    required this.stroke,
    required this.tool,
    required this.brushRadius,
  }) : super(repaint: Listenable.merge([transform, stroke]));

  final List<ReviewFigure> references;
  final List<ReviewFigure> figures;
  final Set<int> selected;
  final double fit;
  final TransformationController transform;
  final ValueNotifier<List<MaskPoint>> stroke;
  final ReviewTool tool;
  final double brushRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final zoom = transform.value.getMaxScaleOnAxis();
    // One working pixel is fit × zoom screen points; outlines stay about 3 points wide.
    final perPoint = 1 / (fit * zoom);
    canvas.save();
    canvas.scale(fit);
    for (final reference in references) {
      final shape = _Shape.of(reference.mask);
      canvas.drawPath(shape.fill, Paint()..color = Colors.black12);
      canvas.drawRawPoints(
        ui.PointMode.points,
        shape.edge,
        Paint()
          ..color = Colors.black38
          ..strokeWidth = math.max(1, 2 * perPoint)
          ..strokeCap = StrokeCap.square,
      );
    }
    for (final figure in figures) {
      final shape = _Shape.of(figure.mask);
      final color = reviewColorOf(figure.key);
      if (selected.contains(figure.key)) {
        canvas.drawPath(
            shape.fill, Paint()..color = color.withValues(alpha: 0.45));
      }
      canvas.drawRawPoints(
        ui.PointMode.points,
        shape.edge,
        Paint()
          ..color = color
          ..strokeWidth = math.max(1, 3 * perPoint)
          ..strokeCap = StrokeCap.square,
      );
    }
    final points = stroke.value;
    if (points.isNotEmpty && tool != ReviewTool.select) {
      final path = ui.Path()..moveTo(points.first.x, points.first.y);
      for (final p in points.skip(1)) {
        path.lineTo(p.x, p.y);
      }
      if (tool.isLasso) path.close();
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (tool.isBrush) {
        paint
          ..strokeWidth = 2 * brushRadius * perPoint
          ..color = (tool == ReviewTool.brushAdd ? Colors.green : Colors.red)
              .withValues(alpha: 0.4);
      } else {
        paint
          ..strokeWidth = 3 * perPoint
          ..color = tool == ReviewTool.cut ? Colors.red : Colors.black87;
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FiguresPainter old) =>
      old.references != references ||
      old.figures != figures ||
      !setEquals(old.selected, selected) ||
      old.fit != fit ||
      old.tool != tool ||
      old.brushRadius != brushRadius;
}
