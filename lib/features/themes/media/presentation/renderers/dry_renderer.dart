// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../domain/seeded.dart';
import '../geometry.dart';
import '../media_painter.dart';

class _Bundle {
  _Bundle(this.off, this.w, this.a, this.sd, this.c);
  final double off, w, a;
  final int sd;
  final Rgb c;
}

/// The dry media (design system section 4), carried over from the look check stroke for stroke:
/// a line is a bundle of thin lines drawn chunk by chunk, each chunk bitten by the paper's
/// tooth; a fill is a grainy tonal bed with loose zigzag strokes in wrist-sized patches on top.
abstract class DryRenderer extends MediaPainter {
  DryRenderer(super.medium);

  @override
  Iterable<PaintStep> stroke(PaintJob job, Pts points, Rgb colour,
          {double? width,
          double? opacity,
          double grainFactor = 1,
          double glow = 1}) =>
      _stroke(job, points, colour,
          w: width, a: opacity, grainFactor: grainFactor);

  Iterable<PaintStep> _stroke(
    PaintJob j,
    Pts pts,
    Rgb col, {
    double? w,
    int? n,
    double? a,
    bool fillStroke = false,
    int? chunk,
    bool batch = false,
    double grainFactor = 1,
  }) sync* {
    final m = numbers;
    final rnd = SeededRandom(j.nextSeed());
    final ww = w ?? m.w;
    final p = resample(pts, 2);
    final np = p.length;
    if (np < 2) return;
    final nb = n ?? m.n;
    final bs = <_Bundle>[];
    for (var k = 0; k < nb; k++) {
      final off = rnd.gauss() * ww * 0.5;
      final bw = rnd.range(m.bw0, m.bw1) * (w != null ? w / m.w : 1);
      final ba = rnd.range(0.5, 1);
      final sd = rnd.below(999);
      bs.add(_Bundle(off, bw, ba, sd, vary(col, rnd, m.dl, 0.02)));
    }
    final pa = a ?? m.a;
    final ps = rnd.below(999);
    final pr = List<double>.filled(np, 0);
    for (var i = 0; i < np; i++) {
      final t = i / (np - 1);
      final tap = fillStroke
          ? 1.0
          : math.min(1.0, 0.45 + t * np / 5) *
              math.min(1.0, 0.5 + (1 - t) * np / 7);
      pr[i] = tap *
          (1 - m.press + m.press * 2 * fbm(i * 2 / 46, ps * 0.13, ps & 255));
    }
    final nx = List<double>.filled(np, 0), ny = List<double>.filled(np, 0);
    for (var i = 0; i < np; i++) {
      final a0 = p[math.max(0, i - 1)], b0 = p[math.min(np - 1, i + 1)];
      final dx = b0.dx - a0.dx, dy = b0.dy - a0.dy;
      var l = math.sqrt(dx * dx + dy * dy);
      if (l == 0) l = 1;
      nx[i] = -dy / l;
      ny[i] = dx / l;
    }
    final ch = chunk ?? (j.animated ? 3 : 8);
    final pad = ww + 4;
    j.penColour = col;
    for (var i0 = 0; i0 < np - 1; i0 += ch) {
      final i1 = math.min(np - 1, i0 + ch);
      final r = j.clip(boundsOf(p, i0, i1), pad);
      if (r.width <= 0 || r.height <= 0) {
        if (!batch) yield PaintStep((i1 - i0) * 2);
        continue;
      }
      j.pen = p[i1];
      final cx = j.canvas;
      if (!batch) cx.saveLayer(r, ui.Paint());
      final pm = pr[(i0 + i1) >> 1];
      for (final b in bs) {
        final dr = fbm(i0 * 0.02, b.sd.toDouble(), b.sd & 255);
        if (dr < 0.3 - pm * 0.3) continue;
        final path = ui.Path();
        for (var i = i0; i <= i1; i++) {
          final of = b.off * (0.8 + 0.4 * pr[i]) +
              (valueNoise(i * 0.11, b.sd.toDouble(), 7) - 0.5) * 1.6;
          final x = p[i].dx + nx[i] * of, y = p[i].dy + ny[i] * of;
          if (i == i0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        cx.drawPath(
            path,
            linePaint(colourOf(b.c, math.min(1, pa * b.a * (0.45 + 0.75 * pm))),
                b.w * (0.7 + 0.5 * pm)));
      }
      if (batch) continue;
      cx.drawRect(
          r,
          erasePaint(
              j.grain(m.grain, 0.5), m.g * (1.25 - 0.6 * pm) * grainFactor));
      if (m.g > 0.5) {
        cx.drawRect(r, erasePaint(j.grain('blotch', 0.5, 40), m.g * 0.35));
      }
      cx.restore();
      yield PaintStep((i1 - i0) * 2);
    }
  }

  @override
  double fillCost(double area, {double? width, double? spacing}) =>
      40 + area / (spacing ?? numbers.fsp) * 0.42;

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
    // a grainy tonal bed carries most of the colour; loose strokes in wrist-sized patches sit
    // on top
    final r = j.clip(bb, 8);
    final ep = polyPath(wobble(outline, m.wob * 1.3, 24, rnd.below(999)));
    final cx = j.canvas;
    if (r.width > 0 && r.height > 0) {
      cx.saveLayer(
          r, ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, bed ?? m.bed));
      cx.drawPath(ep, ui.Paint()..color = colourOf(colour));
    }
    final big = math.max(bb.width, bb.height);
    for (var k = 0; k < 16; k++) {
      // the draws are made whether or not the bed is on the canvas, so the sequence stays
      final gx = bb.left + rnd.next() * bb.width,
          gy = bb.top + rnd.next() * bb.height;
      final gr = rnd.range(0.08, 0.3) * big;
      final ga = rnd.range(0.15, 0.5);
      if (r.width <= 0 || r.height <= 0) continue;
      cx.drawRect(
        r,
        ui.Paint()
          ..blendMode = ui.BlendMode.dstOut
          ..shader = ui.Gradient.radial(ui.Offset(gx, gy), math.max(0.01, gr), [
            ui.Color.fromRGBO(0, 0, 0, ga),
            const ui.Color(0x00000000),
          ]),
      );
    }
    if (r.width > 0 && r.height > 0) {
      cx.drawRect(
          r, erasePaint(j.grain(m.grain, 0.5), math.min(1, m.g * 1.05)));
      cx.drawRect(r, erasePaint(j.grain('blotch', 0.5, 40), 0.4));
      cx.drawPath(
        ep,
        erasePaint(j.grain('coarse', 1.1, 77), 0.95)
          ..style = ui.PaintingStyle.stroke
          ..strokeJoin = ui.StrokeJoin.round
          ..strokeWidth = m.fw > 6 ? 7 : 4,
      );
      cx.drawPath(
        ep,
        erasePaint(j.grain('blotch', 0.22, 31), 0.6)
          ..style = ui.PaintingStyle.stroke
          ..strokeJoin = ui.StrokeJoin.round
          ..strokeWidth = m.fw > 6 ? 14 : 7,
      );
      cx.restore();
    }
    yield const PaintStep(40);
    final a0 = angle ?? rnd.range(-1.2, -0.5);
    for (var ly = 0; ly < m.layers; ly++) {
      final sp2 = (spacing ?? m.fsp) * (ly > 0 ? 1.6 : 1);
      final zs = zigzagPatches(path, bb, sp2, rnd,
          a0 + ly * rnd.range(0.5, 1.2), 0.6, reach ?? m.reach);
      for (final zz in zs) {
        if (ly > 0 && rnd.next() < 0.35) continue;
        final z = wobble(zz, m.wob * 0.9, 26, rnd.below(999));
        j.pen = z.last;
        final zr = j.clip(boundsOf(z), m.fw + 8);
        final cx2 = j.canvas;
        final sw = m.fw * rnd.range(0.8, 1.15),
            sa = m.fa * (ly > 0 ? 0.7 : 1) * rnd.range(0.7, 1.2);
        if (zr.width > 0 && zr.height > 0) {
          cx2.saveLayer(zr, ui.Paint());
          for (final _ in _stroke(
              j, z, ly > 0 && second != null ? second : colour,
              w: sw,
              a: sa,
              fillStroke: true,
              chunk: 14,
              n: math.max(3, (m.n * 0.6).round()),
              batch: true)) {}
          cx2.drawRect(
              zr, erasePaint(j.grain(m.grain, 0.5), math.min(1, m.g * 0.95)));
          cx2.drawRect(zr, erasePaint(j.grain('blotch', 0.5, 40), m.g * 0.35));
          cx2.restore();
        }
        yield PaintStep(lengthOf(z) * 0.25);
      }
    }
  }
}

/// Coloured pencil, filled (the kids' medium): a fill in two passes through the paper's tooth.
final class ColouredPencilRenderer extends DryRenderer {
  ColouredPencilRenderer(super.medium);

  @override
  double? get secondPassOpacity => numbers.a * 0.6;
}

/// Graphite (the grown-ups' medium): the same pencil, pressed lighter; line only, or with soft
/// shading through the tooth when its definition shades.
final class GraphiteRenderer extends DryRenderer {
  GraphiteRenderer(super.medium);

  @override
  double? get secondPassOpacity => numbers.a * 0.6;
}

/// Zigzag colouring in wrist-sized patches: each patch has its own direction and bow, the hand
/// never lifts inside a patch.
List<Pts> zigzagPatches(ui.Path path, ui.Rect bb, double sp, SeededRandom rnd,
    double ang, double spread, double maxL) {
  bool inside(double x, double y) => path.contains(ui.Offset(x, y));
  final cs = math.max(4.0, sp * 1.3);
  final gw = (bb.width / cs).ceil() + 1, gh = (bb.height / cs).ceil() + 1;
  final cov = List<int>.filled(gw * gh, 0);
  final todo = <int>[];
  for (var jj = 0; jj < gh; jj++) {
    for (var i = 0; i < gw; i++) {
      if (inside(bb.left + (i + 0.5) * cs, bb.top + (jj + 0.5) * cs)) {
        todo.add(jj * gw + i);
      } else {
        cov[jj * gw + i] = 2;
      }
    }
  }
  void mark(double x, double y) {
    final a0 = ((x - bb.left) / cs).floor(), b0 = ((y - bb.top) / cs).floor();
    for (var b = b0 - 1; b <= b0 + 1; b++) {
      for (var a = a0 - 1; a <= a0 + 1; a++) {
        if (a >= 0 && b >= 0 && a < gw && b < gh && cov[b * gw + a] == 0) {
          cov[b * gw + a] = 1;
        }
      }
    }
  }

  final keys = {
    for (final c in todo) c: (c % gw + (c ~/ gw) * 0.6) + (rnd.next() - 0.5) * 6
  };
  todo.sort((a, b) => keys[a]!.compareTo(keys[b]!));
  final out = <Pts>[];
  var guard = 0, ti = 0;
  while (guard++ < 260) {
    while (ti < todo.length && cov[todo[ti]] != 0) {
      ti++;
    }
    if (ti >= todo.length) break;
    final c = todo[ti];
    final sx = bb.left + (c % gw + 0.5) * cs,
        sy = bb.top + ((c ~/ gw) + 0.5) * cs;
    final th = ang + rnd.gauss() * spread;
    final dx = math.cos(th), dy = math.sin(th), px = -dy, py = dx;
    final bow = rnd.gauss() * 0.16, half = rnd.range(0.55, 1) * maxL * 0.5;
    final lines = <List<ui.Offset>>[];
    for (var dir = -1; dir <= 1; dir += 2) {
      var miss = 0;
      for (var k = (dir < 0 ? 1 : 0); k < 70; k++) {
        final off = dir * k * sp * (1 + rnd.gauss() * 0.3);
        var cxp = sx + px * off, cyp = sy + py * off;
        var t0 = 0.0, t1 = 0.0;
        final st = sp * 0.9;
        if (!inside(cxp, cyp)) {
          var found = false;
          for (var q = st; q < half; q += st) {
            if (inside(cxp + dx * q, cyp + dy * q)) {
              cxp += dx * q;
              cyp += dy * q;
              found = true;
              break;
            }
            if (inside(cxp - dx * q, cyp - dy * q)) {
              cxp -= dx * q;
              cyp -= dy * q;
              found = true;
              break;
            }
          }
          if (!found) {
            if (++miss > 1) break;
            continue;
          }
        }
        while (
            t1 < half && inside(cxp + dx * (t1 + st), cyp + dy * (t1 + st))) {
          t1 += st;
        }
        while (
            t0 < half && inside(cxp - dx * (t0 + st), cyp - dy * (t0 + st))) {
          t0 += st;
        }
        if (t0 + t1 < st * 1.5) {
          if (++miss > 2) break;
          continue;
        }
        final e0 = t0 * (rnd.next() < 0.3 ? rnd.range(0.7, 1) : 1) +
            rnd.range(-1.5, 1.2) * sp * 0.7;
        final e1 = t1 * (rnd.next() < 0.3 ? rnd.range(0.7, 1) : 1) +
            rnd.range(-1.5, 1.2) * sp * 0.7;
        final a = ui.Offset(cxp - dx * e0, cyp - dy * e0),
            b = ui.Offset(cxp + dx * e1, cyp + dy * e1);
        for (var m2 = -t0; m2 <= t1; m2 += cs * 0.8) {
          mark(cxp + dx * m2, cyp + dy * m2);
        }
        if (dir < 0) {
          lines.insert(0, [a, b]);
        } else {
          lines.add([a, b]);
        }
        if (off.abs() > maxL * rnd.range(0.5, 0.9)) break;
      }
    }
    if (lines.isEmpty) {
      cov[c] = 1;
      continue;
    }
    final z = <ui.Offset>[];
    final flip = rnd.next() < 0.5;
    for (var k = 0; k < lines.length; k++) {
      var a2 = lines[k][0], b2 = lines[k][1];
      if ((k.isEven) != flip) {
        final t = a2;
        a2 = b2;
        b2 = t;
      }
      final len = (b2 - a2).distance;
      final nn = math.max(2, (len / 6).round());
      for (var u = 0; u <= nn; u++) {
        final f = u / nn, bw2 = math.sin(f * math.pi) * bow * len;
        z.add(ui.Offset(a2.dx + (b2.dx - a2.dx) * f + px * bw2,
            a2.dy + (b2.dy - a2.dy) * f + py * bw2));
      }
    }
    cov[c] = 1;
    if (z.length > 2) out.add(z);
  }
  return out;
}
