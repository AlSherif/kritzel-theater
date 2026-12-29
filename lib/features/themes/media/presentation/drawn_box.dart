// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../definitions/definitions_model.dart';
import '../domain/drawable.dart';
import '../domain/pen_font.dart';
import '../domain/writing_layout.dart';
import 'drawn_element.dart';
import 'picture_cache.dart';
import 'picture_cache_scope.dart';

/// The pace [drawable] draws in at for [drawIn] in [style] (design system section 6): a text
/// as a heading, a path as an icon or a logo. Null for [DrawIn.finished] and for paper, which
/// is simply there.
Pace? drawPaceOf(Drawable drawable, DrawStyle style, DrawIn drawIn) {
  if (drawIn == DrawIn.finished) return null;
  final thing = switch (drawable) {
    DrawableText() => DrawnThing.heading,
    DrawablePath(logo: true) => DrawnThing.logo,
    DrawablePath() => DrawnThing.icon,
    DrawablePaper() => null,
  };
  if (thing == null) return null;
  return paceOf(thing,
      iconPace: style.iconPace, firstVisit: drawIn == DrawIn.first);
}

/// The size a written [text] needs when it is [width] wide: measured from its strokes, so
/// capital umlauts are not cut (design system section 5). For the caller that lays a heading
/// out; a [DrawnBox] without a height from its parent uses the same measure.
Size writtenSize(DrawableText text, DrawStyle style, PenFonts fonts,
    {required double width, double textScale = 1}) {
  final font = fonts.orAny(text.penFont);
  if (font == null) return Size(width, text.size * textScale * 1.4);
  final placed = placeWriting(text,
      font: font,
      width: width,
      penWidth: style.penWidth * math.sqrt(textScale),
      textScale: textScale);
  return Size(width, placed.height);
}

/// The widget that shows one drawn element (plan media-painter): a shape, an icon, a written
/// text or a paper piece in [style], finished or drawing in. It takes the size its parent
/// gives; where the parent gives no height, a text takes what its strokes need and a path a
/// square. A written text grows with the text scale to what its place allows.
///
/// Its strokes are hidden from the screen reader: the caller gives the semantics. It needs a
/// [PictureCacheScope] above it. With reduced motion (the device's setting, the scope's "less
/// motion" flag or the slow-device fallback) the finished picture is there in the first frame.
class DrawnBox extends StatelessWidget {
  const DrawnBox({
    required this.drawable,
    required this.style,
    required this.drawIn,
    this.showPenTip = false,
    this.onDone,
    this.textScale,
    this.visit,
    super.key,
  });

  /// The screen's visit this element is drawn for (plan motion-and-sound): an element that
  /// draws in does so again when it is given another visit (coming back to its screen). Null
  /// where no screen counts visits.
  final Object? visit;

  /// The text scale a written text is laid out with; null: the device's. A caller that measured
  /// the text's box with a limited scale gives the same one, or the text would not fit its box.
  final double? textScale;

  final Drawable drawable;
  final DrawStyle style;
  final DrawIn drawIn;

  /// Show the pen while drawing in (only where drawing is the event).
  final bool showPenTip;

  /// Called once the element is finished (after the frame, also when it was simply there).
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final host = PictureCacheScope.of(context);
    final textScale =
        this.textScale ?? MediaQuery.textScalerOf(context).scale(1);
    return ExcludeSemantics(
      child: LayoutBuilder(builder: (context, box) {
        final width = box.maxWidth.isFinite
            ? box.maxWidth
            : (box.maxHeight.isFinite ? box.maxHeight : 48.0);
        var height = box.maxHeight;
        if (!height.isFinite) {
          final fonts = host.resources?.fonts;
          height = switch (drawable) {
            final DrawableText text when fonts != null => writtenSize(
                    text, style, fonts,
                    width: width, textScale: textScale)
                .height,
            DrawableText(:final size) => size * textScale * 1.4,
            DrawablePath(:final boxWidth, :final boxHeight) =>
              width * boxHeight / boxWidth,
            DrawablePaper() => 48,
          };
          height = height.clamp(box.minHeight, double.infinity);
        }
        return _Drawing(
          host: host,
          drawable: drawable,
          style: style,
          drawIn: drawIn,
          showPenTip: showPenTip,
          onDone: onDone,
          visit: visit,
          size: Size(width, height),
          textScale: drawable is DrawableText ? textScale : 1,
        );
      }),
    );
  }
}

class _Drawing extends StatefulWidget {
  const _Drawing({
    required this.host,
    required this.drawable,
    required this.style,
    required this.drawIn,
    required this.showPenTip,
    required this.onDone,
    required this.visit,
    required this.size,
    required this.textScale,
  });

  final Object? visit;

  final MediaHost host;
  final Drawable drawable;
  final DrawStyle style;
  final DrawIn drawIn;
  final bool showPenTip;
  final VoidCallback? onDone;
  final Size size;
  final double textScale;

  @override
  State<_Drawing> createState() => _DrawingState();
}

// not the single-ticker mixin: a new drawing (the element changed) starts a new ticker
class _DrawingState extends State<_Drawing> with TickerProviderStateMixin {
  PictureKey? _key;
  bool? _still;
  DrawIn? _drawIn;
  Object? _visit;
  DrawnElement? _element;
  ui.Image? _finished;
  Ticker? _ticker;
  Duration _last = Duration.zero;
  bool _reporting = false;
  final ValueNotifier<int> _repaint = ValueNotifier(0);

  /// Whether `onDone` was called for an element that stays empty (no resources).
  bool _saidDoneEmpty = false;

  /// The longest the element may take to draw in, on the clock.
  Duration _limit = Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepare();
  }

  @override
  void didUpdateWidget(_Drawing old) {
    super.didUpdateWidget(old);
    _prepare();
  }

  void _stopDrawing() {
    _ticker?.dispose();
    _ticker = null;
    if (_reporting) {
      _reporting = false;
      widget.host.drawingEnded();
    }
    _element?.dispose();
    _element = null;
  }

  void _prepare() {
    final host = widget.host;
    final resources = host.resources;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final still = host.finishedOnly || MediaQuery.disableAnimationsOf(context);
    final key = PictureKey(widget.drawable, widget.style, widget.size.width,
        widget.size.height, ratio,
        textScale: widget.textScale);
    if (resources == null) {
      // nothing to draw with: when that is final, the element is as finished as it will get
      if (host.loadFailed && !_saidDoneEmpty) {
        _saidDoneEmpty = true;
        _announceDone();
      }
      return;
    }
    // the same picture: only another visit of its screen draws it in again
    if (key == _key &&
        widget.drawIn == _drawIn &&
        (widget.drawIn == DrawIn.finished || identical(widget.visit, _visit))) {
      _visit = widget.visit;
      if (still == _still) return;
      _still = still;
      // motion was switched off while drawing: finish at once; switched on: nothing to redo
      if (still && _element != null) _finishNow();
      return;
    }
    _key = key;
    _still = still;
    _drawIn = widget.drawIn;
    _visit = widget.visit;
    // another picture: the one painter's layer is painted again (and only then, see
    // [_ElementPainter.shouldRepaint])
    _repaint.value++;
    _stopDrawing();
    _finished?.dispose();
    _finished = null;
    if (widget.size.isEmpty) {
      // nothing to draw: done
      _announceDone();
      return;
    }
    final pace =
        still ? null : drawPaceOf(widget.drawable, widget.style, widget.drawIn);
    if (pace == null) {
      // simply there: from the cache, or painted once and kept
      _finished = host.cache.take(key);
      if (_finished != null) {
        _announceDone();
        return;
      }
    }
    final element = _element = DrawnElement(
      drawable: widget.drawable,
      style: widget.style,
      width: widget.size.width,
      height: widget.size.height,
      pixelRatio: ratio,
      tooth: resources.tooth,
      fonts: resources.fonts,
      pace: pace,
      textScale: widget.textScale,
    );
    if (pace == null) {
      element.finish();
      _keep();
    } else {
      _last = Duration.zero;
      _limit = Duration(microseconds: (pace.maxSeconds * 1e6).round());
      _reporting = true;
      host.drawingStarted();
      host.drawInStarted(widget.drawable);
      _ticker = createTicker(_tick)..start();
    }
  }

  void _tick(Duration elapsed) {
    final element = _element;
    if (element == null) return;
    if (elapsed >= _limit) {
      // The limit is time on the clock: where frames take so long that the strokes fall behind
      // (a frame draws at most 50 ms of them), the rest is simply there at the limit.
      _finishNow();
      return;
    }
    final dt = math.min(50.0, (elapsed - _last).inMicroseconds / 1000);
    _last = elapsed;
    if (dt <= 0) return;
    widget.host.drawingFrame(SchedulerBinding.instance.currentFrameTimeStamp);
    if (element.advance(dt)) _repaint.value++;
    if (element.done) _keep();
  }

  void _finishNow() {
    _element?.finish();
    _keep();
  }

  /// The element is finished: its picture goes into the cache and the element away.
  void _keep() {
    final element = _element;
    if (element == null || !element.done) return;
    _finished?.dispose();
    _finished = element.takeImage();
    if (_finished != null && _key != null) {
      widget.host.cache.put(_key!, _finished!);
    }
    _stopDrawing();
    _repaint.value++;
    _announceDone();
  }

  void _announceDone() {
    if (widget.onDone == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onDone?.call();
    });
  }

  @override
  void dispose() {
    _stopDrawing();
    _finished?.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
        size: widget.size,
        child: RepaintBoundary(
          child: CustomPaint(
            size: widget.size,
            painter: _ElementPainter(this, _repaint),
          ),
        ),
      );
}

class _ElementPainter extends CustomPainter {
  _ElementPainter(this.state, Listenable repaint) : super(repaint: repaint);

  final _DrawingState state;

  @override
  void paint(Canvas canvas, Size size) {
    final finished = state._finished;
    if (finished != null) {
      paintElementImage(canvas, finished, state._key!.pixelRatio);
      return;
    }
    final element = state._element;
    if (element == null) return;
    element.paint(canvas);
    final tip = element.penTip;
    if (tip != null && state.widget.showPenTip) {
      paintPenTip(canvas, tip, element.penTipKind, element.penColour);
    }
  }

  /// Whatever changes what is painted counts [_DrawingState._repaint] up; a rebuild with the
  /// same picture (a parent that moves something else, a speech bubble's tail) paints nothing.
  @override
  bool shouldRepaint(_ElementPainter old) => old.state != state;
}
