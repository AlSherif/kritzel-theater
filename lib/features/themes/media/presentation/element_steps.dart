// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../definitions/definitions_model.dart';
import '../domain/drawable.dart';
import '../domain/pen_font.dart';
import '../domain/seeded.dart';
import '../domain/writing_layout.dart';
import 'geometry.dart';
import 'media_painter.dart';

// What a drawn element is made of (carried over from the look check's `kz/ops.dart`, behind
// typed values): a written text laid out as hand strokes with pen lifts, a shape or icon of
// path parts (fills first, then lines), and the paper pieces. Each is a lazy sequence of
// [PaintStep]s on the job's canvas.

/// How an element draws in: the pace and the longest it may take (null: all at once).
typedef DrawPace = Pace?;

/// The pen's pause between two strokes of writing and between two lines of an icon, in
/// milliseconds.
const writingLiftMilliseconds = 70.0;
const iconLiftMilliseconds = 110.0;

Rgb _colour(DrawStyle style, int index) => rgbOf(style.palette.isEmpty
    ? style.ink
    : style.palette[index % style.palette.length]);

/// Two strokes drawn in one movement of the pen (a line gone over twice, a neon echo).
Iterable<PaintStep> together(
    Iterable<PaintStep> first, Iterable<PaintStep> second) sync* {
  final a = first.iterator, b = second.iterator;
  while (true) {
    final ma = a.moveNext(), mb = b.moveNext();
    if (!ma && !mb) return;
    yield ma ? a.current : b.current;
  }
}

/// All steps of [drawable] in [style] on [job]. With a [pace] the element draws in (small
/// steps, pen lifts, never longer than the pace's limit); without one it is painted at once.
Iterable<PaintStep> stepsOf(
  Drawable drawable,
  DrawStyle style,
  PaintJob job, {
  required MediaPainter painter,
  required PenFonts fonts,
  DrawPace pace,
  double textScale = 1,
}) sync* {
  job.animated = pace != null;
  job.pace = pace?.pixelsPerSecond ?? 170;
  switch (drawable) {
    case DrawableText():
      yield* _text(drawable, style, job, painter, fonts, pace, textScale);
    case DrawablePath():
      yield* _path(drawable, style, job, painter, pace);
    case DrawablePaper():
      _paper(drawable, job);
  }
  job.animated = false;
}

Iterable<PaintStep> _text(
    DrawableText text,
    DrawStyle style,
    PaintJob j,
    MediaPainter painter,
    PenFonts fonts,
    DrawPace pace,
    double textScale) sync* {
  final font = fonts.orAny(text.penFont);
  if (font == null) return;
  final rnd = SeededRandom(j.nextSeed());
  final penWidth = style.penWidth * math.sqrt(textScale);
  final placed = placeWriting(text,
      font: font,
      width: j.width,
      height: j.height,
      penWidth: penWidth,
      textScale: textScale);
  final size = placed.size;
  final lay = layoutWriting(text.text,
      font: font,
      size: size,
      width: j.width,
      align: text.align,
      fit: text.fit,
      minFitScale: text.minFitScale,
      colourBy: text.colourBy,
      baseline: placed.baseline,
      random: rnd);
  final st = lay.strokes;
  final wb = painter.numbers.wob * size / 60;
  var liftScale = 1.0;
  if (pace != null) {
    // A long text writes faster: never longer than the limit, the pen lifts and its travel
    // between the strokes included (plan themes-module, `fitWriting`).
    final plan = fitWriting(lay.lineLength, lay.gaps, pace,
        liftMilliseconds: writingLiftMilliseconds);
    j.pace = plan.pixelsPerSecond;
    liftScale = plan.liftScale;
  }
  // a text shrunk to fit is written with a thinner pen, or its letters run together
  final w = penWidth * math.max(0.6, lay.scale);
  for (var i = 0; i < st.length; i++) {
    var p = resample(ptsOf(st[i].points), 2.5);
    p = wobble(p, wb, size * 0.5, rnd.below(999));
    final c = _colour(style, st[i].colourIndex);
    if (style.twoPasses) {
      yield* together(painter.stroke(j, p, c, width: w),
          painter.stroke(j, wobble(p, 0.8, 20, rnd.below(99)), c, width: w));
    } else {
      yield* painter.stroke(j, p, c, width: w);
    }
    if (pace != null && i < st.length - 1) {
      final a = st[i].points, b = st[i + 1].points;
      final e = ui.Offset(a[a.length - 2], a[a.length - 1]),
          next = ui.Offset(b[0], b[1]);
      j.pen = e;
      yield PaintStep.pause(
          math.min(
              maxLiftMilliseconds,
              writingLiftMilliseconds * liftScale +
                  (next - e).distance / (j.pace * 2.4) * 1000),
          next);
    }
  }
}

const Rgb _pressed = [40, 20, 60];

Iterable<PaintStep> _path(DrawablePath shape, DrawStyle style, PaintJob j,
    MediaPainter painter, DrawPace pace) sync* {
  final m = painter.numbers;
  final kx = j.width / shape.boxWidth, ky = j.height / shape.boxHeight;
  final k = math.min(kx, ky);
  final sx = shape.stretch ? kx : k, sy = shape.stretch ? ky : k;
  final ox = (j.width - shape.boxWidth * sx) / 2,
      oy = (j.height - shape.boxHeight * sy) / 2;
  // line widths and wobble grow with an icon; a stretched shape keeps the medium's own
  final unit = shape.stretch ? 1.0 : k * shape.boxWidth / 48;
  final shown = math.min(shape.boxWidth * sx, shape.boxHeight * sy);
  final rnd = SeededRandom(j.nextSeed());
  final lw = m.iconLine * unit, wob = m.iconWob * unit;
  final noFill = !painter.fills;
  final noLines = m.iconLinesOff ||
      (m.noOutlineFrom > 0 && !shape.stretch && shown >= m.noOutlineFrom);
  final fillWidth = m.iconFill > 0 ? m.iconFill * unit : null;
  double? own(double v) => v > 0 ? v : null;
  double lineWidth(PathPart pt) => m.w * lw * pt.weight;
  bool hasFill(PathPart pt) => pt.fill >= 0 && !noFill;
  bool hasLine(PathPart pt) =>
      pt.line >= 0 && !(noLines && pt.fill >= 0 && !pt.keepLine);
  var liftScale = 1.0;
  if (pace != null) {
    // The cost of the fills and lines is guessed (a tenth is added for what the guess misses),
    // the pen lifts after each line are counted; the pace then rises and the lifts shorten
    // until the icon keeps its limit, by the rule a written text follows (`fitWriting`).
    var est = 0.0, lifts = 0;
    for (final pt in shape.parts) {
      for (final q in samplePath(pt.path, 1.5)) {
        if (hasFill(pt)) {
          est += painter.fillCost(areaOf(q) * sx * sy,
              width: fillWidth, spacing: own(m.iconFsp));
        }
        if (hasLine(pt)) {
          est += lengthOf(q) * math.sqrt(sx * sy);
          if (!pt.lineInFillMedium) lifts++;
        }
      }
    }
    final plan = fitWriting(est * 1.1, List.filled(lifts, 0), pace,
        liftMilliseconds: iconLiftMilliseconds);
    j.pace = plan.pixelsPerSecond;
    liftScale = plan.liftScale;
  }
  for (var pass = 0; pass < 2; pass++) {
    for (final pt in shape.parts) {
      for (final sub in samplePath(pt.path, 1.5)) {
        final p = transformed(sub, sx, sy, ox, oy);
        if (pass == 0 && hasFill(pt)) {
          yield* painter.fill(j, p, _colour(style, pt.fill),
              width: fillWidth,
              spacing: own(m.iconFsp),
              reach: own(m.iconReach),
              bed: own(m.iconBed));
        }
        if (pass == 1 && hasLine(pt)) {
          var lc = _colour(style, pt.line);
          if (m.outlineSelf) {
            // the outline is the fill's own pencil, pressed harder; loose lines take the
            // style's loose-line colour
            if (pt.fill >= 0) {
              lc = mix(_colour(style, pt.fill), _pressed, m.outlineDarken);
            } else if (pt.line == 0 && style.looseLine != null) {
              lc = rgbOf(style.looseLine!);
            }
          }
          final pp = wobble(resample(p, 2.5), m.wob * wob * 0.8, 22 * wob + 8,
              rnd.below(999));
          Iterable<PaintStep>? echo;
          if (m.iconEcho != 0) {
            final e = m.iconEcho * wob;
            echo = painter.stroke(
                j,
                [
                  for (final q in wobble(pp, 1.4 * wob, 18, rnd.below(99)))
                    ui.Offset(q.dx + e, q.dy + e)
                ],
                _colour(style, pt.line + 1),
                width: lineWidth(pt) * 0.55,
                glow: 0.5);
            if (pace == null) {
              yield* echo;
              echo = null;
            }
          }
          if (pt.lineInFillMedium) {
            final line =
                painter.stroke(j, pp, lc, width: m.w * 0.6 * unit * pt.weight);
            yield* (echo != null ? together(echo, line) : line);
            continue;
          }
          final g1 = painter.stroke(j, pp, lc, width: lineWidth(pt));
          final g2 = m.iconTwice
              ? painter.stroke(j, wobble(pp, 1.1 * wob, 16, rnd.below(99)), lc,
                  width: lineWidth(pt) * 0.8,
                  opacity: painter.secondPassOpacity)
              : null;
          if (pace != null) {
            // the echo and the second pass follow the same movement of the pen
            // (drawn in or painted at once, the same strokes are laid)
            final line = echo != null ? together(echo, g1) : g1;
            yield* (g2 != null ? together(line, g2) : line);
            yield PaintStep.pause(iconLiftMilliseconds * liftScale);
          } else {
            yield* g1;
            if (g2 != null) yield* g2;
          }
        }
      }
    }
  }
}

Pts _edge(
    double x0, double y0, double x1, double y1, double rough, SeededRandom rnd,
    [bool fine = false]) {
  final len = math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
  if (len == 0) return [ui.Offset(x0, y0)];
  final n = math.max(2, (len / (fine ? 2.2 : 9)).round());
  final nx = -(y1 - y0) / len, ny = (x1 - x0) / len;
  final sd = rnd.below(999);
  final o = <ui.Offset>[];
  for (var i = 0; i < n; i++) {
    final t = i / n;
    final d = rough != 0
        ? ((fbm(t * len / 26, sd * 0.31, sd & 255) - 0.5) * 2 * rough +
            (valueNoise(t * len / 3.1, sd.toDouble(), 9) - 0.5) * rough * 0.7)
        : (fbm(t * len / 90, sd * 0.3, sd & 255) - 0.5) * 1.2;
    o.add(ui.Offset(x0 + (x1 - x0) * t + nx * d, y0 + (y1 - y0) * t + ny * d));
  }
  return o;
}

void _paper(DrawablePaper paper, PaintJob j) {
  final cx = j.canvas, w = j.width, h = j.height;
  final rnd = SeededRandom(j.nextSeed());
  final pad = paper.inset, rough = paper.roughness;
  final all = ui.Rect.fromLTWH(0, 0, w, h);
  final x0 = pad, y0 = pad, x1 = w - pad, y1 = h - pad;
  if (x1 <= x0 || y1 <= y0) return;
  final a = ui.Offset(x0 + rnd.gauss(), y0 + rnd.gauss()),
      b = ui.Offset(x1 + rnd.gauss(), y0 + rnd.gauss());
  final c = ui.Offset(x1 + rnd.gauss(), y1 + rnd.gauss()),
      d = ui.Offset(x0 + rnd.gauss(), y1 + rnd.gauss());
  bool torn(PaperSide side) => paper.tornSides.contains(side);
  var p = <ui.Offset>[];
  switch (paper.cut) {
    case PaperCut.scissors:
      // scissors: straight runs with a small change of direction where the hand turned the
      // paper
      final mx = (a.dx + b.dx) / 2 + rnd.gauss() * w * 0.15,
          my = y0 + rnd.gauss() * 2.4;
      final nx = (c.dx + d.dx) / 2 + rnd.gauss() * w * 0.15,
          ny = y1 + rnd.gauss() * 2.4;
      p = [a, ui.Offset(mx, my), b, c, ui.Offset(nx, ny), d];
    case PaperCut.tab:
      // a pull tab with a rounded grip at the end
      final r = (y1 - y0) / 2;
      p = _edge(x0, y0, x1 - r, y0, 0, rnd);
      for (var i = 0; i <= 16; i++) {
        final an = -math.pi / 2 + i / 16 * math.pi;
        p.add(ui.Offset(
            x1 - r + math.cos(an) * r, (y0 + y1) / 2 + math.sin(an) * r));
      }
      p = [...p, ..._edge(x1 - r, y1, x0, y1, 0, rnd), ui.Offset(x0, y1)];
    case PaperCut.torn:
      p = [
        ..._edge(
            a.dx, a.dy, b.dx, b.dy, torn(PaperSide.top) ? rough : 0, rnd, true),
        ..._edge(
            b.dx, b.dy, c.dx, c.dy, torn(PaperSide.end) ? rough : 0, rnd, true),
        ..._edge(c.dx, c.dy, d.dx, d.dy, torn(PaperSide.bottom) ? rough : 0,
            rnd, true),
        ..._edge(d.dx, d.dy, a.dx, a.dy, torn(PaperSide.start) ? rough : 0, rnd,
            true),
      ];
  }
  final path = polyPath(p);
  if (paper.shadow > 0) {
    cx.drawPath(
      path.shift(const ui.Offset(0.5, 2)),
      ui.Paint()
        ..color = ui.Color.fromRGBO(40, 30, 20, paper.shadow.clamp(0, 1))
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 2.5),
    );
  }
  cx.drawPath(path, ui.Paint()..color = ui.Color(paper.colour));
  cx.save();
  cx.clipPath(path);
  ui.Paint tone(ui.Shader s, double al) => ui.Paint()
    ..shader = s
    ..color = ui.Color.fromRGBO(0, 0, 0, al);
  final go = j.grainShift;
  cx.drawRect(
      all, tone(j.tooth.shader('tooth', 0.9, go[0], go[1], go[2]), 0.06));
  cx.drawRect(
      all, tone(j.tooth.shader('blotch', 1.5, go[1], go[0], go[2]), 0.07));
  final fibres = (w * h / 900).round();
  for (var i = 0; i < fibres; i++) {
    final fx = rnd.next() * w,
        fy = rnd.next() * h,
        fa = rnd.next() * 6.28,
        fl = rnd.range(3, 9);
    final al = rnd.range(0.05, 0.13);
    final light = rnd.next() < 0.5;
    final fibre = ui.Path()
      ..moveTo(fx, fy)
      ..quadraticBezierTo(
          fx + math.cos(fa) * fl * 0.5 + rnd.gauss() * 2,
          fy + math.sin(fa) * fl * 0.5 + rnd.gauss() * 2,
          fx + math.cos(fa) * fl,
          fy + math.sin(fa) * fl);
    cx.drawPath(
      fibre,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color =
            (light ? const ui.Color(0xFFFFFFFF) : const ui.Color(0xFF5A4A38))
                .withValues(alpha: al),
    );
  }
  if (paper.cut == PaperCut.torn) {
    // torn edges show the white core of the sheet
    final sides = {
      PaperSide.top: (a, b),
      PaperSide.end: (b, c),
      PaperSide.bottom: (c, d),
      PaperSide.start: (d, a),
    };
    for (final side in PaperSide.values) {
      if (!torn(side)) continue;
      final (from, to) = sides[side]!;
      for (var q = 0; q < 2; q++) {
        final edge =
            _edge(from.dx, from.dy, to.dx, to.dy, rough * 1.5, rnd, true)
              ..add(to);
        cx.drawPath(
          openPath(edge),
          ui.Paint()
            ..style = ui.PaintingStyle.stroke
            ..strokeJoin = ui.StrokeJoin.round
            ..strokeWidth = rnd.range(2.5, 5)
            ..color = const ui.Color(0xFFFFFEFA)
                .withValues(alpha: q > 0 ? 0.55 : 0.92),
        );
      }
    }
  }
  if (paper.cut == PaperCut.tab) {
    final gx = x1 - (y1 - y0) / 2, gy = (y0 + y1) / 2, gr = (y1 - y0) * 0.2;
    for (var i = -1; i <= 1; i++) {
      cx.drawLine(
        ui.Offset(gx + i * gr * 0.8, gy - gr),
        ui.Offset(gx + i * gr * 0.8, gy + gr),
        ui.Paint()
          ..strokeWidth = 1.6
          ..strokeCap = ui.StrokeCap.round
          ..color = const ui.Color(0x473A2A1A),
      );
    }
  }
  cx.restore();
}
