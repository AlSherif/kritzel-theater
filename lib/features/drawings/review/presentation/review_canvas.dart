// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data' show Float32List;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart' show DrawingMat, drawingMatColourOf;
import '../domain/mask_ops.dart';
import '../domain/review.dart';
import 'mask_shape.dart';
import 'review_controller.dart';

/// Largest zoom.
const reviewMaxZoom = 8.0;

/// How long one figure's scissors moment takes, how far apart the moments of several figures
/// start, and above how many new figures they are skipped (plan design-scan, Decision 3).
const scissorsMoment = Duration(milliseconds: 600);
const scissorsStagger = Duration(milliseconds: 120);
const scissorsTogether = Duration(milliseconds: 320);
const scissorsMostFigures = 6;

/// The drawing on the neutral mat with the figures' outlines (selected ones filled
/// half-transparent), zoomable to [reviewMaxZoom]; taps select with the select tool,
/// one-finger strokes use the other tools, two fingers always zoom and pan. All coordinates
/// go to the controller in working pixels.
///
/// What lies over the drawing follows the look without touching the drawing (plan
/// design-scan, Decisions 1, 2 and 5): outlines are the masks' own edge pixels in the look's
/// two overlay colours, each over its under-stroke, recorded once into a kept picture, so a
/// frame of a brush stroke replays that picture and paints only the stroke itself; marks (a
/// figure split by the app, one the AI found) are drawn in the look's medium, have no paper
/// piece and take no taps (usability U8); numbers are the look's count badges.
///
/// The scissors moment: a figure that is new in this review (found when the drawing opens,
/// cut, separated or drawn) gets a dashed line running round its outline and then lifts off
/// the paper with the theme's shadow or sticker edge, once, in at most [scissorsMoment];
/// several figures start [scissorsStagger] apart; more than [scissorsMostFigures] at once
/// skip the line and lift together. With reduced motion a new figure is simply there.
class ReviewCanvas extends StatefulWidget {
  const ReviewCanvas({super.key, required this.controller});

  final ReviewController controller;

  @override
  State<ReviewCanvas> createState() => _ReviewCanvasState();
}

/// Radius of a seed dot of "tap figures", in logical pixels.
const _seedRadius = 14.0;

class _ReviewCanvasState extends State<ReviewCanvas>
    with SingleTickerProviderStateMixin {
  final _transform = TransformationController();
  final _stroke = ValueNotifier<List<MaskPoint>>(const []);
  final Set<int> _pointers = {};
  int? _drawingPointer;
  double _fit = 1;

  /// The outlines as a kept picture.
  final _outlines = _OutlineCache();

  /// The scissors moment: its clock, the figures it runs for (in order) and whether they only
  /// lift together.
  late final AnimationController _moment = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _momentKeys = const []);
      }
    });
  List<int> _momentKeys = const [];
  var _together = false;

  /// The figures this review has shown so far; null until the first ones are there.
  Set<int>? _seen;

  @override
  void didUpdateWidget(ReviewCanvas old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      // another drawing: its figures are new
      _seen = null;
      _moment.stop();
      _momentKeys = const [];
    }
  }

  @override
  void dispose() {
    _moment.dispose();
    _outlines.dispose();
    _transform.dispose();
    _stroke.dispose();
    super.dispose();
  }

  /// Starts the scissors moment for the figures that are new since the last build.
  void _watchNewFigures(List<ReviewFigure> figures, {required bool still}) {
    final keys = [for (final f in figures) f.key];
    final seen = _seen;
    final fresh = seen == null
        ? keys
        : [
            for (final k in keys)
              if (!seen.contains(k)) k
          ];
    _seen = {...?seen, ...keys};
    if (fresh.isEmpty) return;
    if (still) {
      _moment.stop();
      _momentKeys = const [];
      return;
    }
    _momentKeys = fresh;
    _together = fresh.length > scissorsMostFigures;
    _moment
      ..duration = _together
          ? scissorsTogether
          : scissorsMoment + scissorsStagger * (fresh.length - 1)
      ..forward(from: 0);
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
    final look = KritzelThemeScope.of(context);
    final overlay = OverlayColours.of(look.preset);
    _watchNewFigures(session.figures, still: lookIsStill(context));
    return LayoutBuilder(builder: (context, constraints) {
      _fit = math.min(constraints.maxWidth / image.width,
          constraints.maxHeight / image.height);
      final size = Size(image.width * _fit, image.height * _fit);
      final mark = 28.0 * math.min(componentScaleOf(context), 1.4);
      final drawing = Stack(
        children: [
          Positioned.fill(
            child: Image.memory(
              bytes,
              key: const ValueKey('reviewDrawing'),
              fit: BoxFit.fill,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) =>
                  ColoredBox(color: drawingMatColourOf(context)),
            ),
          ),
          // Its own layer: a frame of a brush stroke paints this layer again and nothing of
          // the screen around it (Decision 5).
          Positioned.fill(
            child: RepaintBoundary(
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
                outlines: _outlines,
                first: Color(overlay.first),
                second: Color(overlay.second),
                moment: _moment,
                momentKeys: _momentKeys,
                together: _together,
                edge: look.cutOutEdge,
              ),
            )),
          ),
          // A figure the app split from a neighbour: a drawn pair of scissors at its box's
          // top right. A mark, not a button (usability U8).
          for (final figure in session.figures)
            if (figure.fromSplit)
              if (figure.mask.bounds case final box?)
                Positioned(
                  left: math.min(
                      size.width - mark, (box.x + box.width) * _fit - mark / 2),
                  top: math.max(0, box.y * _fit - mark / 2),
                  child: OverlayMark.icon(KIcons.figureCut,
                      key: ValueKey('splitBadge-${figure.key}'),
                      size: mark,
                      second: figure.key.isOdd,
                      semanticLabel: l10n.reviewSplitBadge),
                ),
          // The cut assist's figures (plan ai-cut-assist): the AI's mark at the box's top left.
          for (final figure in session.figures)
            if (figure.foundByAi)
              if (figure.mask.bounds case final box?)
                Positioned(
                  left: math.max(0, box.x * _fit - mark / 2),
                  top: math.max(0, box.y * _fit - mark / 2),
                  child: OverlayMark.icon(KIcons.ai,
                      key: ValueKey('aiBadge-${figure.key}'),
                      size: mark,
                      second: figure.key.isOdd,
                      semanticLabel: l10n.reviewFoundByAiBadge),
                ),
          // "Cut more": the existing figures, dimmed and numbered (never part of the session);
          // each number lies inside its own figure (usability U33).
          for (final (i, reference) in controller.references.indexed)
            if (!reference.mask.isEmpty)
              _Numbered(
                key: ValueKey('reference-$i'),
                at: MaskShape.of(reference.mask).innermost.at * _fit,
                number: i + 1,
              ),
          // "Tap figures": numbered dots; a tap on a dot removes it (ReviewController.tapAt).
          for (final (i, seed) in controller.seeds.indexed)
            _Numbered(
              key: ValueKey('seed-$i'),
              at: Offset(seed.x * _fit, seed.y * _fit),
              number: i + 1,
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
      return DrawingMat(
        child: ClipRect(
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
        ),
      );
    });
  }
}

/// A number on the canvas, its middle at [at]: the look's count badge, which takes no taps.
class _Numbered extends StatelessWidget {
  const _Numbered({super.key, required this.at, required this.number});

  final Offset at;
  final int number;

  @override
  Widget build(BuildContext context) => Positioned(
        left: at.dx,
        top: at.dy,
        child: FractionalTranslation(
          translation: const Offset(-0.5, -0.5),
          child: IgnorePointer(child: CountBadge(number)),
        ),
      );
}

/// The figures' outlines as one kept picture (Decision 5): made again only when the figures,
/// the selection, the zoom or the colours change, never while a brush moves.
final class _OutlineCache {
  ui.Picture? _picture;
  Object? _references, _figures, _skip;
  Set<int> _selected = const {};
  double _perPoint = 0;
  Color? _first, _second;

  /// How often the picture was recorded (for tests).
  var recorded = 0;

  ui.Picture pictureFor({
    required List<ReviewFigure> references,
    required List<ReviewFigure> figures,
    required Set<int> selected,
    required List<int> skip,
    required double perPoint,
    required Color first,
    required Color second,
  }) {
    final kept = _picture;
    if (kept != null &&
        identical(_references, references) &&
        identical(_figures, figures) &&
        identical(_skip, skip) &&
        setEquals(_selected, selected) &&
        _perPoint == perPoint &&
        _first == first &&
        _second == second) {
      return kept;
    }
    kept?.dispose();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final reference in references) {
      final shape = MaskShape.of(reference.mask);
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
      if (skip.contains(figure.key)) continue;
      paintOutline(canvas, figure, perPoint,
          colour: figure.key.isEven ? first : second,
          selected: selected.contains(figure.key));
    }
    recorded++;
    _references = references;
    _figures = figures;
    _skip = skip;
    _selected = {...selected};
    _perPoint = perPoint;
    _first = first;
    _second = second;
    return _picture = recorder.endRecording();
  }

  /// One figure's outline: its edge in [colour] over the under-stroke; a selected one filled
  /// half-transparent and drawn heavier (never told by colour alone).
  static void paintOutline(Canvas canvas, ReviewFigure figure, double perPoint,
      {required Color colour,
      required bool selected,
      Float32List? points,
      double opacity = 1}) {
    final shape = MaskShape.of(figure.mask);
    if (selected) {
      canvas.drawPath(
          shape.fill, Paint()..color = colour.withValues(alpha: 0.4 * opacity));
    }
    final width = (selected ? 4.0 : 3.0) * perPoint;
    final under = Color(OverlayColours.underOf(colour.toARGB32()));
    canvas
      ..drawRawPoints(
        ui.PointMode.points,
        points ?? shape.edge,
        Paint()
          ..color = under.withValues(alpha: 0.9 * opacity)
          ..strokeWidth = math.max(1, width + 2.4 * perPoint)
          ..strokeCap = StrokeCap.round,
      )
      ..drawRawPoints(
        ui.PointMode.points,
        points ?? shape.edge,
        Paint()
          ..color = colour.withValues(alpha: opacity)
          ..strokeWidth = math.max(1, width)
          ..strokeCap = StrokeCap.square,
      );
  }

  void dispose() {
    _picture?.dispose();
    _picture = null;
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
    required this.outlines,
    required this.first,
    required this.second,
    required this.moment,
    required this.momentKeys,
    required this.together,
    required this.edge,
  }) : super(repaint: Listenable.merge([transform, stroke, moment]));

  final List<ReviewFigure> references;
  final List<ReviewFigure> figures;
  final Set<int> selected;
  final double fit;
  final TransformationController transform;
  final ValueNotifier<List<MaskPoint>> stroke;
  final ReviewTool tool;
  final double brushRadius;
  final _OutlineCache outlines;
  final Color first, second;
  final Animation<double> moment;
  final List<int> momentKeys;
  final bool together;
  final CutOutEdge edge;

  @override
  void paint(Canvas canvas, Size size) {
    final zoom = transform.value.getMaxScaleOnAxis();
    // One working pixel is fit × zoom screen points; outlines stay about 3 points wide.
    final perPoint = 1 / (fit * zoom);
    canvas.save();
    canvas.scale(fit);
    canvas.drawPicture(outlines.pictureFor(
        references: references,
        figures: figures,
        selected: selected,
        skip: momentKeys,
        perPoint: perPoint,
        first: first,
        second: second));
    if (momentKeys.isNotEmpty) _paintMoment(canvas, perPoint);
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
        // what is painted on, and what is taken away: the two overlay colours, see-through
        paint
          ..strokeWidth = 2 * brushRadius * perPoint
          ..color = (tool == ReviewTool.brushAdd ? first : second)
              .withValues(alpha: 0.42);
      } else {
        final colour = tool == ReviewTool.cut ? second : first;
        canvas.drawPath(
            path,
            paint
              ..strokeWidth = 5.4 * perPoint
              ..color = Color(OverlayColours.underOf(colour.toARGB32())));
        paint
          ..strokeWidth = 3 * perPoint
          ..color = colour;
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  /// The scissors moment of the figures in [momentKeys]: the dashed line as far as it has
  /// come, then the whole outline while the figure lifts.
  void _paintMoment(Canvas canvas, double perPoint) {
    final total = together
        ? scissorsTogether
        : scissorsMoment + scissorsStagger * (momentKeys.length - 1);
    final elapsed = moment.value * total.inMicroseconds;
    for (final figure in figures) {
      final place = momentKeys.indexOf(figure.key);
      if (place < 0) continue;
      final colour = figure.key.isEven ? first : second;
      final isSelected = selected.contains(figure.key);
      if (together) {
        _OutlineCache.paintOutline(canvas, figure, perPoint,
            colour: colour, selected: isSelected);
        _paintLift(canvas, figure, perPoint, math.sin(math.pi * moment.value));
        continue;
      }
      final t = ((elapsed - place * scissorsStagger.inMicroseconds) /
              scissorsMoment.inMicroseconds)
          .clamp(0.0, 1.0);
      if (t <= 0) continue;
      // the line runs round in the first 60 %, the figure lifts in the last half
      const lineEnd = 0.6, liftStart = 0.5;
      if (t < lineEnd) {
        final dashes = MaskShape.of(figure.mask).dashes;
        final shown = (dashes.length ~/ 2 * (t / lineEnd)).floor();
        if (shown > 0) {
          _OutlineCache.paintOutline(canvas, figure, perPoint,
              colour: colour,
              selected: false,
              points: Float32List.sublistView(dashes, 0, shown * 2));
        }
      } else {
        _OutlineCache.paintOutline(canvas, figure, perPoint,
            colour: colour, selected: isSelected);
      }
      if (t > liftStart) {
        _paintLift(canvas, figure, perPoint,
            math.sin(math.pi * (t - liftStart) / (1 - liftStart)));
      }
    }
  }

  /// The figure lifted off the paper by [amount] (0 to 1): the theme's soft shadow, its
  /// sticker edge, or both, around the figure only (an outer blur: nothing is laid over the
  /// figure itself).
  void _paintLift(
      Canvas canvas, ReviewFigure figure, double perPoint, double amount) {
    if (amount <= 0) return;
    final fill = MaskShape.of(figure.mask).fill;
    if (edge != CutOutEdge.stickerEdge) {
      canvas.drawPath(
          fill,
          Paint()
            ..color = Colors.black.withValues(alpha: 0.55 * amount)
            ..maskFilter =
                MaskFilter.blur(BlurStyle.outer, 5 * perPoint * amount + 0.01));
    }
    if (edge != CutOutEdge.shadow) {
      final rim = Paint()
        ..color = Colors.white.withValues(alpha: amount)
        ..maskFilter = MaskFilter.blur(BlurStyle.outer, 2.2 * perPoint);
      canvas
        ..drawPath(fill, rim)
        ..drawPath(fill, rim);
    }
  }

  @override
  bool shouldRepaint(_FiguresPainter old) =>
      old.references != references ||
      old.figures != figures ||
      !setEquals(old.selected, selected) ||
      old.fit != fit ||
      old.tool != tool ||
      old.brushRadius != brushRadius ||
      old.first != first ||
      old.second != second ||
      !identical(old.momentKeys, momentKeys) ||
      old.together != together ||
      old.edge != edge;
}
