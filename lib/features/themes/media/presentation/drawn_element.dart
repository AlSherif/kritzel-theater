// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../definitions/definitions_model.dart';
import '../domain/drawable.dart';
import '../domain/pen_font.dart';
import 'element_steps.dart';
import 'geometry.dart';
import 'media_painter.dart';
import 'tooth.dart';

/// Which pen the tip shows while an element draws in.
enum PenTipKind { pencil, marker, finger }

/// One element being painted (plan media-painter, T4): a kept picture that grows stroke by
/// stroke.
///
/// The look check repainted the whole growing picture into a new image every frame. Here a
/// frame records only the strokes whose time has come ([advance]) as a small picture and adds
/// it to the kept one, an image: the strokes are folded into it every [foldAfter] frames and at
/// the end. So a stroke is recorded once, and a frame's work is its own new strokes. Strokes that
/// wait for their fold are rasterized again in every frame; with the dry media's many passes per
/// stroke that cost far more than a fold, so each frame folds (plan design-speed-check: every 8
/// frames the kids' home took 87 ms to raster at p90 on a tablet emulator, every frame 12 ms).
final class DrawnElement {
  DrawnElement({
    required this.drawable,
    required this.style,
    required this.width,
    required this.height,
    required this.pixelRatio,
    required PaperTooth tooth,
    required PenFonts fonts,
    Pace? pace,
    double textScale = 1,
    this.foldAfter = 1,
  })  : painter = MediaPainter.of(style.medium),
        _job = PaintJob(width, height, style.seed, tooth) {
    _steps = stepsOf(drawable, style, _job,
            painter: painter, fonts: fonts, pace: pace, textScale: textScale)
        .iterator;
    _animated = pace != null;
    _limit = pace == null ? double.infinity : pace.maxSeconds * 1000;
  }

  final Drawable drawable;
  final DrawStyle style;
  final double width, height, pixelRatio;
  final MediaPainter painter;
  final int foldAfter;

  final PaintJob _job;
  late final Iterator<PaintStep> _steps;
  late final bool _animated;

  /// The longest drawing in may take, in milliseconds (design system section 6).
  late final double _limit;

  ui.Image? _image;
  final List<ui.Picture> _recent = [];
  double _now = 0, _wait = 0, _credit = 0;
  (ui.Offset, ui.Offset, double)? _flight;
  ui.Offset? _tip;
  bool _done = false, _disposed = false;

  /// How many pieces of stroke the last [advance] painted, and how many were painted in all.
  int strokesLastFrame = 0, strokesPainted = 0;

  /// How many times the recent strokes were folded into the image.
  int folds = 0;

  /// True when drawing in was cut short at its time limit (the pace should prevent it).
  bool hitLimit = false;

  bool get done => _done;

  /// The milliseconds drawn so far.
  double get elapsedMilliseconds => _now;

  /// Where the pen is while the element draws in (null when it is finished).
  ui.Offset? get penTip => _done ? null : _tip;

  /// The colour the pen draws in at the moment, ARGB.
  ui.Color get penColour =>
      colourOf(_job.penColour ?? const [60.0, 60.0, 70.0]);

  PenTipKind get penTipKind => switch (style.medium.renderer) {
        MediumRenderer.fingerPaint => PenTipKind.finger,
        MediumRenderer.neon => PenTipKind.marker,
        _ => PenTipKind.pencil,
      };

  int get _wpx => math.max(1, (width * pixelRatio).ceil());
  int get _hpx => math.max(1, (height * pixelRatio).ceil());

  /// The bytes the finished image takes.
  int get imageBytes => _wpx * _hpx * 4;

  ui.Rect get _bounds => ui.Rect.fromLTWH(0, 0, width, height);

  /// Paints everything that is left at once.
  void finish() {
    if (_done || _disposed) return;
    strokesLastFrame = 0;
    _record(() {
      // from here on nothing waits for the pen
      _job.animated = false;
      while (_steps.moveNext()) {
        if (_steps.current.cost > 0) strokesLastFrame++;
      }
      _done = true;
    });
    _fold();
  }

  /// Lets [milliseconds] pass: paints as much line as the pace allows onto the kept picture,
  /// or lets the pen travel. Returns true when the picture or the pen changed.
  bool advance(double milliseconds) {
    if (_done || _disposed) return false;
    if (!_animated) {
      finish();
      return true;
    }
    if (_now + milliseconds >= _limit) {
      // the pace is set so this never comes to pass; the limit holds whatever happens
      _now = _limit;
      hitLimit = true;
      finish();
      return true;
    }
    strokesLastFrame = 0;
    if (_wait > _now + milliseconds) {
      _step(milliseconds);
    } else {
      _record(() => _step(milliseconds));
    }
    if (_done || _recent.length >= foldAfter) _fold();
    return true;
  }

  /// Draws up to [milliseconds] in frames of 16 ms (for a picture frozen part-way).
  void advanceTo(double milliseconds) {
    while (!_done && _now < milliseconds) {
      advance(16);
    }
  }

  /// Records what [body] draws as one small picture on top of the kept one.
  void _record(void Function() body) {
    final recorder = ui.PictureRecorder();
    _job.canvas = ui.Canvas(recorder, _bounds);
    final before = strokesLastFrame;
    body();
    final picture = recorder.endRecording();
    if (strokesLastFrame == before && !_done) {
      // nothing was painted in this frame
      picture.dispose();
      return;
    }
    strokesPainted += strokesLastFrame - before;
    _recent.add(picture);
  }

  /// Folds the recent strokes into the image: one blit of the image and the few recent
  /// pictures, instead of the look check's blit on every frame.
  void _fold() {
    if (_recent.isEmpty) return;
    final recorder = ui.PictureRecorder();
    final c = ui.Canvas(
        recorder, ui.Rect.fromLTWH(0, 0, _wpx.toDouble(), _hpx.toDouble()));
    if (_image != null) c.drawImage(_image!, ui.Offset.zero, ui.Paint());
    c.scale(pixelRatio);
    for (final picture in _recent) {
      c.drawPicture(picture);
    }
    final all = recorder.endRecording();
    final image = all.toImageSync(_wpx, _hpx);
    all.dispose();
    _image?.dispose();
    _image = image;
    for (final picture in _recent) {
      picture.dispose();
    }
    _recent.clear();
    folds++;
  }

  /// One step of time (the look check's rule): the pace gives a credit of line per frame; a
  /// pause lets the pen lift and fly to the next stroke.
  void _step(double dt) {
    final j = _job;
    _now += dt;
    if (_wait > _now) {
      final f = _flight;
      if (f != null) {
        var u = (1 - (_wait - _now) / f.$3).clamp(0.0, 1.0);
        u = u * u * (3 - 2 * u);
        _tip = ui.Offset(f.$1.dx + (f.$2.dx - f.$1.dx) * u,
            f.$1.dy + (f.$2.dy - f.$1.dy) * u - math.sin(u * math.pi) * 5);
      } else {
        _tip = j.pen;
      }
      return;
    }
    _credit = math.min(_credit, 0) + j.pace * dt / 1000;
    while (true) {
      if (_credit <= 0) break;
      if (!_steps.moveNext()) {
        _done = true;
        break;
      }
      final v = _steps.current;
      if (v.pause > 0) {
        _wait = _now + v.pause;
        _flight =
            v.to != null && j.pen != null ? (j.pen!, v.to!, v.pause) : null;
        break;
      }
      if (v.cost > 0) strokesLastFrame++;
      _credit -= v.cost == 0 ? 1 : v.cost;
    }
    _tip = _done ? null : j.pen;
  }

  /// Paints the kept picture at the origin of [canvas], in screen points.
  void paint(ui.Canvas canvas) {
    if (_disposed) return;
    // neon lays its glow on with `plus`: its recent strokes must meet the same transparent
    // layer as in the image, not the screen's ground
    final layer =
        _recent.isNotEmpty && style.medium.renderer == MediumRenderer.neon;
    if (layer) canvas.saveLayer(_bounds, ui.Paint());
    final image = _image;
    if (image != null) paintElementImage(canvas, image, pixelRatio);
    for (final picture in _recent) {
      canvas.drawPicture(picture);
    }
    if (layer) canvas.restore();
  }

  /// The finished element as an image of its own (the caller disposes it); null before it is
  /// finished.
  ui.Image? takeImage() {
    if (!_done) return null;
    _fold();
    return _image?.clone();
  }

  void dispose() {
    _disposed = true;
    _image?.dispose();
    _image = null;
    for (final picture in _recent) {
      picture.dispose();
    }
    _recent.clear();
  }
}

/// Paints an element's [image] (made at [pixelRatio]) at the origin, in screen points.
void paintElementImage(ui.Canvas canvas, ui.Image image, double pixelRatio) {
  canvas.drawImageRect(
    image,
    ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    ui.Rect.fromLTWH(0, 0, image.width / pixelRatio, image.height / pixelRatio),
    ui.Paint()..filterQuality = ui.FilterQuality.low,
  );
}

/// Paints the pen over an element at [tip]: drawn over the picture, never into it.
void paintPenTip(
    ui.Canvas canvas, ui.Offset tip, PenTipKind kind, ui.Color colour) {
  canvas.save();
  canvas.translate(tip.dx, tip.dy);
  final outline = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeJoin = ui.StrokeJoin.round;
  if (kind == PenTipKind.finger) {
    canvas.rotate(0.5);
    final nail = ui.Rect.fromCenter(
        center: const ui.Offset(0, -9), width: 15, height: 22);
    canvas.drawOval(
        nail, ui.Paint()..color = const ui.Color.fromRGBO(255, 236, 220, 0.9));
    canvas.drawOval(
      nail,
      outline
        ..strokeWidth = 1.3
        ..color = const ui.Color.fromRGBO(60, 40, 40, 0.75),
    );
    canvas.drawOval(
        ui.Rect.fromCenter(
            center: const ui.Offset(0, -2.5), width: 10, height: 8),
        ui.Paint()..color = colour.withValues(alpha: 0.95));
  } else {
    canvas.rotate(0.62);
    outline
      ..strokeWidth = 1.2
      ..color = const ui.Color.fromRGBO(40, 34, 48, 0.85);
    final marker = kind == PenTipKind.marker;
    final cone = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(-3.6, -8)
      ..lineTo(3.6, -8)
      ..close();
    canvas.drawPath(
        cone,
        ui.Paint()
          ..color =
              marker ? const ui.Color(0xFFE9E9EE) : const ui.Color(0xFFE8C79A));
    canvas.drawPath(cone, outline);
    canvas.drawPath(
      ui.Path()
        ..moveTo(0, 0)
        ..lineTo(-1.5, -3.2)
        ..lineTo(1.5, -3.2)
        ..close(),
      ui.Paint()..color = colour,
    );
    const body = ui.Rect.fromLTWH(-3.6, -27, 7.2, 19);
    canvas.drawRect(
        body, ui.Paint()..color = marker ? const ui.Color(0xFF2A2A33) : colour);
    canvas.drawRect(body, outline);
  }
  canvas.restore();
}
