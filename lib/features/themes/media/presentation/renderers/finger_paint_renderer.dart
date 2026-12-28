// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../domain/medium_numbers.dart';
import '../../domain/seeded.dart';
import '../geometry.dart';
import '../media_painter.dart';

class _Bristle {
  _Bristle(this.u, this.w, this.c, this.a, this.sd, this.rg);
  final double u, w, a, rg;
  final int sd;
  final Rgb c;
}

const Rgb _shade = [45, 12, 45];

/// Finger paint (the little ones' medium; design system section 4), carried over from the look
/// check stroke for stroke: an opaque body with round ends, the paint pushed into a darker rim
/// on both sides and around each end, a few wet highlights. A fill is an opaque bed with flow
/// strokes that follow a slow noise field, kept inside the shape's lumpy outline.
final class FingerPaintRenderer extends MediaPainter {
  FingerPaintRenderer(super.medium);

  @override
  Iterable<PaintStep> stroke(PaintJob job, Pts points, Rgb colour,
          {double? width,
          double? opacity,
          double grainFactor = 1,
          double glow = 1}) =>
      _stroke(job, points, colour, w: width);

  Iterable<PaintStep> _stroke(PaintJob j, Pts pts, Rgb col,
      {double? w,
      Rgb? col2,
      ui.Path? mask,
      double maskWidth = 0,
      double rk = 1}) sync* {
    final m = numbers;
    final rnd = SeededRandom(j.nextSeed());
    final ww = w ?? m.w;
    final p = resample(pts, 2.5);
    final np = p.length;
    if (np < 2) return;
    final nb =
        math.max(3, ((m.n) * (w != null ? math.sqrt(w / m.w) : 1)).round());
    final bs = <_Bristle>[];
    for (var k = 0; k < nb; k++) {
      final u = (k + 0.5) / nb - 0.5;
      var c = vary(col, rnd, m.dl, m.dc);
      if (col2 != null && rnd.next() < 0.25) {
        c = mix(c, col2, rnd.range(0.2, 0.6));
      }
      c = mix(c, white,
          (math.max(0, 0.2 - u.abs() * 0.55) + rnd.next() * 0.05) * rk);
      final bw = ww / nb * rnd.range(0.7, 1.5);
      final ba = rnd.range(0.3, 0.6);
      final sd = rnd.below(999);
      // the load of the round-3 dry brush; drawn so the sequence stays the same
      rnd.range(0.5, 1.35);
      final rg = rnd.next() < m.ridge ? rnd.range(0.3, 1) : 0.0;
      bs.add(_Bristle(u, bw, c, ba, sd, rg));
    }
    final nx = List<double>.filled(np, 0),
        ny = List<double>.filled(np, 0),
        tp = List<double>.filled(np, 0);
    for (var i = 0; i < np; i++) {
      final a0 = p[math.max(0, i - 1)], b0 = p[math.min(np - 1, i + 1)];
      final dx = b0.dx - a0.dx, dy = b0.dy - a0.dy;
      var l = math.sqrt(dx * dx + dy * dy);
      if (l == 0) l = 1;
      nx[i] = -dy / l;
      ny[i] = dx / l;
      final t0 = i / (np - 1);
      final ta = (1.08 - 0.16 * t0) *
          math.min(1.0, 0.9 + t0 * np / 8) *
          math.min(1.0, 0.86 + (1 - t0) * np / 8);
      tp[i] =
          ta * (0.9 + 0.2 * valueNoise(i * 0.06, rnd.below(9).toDouble(), 4));
    }
    final ch = j.animated ? 3 : 6;
    final pad = ww * 0.75 + 6;
    final sd0 = rnd.below(999);
    final body = colourOf(col), rimc = colourOf(mix(col, _shade, 0.3));
    j.penColour = col;

    ui.Path line(int i0, int i1, double off, double jit, int sd,
        [double ox = 0, double oy = 0]) {
      final path = ui.Path();
      final q0 = i0 > 0 ? i0 - 1 : i0;
      for (var q = q0; q <= i1; q++) {
        final of = off * tp[q] +
            (jit != 0
                ? (valueNoise(q * 0.09, sd.toDouble(), 7) - 0.5) * jit
                : 0);
        final x = p[q].dx + nx[q] * of + ox, y = p[q].dy + ny[q] * of + oy;
        if (q == q0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      return path;
    }

    for (var i0 = 0; i0 < np - 1; i0 += ch) {
      final i1 = math.min(np - 1, i0 + ch);
      final r = j.clip(boundsOf(p, i0, i1), pad);
      if (r.width <= 0 || r.height <= 0) {
        yield PaintStep(ch * 2.5);
        continue;
      }
      j.pen = p[i1];
      final cx = j.canvas;
      final layered = mask != null;
      if (layered) cx.saveLayer(r, ui.Paint());
      final im = (i0 + i1) >> 1, tpm = tp[im];
      cx.drawPath(line(i0, i1, 0, 0, 0), linePaint(body, ww * tpm));
      final fill = ui.Paint()..color = body;
      if (i0 == 0) {
        final d0 = math.atan2(-nx[0], ny[0]);
        cx.drawArc(ui.Rect.fromCircle(center: p[0], radius: ww * tp[0] / 2),
            d0 + 1.57, math.pi, true, fill);
      }
      if (i1 == np - 1) {
        final d1 = math.atan2(-nx[np - 1], ny[np - 1]);
        cx.drawArc(
            ui.Rect.fromCircle(center: p[np - 1], radius: ww * tp[np - 1] / 2),
            d1 - 1.57,
            math.pi,
            true,
            fill);
      }
      for (final b in bs) {
        cx.drawPath(line(i0, i1, b.u * ww * 0.9, 1.6, b.sd),
            linePaint(colourOf(b.c, b.a), b.w * tpm));
      }
      // the rim of pushed paint
      final rim = linePaint(
          rimc.withValues(alpha: (m.rim * rk).clamp(0, 1)), ww * 0.1 * tpm);
      cx.drawPath(line(i0, i1, ww * 0.41, 1.4, sd0), rim);
      cx.drawPath(line(i0, i1, -ww * 0.41, 1.4, sd0 + 5), rim);
      if (i1 == np - 1 || i0 == 0) {
        final last = i1 == np - 1;
        final e = last ? np - 1 : 0;
        final dir = math.atan2(-nx[e], ny[e]) + (last ? 0 : math.pi),
            rr = ww * 0.41 * tp[e];
        cx.drawArc(
          ui.Rect.fromCircle(center: p[e], radius: rr),
          dir - 1.57,
          math.pi,
          false,
          linePaint(
              rimc.withValues(
                  alpha: (m.rim * rk * (last ? 1.1 : 0.7)).clamp(0, 1)),
              ww * 0.1 * tpm,
              cap: ui.StrokeCap.round),
        );
      }
      if (rnd.next() < 0.1 * ch / 6 && ww > 7) {
        // wet gloss
        final gp = p[im], go = (rnd.next() - 0.5) * ww * 0.5;
        final ga = rnd.range(0.3, 0.55), gw = rnd.range(0.9, 1.8);
        final a = ui.Offset(gp.dx + nx[im] * go, gp.dy + ny[im] * go);
        final b = ui.Offset(
            a.dx + ny[im] * rnd.range(2, 5), a.dy - nx[im] * rnd.range(2, 5));
        cx.drawLine(
            a,
            b,
            linePaint(const ui.Color(0xFFFFFFFF).withValues(alpha: ga), gw,
                cap: ui.StrokeCap.round));
      }
      if (m.light > 0) {
        const lx = -0.707, ly = -0.707;
        for (var sg = -1; sg <= 1; sg += 2) {
          final inc = sg * (nx[im] * lx + ny[im] * ly);
          final al = math.min(1.0, m.light * inc.abs() * 1.5);
          cx.drawPath(
            line(i0, i1, sg * ww * 0.46, 1.2, sd0 + sg),
            linePaint(
                inc > 0
                    ? ui.Color.fromRGBO(255, 255, 255, al)
                    : ui.Color.fromRGBO(25, 15, 35, al),
                inc > 0 ? 1.3 : 1.8),
          );
        }
        for (final b in bs) {
          if (b.rg == 0) continue;
          cx.drawPath(
              line(i0, i1, b.u * ww * 0.9, 1.6, b.sd, lx * 0.8, ly * 0.8),
              linePaint(ui.Color.fromRGBO(255, 255, 255, m.light * b.rg * 0.75),
                  0.9));
          cx.drawPath(
              line(i0, i1, b.u * ww * 0.9, 1.6, b.sd, -lx * 0.9, -ly * 0.9),
              linePaint(
                  ui.Color.fromRGBO(25, 15, 35, m.light * b.rg * 0.6), 0.9));
        }
      }
      if (layered) {
        // keep only what lies inside the shape's lumpy outline
        cx.saveLayer(r, ui.Paint()..blendMode = ui.BlendMode.dstIn);
        cx.drawPath(mask, ui.Paint()..color = const ui.Color(0xFF000000));
        cx.drawPath(mask, linePaint(const ui.Color(0xFF000000), maskWidth));
        cx.restore();
        cx.restore();
      }
      yield PaintStep(ch * 2.5);
    }
  }

  @override
  double fillCost(double area, {double? width, double? spacing}) =>
      20 + area / ((width ?? numbers.w) * 0.7);

  @override
  Iterable<PaintStep> fill(PaintJob j, Pts outline, Rgb colour,
      {Rgb? second,
      double? width,
      double? spacing,
      double? reach,
      double? bed,
      double? angle}) sync* {
    if (!fills) return;
    final m = numbers;
    final rnd = SeededRandom(j.nextSeed());
    final bb = boundsOf(outline);
    final path = polyPath(outline);
    final fw = width ?? m.w;
    final ang2 = angle ?? rnd.range(-0.5, 0.5);
    final fs = flowStrokes(path, bb, fw, rnd, m, ang2);
    final cx = j.canvas;
    if (math.min(bb.width, bb.height) < fw * 1.25) {
      // smaller than a fingertip: one dab
      final lp0 = polyPath(wobble(outline, 0.6, 9, rnd.below(99)));
      cx.save();
      cx.drawPath(lp0, ui.Paint()..color = colourOf(colour));
      cx.clipPath(lp0);
      cx.drawPath(
          lp0, linePaint(colourOf(mix(colour, _shade, 0.3), m.rim * 0.8), 2));
      cx.save();
      cx.translate(bb.left + bb.width * 0.36, bb.top + bb.height * 0.32);
      cx.rotate(-0.6);
      cx.drawOval(
        ui.Rect.fromCenter(
            center: ui.Offset.zero,
            width: 2 * math.max(0.7, bb.width * 0.1),
            height: 2 * math.max(0.6, bb.height * 0.07)),
        ui.Paint()..color = const ui.Color(0x73FFFFFF),
      );
      cx.restore();
      cx.restore();
      yield const PaintStep(12);
      return;
    }
    // an opaque bed, and a mask a little wider than the shape so the round stroke ends make a
    // lumpy edge without swelling it
    final lump = polyPath(wobble(outline, math.min(3.2, fw * 0.16),
        math.max(8, fw * 0.7), rnd.below(99)));
    final maskWidth = math.min(fw * 0.34, 9.0);
    cx.drawPath(lump, ui.Paint()..color = colourOf(mix(colour, _shade, 0.1)));
    yield const PaintStep(20);
    for (final f in fs) {
      var cc = vary(colour, rnd, m.dl * 1.7, m.dc);
      if (second != null && rnd.next() < 0.14) {
        cc = mix(cc, second, rnd.range(0.2, 0.5));
      }
      yield* _stroke(j, f, cc,
          w: fw * rnd.range(0.75, 1.15),
          col2: second,
          mask: lump,
          maskWidth: maskWidth,
          rk: 0.42);
    }
  }
}

/// Flow strokes for paint: they follow a slow noise field and start where the surface is bare.
List<Pts> flowStrokes(ui.Path path, ui.Rect bb, double w, SeededRandom rnd,
    MediumNumbers m, double ang) {
  bool inside(double x, double y) => path.contains(ui.Offset(x, y));
  final cs = math.max(4.0, w * 0.42);
  final gw = (bb.width / cs).ceil() + 1, gh = (bb.height / cs).ceil() + 1;
  final cov = List<int>.filled(gw * gh, 0);
  final todo = <int>[];
  final sd = rnd.below(200);
  for (var jj = 0; jj < gh; jj++) {
    for (var i = 0; i < gw; i++) {
      if (inside(bb.left + (i + 0.5) * cs, bb.top + (jj + 0.5) * cs)) {
        todo.add(jj * gw + i);
      } else {
        cov[jj * gw + i] = 2;
      }
    }
  }
  for (var i = todo.length - 1; i > 0; i--) {
    final jj = rnd.below(i + 1);
    final t = todo[i];
    todo[i] = todo[jj];
    todo[jj] = t;
  }
  void mark(double x, double y, double r) {
    final a0 = ((x - r - bb.left) / cs).floor(),
        a1 = ((x + r - bb.left) / cs).floor();
    final b0 = ((y - r - bb.top) / cs).floor(),
        b1 = ((y + r - bb.top) / cs).floor();
    for (var b = b0; b <= b1; b++) {
      for (var a = a0; a <= a1; a++) {
        if (a >= 0 && b >= 0 && a < gw && b < gh && cov[b * gw + a] == 0) {
          cov[b * gw + a] = 1;
        }
      }
    }
  }

  final out = <Pts>[];
  final sc = m.turn / math.max(60, bb.width * 0.45);
  for (var ti = 0; ti < todo.length && out.length < 420; ti++) {
    if (cov[todo[ti]] != 0) continue;
    final c = todo[ti];
    var x = bb.left + (c % gw + 0.5) * cs, y = bb.top + ((c ~/ gw) + 0.5) * cs;
    final len = rnd.range(m.fl0, m.fl1);
    const st = 4.0;
    final pts = <ui.Offset>[];
    final back = rnd.next() < 0.5 ? 0.0 : math.pi;
    var bx = x, by = y;
    for (var q = 0; q < len * 0.4 / st; q++) {
      final a2 = ang + (fbm(bx * sc, by * sc, sd) - 0.5) * 6.28 * m.turn + back;
      final nx = bx - math.cos(a2) * st, ny = by - math.sin(a2) * st;
      if (!inside(nx, ny)) break;
      bx = nx;
      by = ny;
    }
    x = bx;
    y = by;
    for (var q = 0; q < len / st; q++) {
      pts.add(ui.Offset(x, y));
      mark(x, y, w * m.cov);
      final a3 = ang + (fbm(x * sc, y * sc, sd) - 0.5) * 6.28 * m.turn + back;
      final nx2 = x + math.cos(a3) * st, ny2 = y + math.sin(a3) * st;
      if (!inside(nx2, ny2)) break;
      x = nx2;
      y = ny2;
    }
    if (pts.length >= 2) {
      out.add(pts);
    } else {
      cov[c] = 1;
      if (pts.length == 1) {
        out.add([ui.Offset(x - w * 0.2, y), ui.Offset(x + w * 0.2, y + 1)]);
      }
    }
  }
  return out;
}
