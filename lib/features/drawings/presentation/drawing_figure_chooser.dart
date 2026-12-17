// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/ids.dart';
import '../domain/mask.dart';
import '../domain/review_ports.dart';
import 'drawings_providers.dart';
import 'review_providers.dart';
import 'mask_shape.dart';
import 'review_canvas.dart' show reviewColorOf;

/// Outlines are computed from masks scaled down to at most this long side (the chooser shows a
/// drawing at screen size, not at its full resolution).
const _outlineLongSide = 256;

/// The smallest tap target of a figure, in logical pixels (a tiny cut-out stays tappable).
const _minTarget = 32.0;

/// A drawing contained and centred in its box with its [figures]' outlines (from their masks;
/// their boxes until a mask is read, or if it can't be), numbered 1.. in list order and
/// tappable: a tap calls [onToggle] with the figure's id. The [marked] figures are drawn hatched.
/// Smaller figures lie on top, so a small one on a big one stays tappable.
///
/// Generic: it knows nothing about what marking means (stage sets use it to choose the parts
/// taken out of a background plate, ADR-0015).
class DrawingFigureChooser extends ConsumerStatefulWidget {
  const DrawingFigureChooser({
    super.key,
    required this.drawing,
    required this.figures,
    required this.marked,
    required this.onToggle,
  });

  /// The drawing shown; [figures] are cut out of it.
  final Drawing drawing;
  final List<Figure> figures;
  final Set<FigureId> marked;
  final ValueChanged<FigureId> onToggle;

  @override
  ConsumerState<DrawingFigureChooser> createState() =>
      _DrawingFigureChooserState();
}

/// A figure's outline as read from its mask: the shape in the (scaled) mask's pixels.
typedef _Outline = ({MaskShape shape, int width, int height});

class _DrawingFigureChooserState extends ConsumerState<DrawingFigureChooser> {
  late Future<Uint8List?> _image =
      ref.read(drawingLibraryProvider).drawingBytes(widget.drawing.id);
  final _outlines = <FigureId, _Outline>{};
  final _requested = <FigureId>{};

  @override
  void initState() {
    super.initState();
    _readMasks();
  }

  @override
  void didUpdateWidget(DrawingFigureChooser old) {
    super.didUpdateWidget(old);
    if (old.drawing.id != widget.drawing.id) {
      _image = ref.read(drawingLibraryProvider).drawingBytes(widget.drawing.id);
      _outlines.clear();
      _requested.clear();
    }
    if (!listEquals(old.figures, widget.figures)) _readMasks();
  }

  /// Reads the masks of the figures not read yet.
  void _readMasks() {
    final library = ref.read(drawingLibraryProvider);
    final cutter = ref.read(figureCutterProvider);
    for (final figure in widget.figures) {
      if (!_requested.add(figure.id)) continue;
      unawaited(_readMask(library, cutter, figure.id));
    }
  }

  Future<void> _readMask(
      DrawingLibrary library, FigureCutter cutter, FigureId id) async {
    try {
      final png = await library.maskBytes(id);
      if (png == null) return;
      final outline = _outlineOf(await cutter.readMask(png));
      if (!mounted) return;
      setState(() => _outlines[id] = outline);
    } catch (_) {
      // An unreadable mask: the figure keeps its box as outline.
    }
  }

  static _Outline _outlineOf(Mask mask) {
    final scale =
        math.min(1.0, _outlineLongSide / math.max(mask.width, mask.height));
    final scaled = scale < 1
        ? mask.scaled(math.max(1, (mask.width * scale).round()),
            math.max(1, (mask.height * scale).round()))
        : mask;
    return (
      shape: MaskShape.of(scaled),
      width: scaled.width,
      height: scaled.height
    );
  }

  @override
  Widget build(BuildContext context) {
    final drawing = widget.drawing;
    final figures = widget.figures;
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth, h = constraints.maxHeight;
      final fit = math.min(w / drawing.widthPx, h / drawing.heightPx);
      final left = (w - drawing.widthPx * fit) / 2;
      final top = (h - drawing.heightPx * fit) / 2;
      Rect boxOf(Figure f) => Rect.fromLTWH(left + f.box.x * fit,
          top + f.box.y * fit, f.box.width * fit, f.box.height * fit);
      final numbers = {for (final (i, f) in figures.indexed) f.id: i + 1};
      // Larger boxes first, so a small figure on a big one stays tappable.
      final byArea = [...figures]..sort((a, b) =>
          (b.box.width * b.box.height).compareTo(a.box.width * a.box.height));
      return Stack(key: const ValueKey('figureChooser'), children: [
        Positioned(
          left: left,
          top: top,
          width: drawing.widthPx * fit,
          height: drawing.heightPx * fit,
          child: ColoredBox(
            color: const Color(0xFFFAF6EC),
            child: FutureBuilder<Uint8List?>(
              future: _image,
              builder: (context, snapshot) {
                final bytes = snapshot.hasError ? null : snapshot.data;
                if (bytes == null) return const SizedBox.expand();
                return Image.memory(bytes,
                    key: const ValueKey('figureChooserImage'),
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => const SizedBox.expand());
              },
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              key: const ValueKey('figureChooserOutlines'),
              painter: _OutlinesPainter(
                boxes: [for (final f in figures) boxOf(f)],
                outlines: [for (final f in figures) _outlines[f.id]],
                marked: [for (final f in figures) widget.marked.contains(f.id)],
              ),
            ),
          ),
        ),
        for (final figure in byArea)
          _target(figure, boxOf(figure), numbers[figure.id]!, w, h),
      ]);
    });
  }

  Widget _target(Figure figure, Rect box, int number, double w, double h) {
    final marked = widget.marked.contains(figure.id);
    final target = Rect.fromCenter(
        center: box.center,
        width: math.max(_minTarget, box.width),
        height: math.max(_minTarget, box.height));
    final colors = Theme.of(context).colorScheme;
    return Positioned.fromRect(
      key: ValueKey('chooserFigure-${figure.id.value}'),
      rect: target,
      child: Semantics(
        button: true,
        selected: marked,
        label: [number, figure.name].nonNulls.join(' '),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onToggle(figure.id),
          child: Align(
            alignment: Alignment.topLeft,
            // A small badge in the corner: no `alignment` on the Container, which would make
            // it fill the whole part and hide the drawing.
            child: Container(
              key: ValueKey('chooserNumber-${figure.id.value}'),
              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: marked
                    ? _OutlinesPainter.markedColor
                    : reviewColorOf(number - 1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.surface, width: 1.5),
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  '$number',
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Every figure's outline (its mask's edge, or its box) in its number's colour; a marked one
/// near-black ([markedColor]), hatched and lightly filled.
class _OutlinesPainter extends CustomPainter {
  _OutlinesPainter(
      {required this.boxes, required this.outlines, required this.marked});

  final List<Rect> boxes;
  final List<_Outline?> outlines;
  final List<bool> marked;

  /// A taken-out part: near-black, a colour the review palette doesn't use (its first colour is
  /// red, so a red mark looked like part 1).
  static const markedColor = Color(0xFF212121);

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < boxes.length; i++) {
      final box = boxes[i];
      final outline = outlines[i];
      final color = marked[i] ? markedColor : reviewColorOf(i);
      if (outline == null) {
        _paintBox(canvas, box, color, marked[i]);
      } else {
        _paintShape(canvas, box, outline, color, marked[i]);
      }
    }
  }

  void _paintBox(Canvas canvas, Rect box, Color color, bool marked) {
    final rrect = RRect.fromRectAndRadius(box, const Radius.circular(6));
    if (marked) {
      canvas.save();
      canvas.clipRRect(rrect);
      _hatch(canvas, box);
      canvas.restore();
    }
    canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = marked ? 3 : 2
          ..color = color);
  }

  void _paintShape(
      Canvas canvas, Rect box, _Outline outline, Color color, bool marked) {
    final sx = box.width / outline.width, sy = box.height / outline.height;
    if (sx <= 0 || sy <= 0) return;
    if (marked) {
      canvas.save();
      canvas.translate(box.left, box.top);
      canvas.scale(sx, sy);
      canvas.clipPath(outline.shape.fill);
      canvas.scale(1 / sx, 1 / sy);
      _hatch(canvas, Offset.zero & box.size);
      canvas.restore();
    }
    canvas.save();
    canvas.translate(box.left, box.top);
    canvas.scale(sx, sy);
    canvas.drawRawPoints(
      ui.PointMode.points,
      outline.shape.edge,
      Paint()
        ..color = color
        ..strokeWidth = math.max(1, 3 / math.min(sx, sy))
        ..strokeCap = StrokeCap.square,
    );
    canvas.restore();
  }

  /// A light fill with red diagonal lines over [rect] (clipped by the caller).
  static void _hatch(Canvas canvas, Rect rect) {
    canvas.drawRect(rect, Paint()..color = const Color(0x55FFFFFF));
    final hatch = Paint()
      ..strokeWidth = 2
      ..color = const Color(0xAAC62828);
    for (var d = -rect.height; d < rect.width; d += 10) {
      canvas.drawLine(Offset(rect.left + d, rect.bottom),
          Offset(rect.left + d + rect.height, rect.top), hatch);
    }
  }

  @override
  bool shouldRepaint(_OutlinesPainter old) =>
      !listEquals(old.boxes, boxes) ||
      !listEquals(old.outlines, outlines) ||
      !listEquals(old.marked, marked);
}
