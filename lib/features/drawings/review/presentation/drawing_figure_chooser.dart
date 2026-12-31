// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';
import '../domain/mask.dart';
import '../domain/review_ports.dart';
import 'review_providers.dart';
import 'mask_shape.dart';

/// Outlines are computed from masks scaled down to at most this long side (the chooser shows a
/// drawing at screen size, not at its full resolution).
const _outlineLongSide = 256;

/// The smallest tap target of a figure, in logical pixels (a tiny cut-out stays tappable).
const _minTarget = 32.0;

/// The side of a number badge's place, in logical pixels at component scale 1.
const _badgeSide = 24.0;

/// A drawing contained and centred in its box, on the neutral mat, with its [figures]'
/// outlines (from their masks; their boxes until a mask is read, or if it can't be), numbered
/// 1.. in list order and tappable: a tap calls [onToggle] with the figure's id. The [marked]
/// figures are drawn hatched in the second overlay colour. Smaller figures lie on top, so a
/// small one on a big one stays tappable.
///
/// A figure's number badge is anchored inside its own outline, at the point deepest inside
/// the figure, so it never sits on a neighbour (usability U33). A figure too small to hold
/// the badge gets it beside itself, clear of the other figures where there is room, with a
/// lead line from the figure to its number. The badges take no taps: the tap goes to the
/// figure below.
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

/// Where a figure's number goes: the badge's middle, and the point in the figure a lead line
/// starts from (null: the badge lies inside the figure).
typedef _BadgePlace = ({Offset at, Offset? lead});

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

  /// Where the badges of [figures] go (in list order), given their [boxes] on screen and a
  /// badge of [side] points. A badge that doesn't fit into its figure is put beside it: the
  /// first of eight places around the figure that is on screen, on no other figure's box and
  /// on no badge placed before; without such a place, the first that is on screen.
  List<_BadgePlace> _placeBadges(
      List<Figure> figures, List<Rect> boxes, double side, Size area) {
    final placed = <Rect>[];
    final places = <_BadgePlace>[];
    for (final (i, figure) in figures.indexed) {
      final box = boxes[i];
      final outline = _outlines[figure.id];
      final Offset inside;
      final double room;
      if (outline == null) {
        inside = box.center;
        room = math.min(box.width, box.height) / 2;
      } else {
        final sx = box.width / outline.width, sy = box.height / outline.height;
        final deepest = outline.shape.innermost;
        inside = box.topLeft + Offset(deepest.at.dx * sx, deepest.at.dy * sy);
        room = deepest.room * math.min(sx, sy);
      }
      if (room >= side / 2) {
        places.add((at: inside, lead: null));
        placed.add(Rect.fromCenter(center: inside, width: side, height: side));
        continue;
      }
      final reach = math.max(box.width, box.height) / 2 + side / 2 + 6;
      Rect? free, onScreen;
      for (var step = 0; step < 8 && free == null; step++) {
        // from the top left, clockwise
        final angle = -3 * math.pi / 4 + step * math.pi / 4;
        final rect = Rect.fromCenter(
            center:
                box.center + Offset(math.cos(angle), math.sin(angle)) * reach,
            width: side,
            height: side);
        if (rect.left < 0 ||
            rect.top < 0 ||
            rect.right > area.width ||
            rect.bottom > area.height) {
          continue;
        }
        onScreen ??= rect;
        final clear = !placed.any(rect.overlaps) &&
            !boxes.indexed.any((b) => b.$1 != i && b.$2.overlaps(rect));
        if (clear) free = rect;
      }
      final rect = free ??
          onScreen ??
          Rect.fromCenter(center: inside, width: side, height: side);
      places.add((at: rect.center, lead: inside));
      placed.add(rect);
    }
    return places;
  }

  @override
  Widget build(BuildContext context) {
    final drawing = widget.drawing;
    final figures = widget.figures;
    final overlay = overlayColoursOf(context);
    final side = _badgeSide * componentScaleOf(context);
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth, h = constraints.maxHeight;
      final fit = math.min(w / drawing.widthPx, h / drawing.heightPx);
      final left = (w - drawing.widthPx * fit) / 2;
      final top = (h - drawing.heightPx * fit) / 2;
      Rect boxOf(Figure f) => Rect.fromLTWH(left + f.box.x * fit,
          top + f.box.y * fit, f.box.width * fit, f.box.height * fit);
      final boxes = [for (final f in figures) boxOf(f)];
      final badges = _placeBadges(figures, boxes, side, Size(w, h));
      // Larger boxes first, so a small figure on a big one stays tappable.
      final byArea = [...figures.indexed]..sort((a, b) =>
          (b.$2.box.width * b.$2.box.height)
              .compareTo(a.$2.box.width * a.$2.box.height));
      return DrawingMat(
        child: Stack(key: const ValueKey('figureChooser'), children: [
          Positioned(
            left: left,
            top: top,
            width: drawing.widthPx * fit,
            height: drawing.heightPx * fit,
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
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                key: const ValueKey('figureChooserOutlines'),
                painter: _OutlinesPainter(
                  boxes: boxes,
                  outlines: [for (final f in figures) _outlines[f.id]],
                  marked: [
                    for (final f in figures) widget.marked.contains(f.id)
                  ],
                  leads: [
                    for (final badge in badges)
                      badge.lead == null ? null : (badge.lead!, badge.at)
                  ],
                  colour: Color(overlay.first),
                  markedColour: Color(overlay.second),
                ),
              ),
            ),
          ),
          for (final (i, figure) in byArea) _target(figure, boxes[i], i + 1),
          for (final (i, figure) in figures.indexed)
            Positioned(
              key: ValueKey('chooserNumber-${figure.id.value}'),
              left: badges[i].at.dx - side / 2,
              top: badges[i].at.dy - side / 2,
              width: side,
              height: side,
              child: IgnorePointer(
                  child: ExcludeSemantics(
                      child: Center(child: CountBadge(i + 1)))),
            ),
        ]),
      );
    });
  }

  Widget _target(Figure figure, Rect box, int number) {
    final marked = widget.marked.contains(figure.id);
    final target = Rect.fromCenter(
        center: box.center,
        width: math.max(_minTarget, box.width),
        height: math.max(_minTarget, box.height));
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
        ),
      ),
    );
  }
}

/// Every figure's outline (its mask's edge, or its box) in the overlay colour over its
/// under-stroke; a marked one in the second overlay colour, hatched and lightly filled (never
/// told by its colour alone); and the lead lines of the badges that stand beside their figure.
class _OutlinesPainter extends CustomPainter {
  _OutlinesPainter(
      {required this.boxes,
      required this.outlines,
      required this.marked,
      required this.leads,
      required this.colour,
      required this.markedColour});

  final List<Rect> boxes;
  final List<_Outline?> outlines;
  final List<bool> marked;

  /// Per figure: from the figure to its badge, or null.
  final List<(Offset, Offset)?> leads;
  final Color colour, markedColour;

  static Color _under(Color c) => Color(OverlayColours.underOf(c.toARGB32()));

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < boxes.length; i++) {
      final box = boxes[i];
      final outline = outlines[i];
      final color = marked[i] ? markedColour : colour;
      if (outline == null) {
        _paintBox(canvas, box, color, marked[i]);
      } else {
        _paintShape(canvas, box, outline, color, marked[i]);
      }
    }
    for (var i = 0; i < leads.length; i++) {
      final lead = leads[i];
      if (lead == null) continue;
      final color = marked[i] ? markedColour : colour;
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas
        ..drawLine(
            lead.$1,
            lead.$2,
            line
              ..color = _under(color)
              ..strokeWidth = 4.4)
        ..drawLine(
            lead.$1,
            lead.$2,
            line
              ..color = color
              ..strokeWidth = 2);
    }
  }

  void _paintBox(Canvas canvas, Rect box, Color color, bool marked) {
    final rrect = RRect.fromRectAndRadius(box, const Radius.circular(6));
    if (marked) {
      canvas.save();
      canvas.clipRRect(rrect);
      _hatch(canvas, box, color);
      canvas.restore();
    }
    final stroke = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawRRect(
          rrect,
          stroke
            ..strokeWidth = (marked ? 3 : 2) + 2.4
            ..color = _under(color))
      ..drawRRect(
          rrect,
          stroke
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
      _hatch(canvas, Offset.zero & box.size, color);
      canvas.restore();
    }
    canvas.save();
    canvas.translate(box.left, box.top);
    canvas.scale(sx, sy);
    final width = math.max(1.0, 3 / math.min(sx, sy));
    canvas
      ..drawRawPoints(
        ui.PointMode.points,
        outline.shape.edge,
        Paint()
          ..color = _under(color)
          ..strokeWidth = width + 2.4 / math.min(sx, sy)
          ..strokeCap = StrokeCap.round,
      )
      ..drawRawPoints(
        ui.PointMode.points,
        outline.shape.edge,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.square,
      );
    canvas.restore();
  }

  /// A light fill with diagonal lines in [color] over [rect] (clipped by the caller).
  static void _hatch(Canvas canvas, Rect rect, Color color) {
    canvas.drawRect(rect, Paint()..color = const Color(0x55FFFFFF));
    final under = Paint()
      ..strokeWidth = 4
      ..color = _under(color).withValues(alpha: 0.6);
    final hatch = Paint()
      ..strokeWidth = 2
      ..color = color;
    for (var d = -rect.height; d < rect.width; d += 10) {
      final from = Offset(rect.left + d, rect.bottom),
          to = Offset(rect.left + d + rect.height, rect.top);
      canvas
        ..drawLine(from, to, under)
        ..drawLine(from, to, hatch);
    }
  }

  @override
  bool shouldRepaint(_OutlinesPainter old) =>
      !listEquals(old.boxes, boxes) ||
      !listEquals(old.outlines, outlines) ||
      !listEquals(old.marked, marked) ||
      !listEquals(old.leads, leads) ||
      old.colour != colour ||
      old.markedColour != markedColour;
}
