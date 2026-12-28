// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import '../domain/seeded.dart';

// The painter's geometry and colour helpers (carried over from the look check's `kz/base.dart`):
// polylines sampled from path data, resampled, wobbled by seeded noise.

typedef Pts = List<ui.Offset>;

/// A colour as red, green, blue in 0 to 255 (fractions kept while it is varied and mixed).
typedef Rgb = List<double>;

Rgb rgbOf(int argb) => [
      ((argb >> 16) & 0xFF).toDouble(),
      ((argb >> 8) & 0xFF).toDouble(),
      (argb & 0xFF).toDouble(),
    ];

ui.Color colourOf(Rgb c, [double alpha = 1]) => ui.Color.fromARGB(
    (alpha.clamp(0.0, 1.0) * 255).round(),
    c[0].floor(),
    c[1].floor(),
    c[2].floor());

double _clamp255(double v) => v < 0 ? 0 : (v > 255 ? 255 : v);

/// [c] with its lightness varied by [dl] and its warmth by [dc].
Rgb vary(Rgb c, SeededRandom rnd, double dl, double dc) {
  final l = 1 + rnd.gauss() * dl, k = rnd.gauss() * dc * 255;
  return [
    _clamp255(c[0] * l + k),
    _clamp255(c[1] * l),
    _clamp255(c[2] * l - k)
  ];
}

Rgb mix(Rgb a, Rgb b, double t) => [
      a[0] + (b[0] - a[0]) * t,
      a[1] + (b[1] - a[1]) * t,
      a[2] + (b[2] - a[2]) * t
    ];

const Rgb white = [255, 255, 255];

final _token = RegExp(r'[MLCQSZz]|-?\d*\.?\d+(?:e-?\d+)?');
final _command = RegExp(r'^[MLCQSZz]$');
final _subpath = RegExp('(?=M)');
final Map<String, List<Pts>> _sampled = {};

/// Samples path data (absolute M L C Q S Z) into one polyline per subpath, a point every
/// [step] units. Kept per path and step: the same icon is sampled once.
List<Pts> samplePath(String d, double step) {
  final key = '$d|$step';
  final hit = _sampled[key];
  if (hit != null) return hit;
  final out = <Pts>[];
  for (final sub in d.split(_subpath)) {
    final sd = sub.trim();
    if (sd.isEmpty) continue;
    final path = _parse(sd);
    for (final m in path.computeMetrics()) {
      final len = m.length;
      final n = math.max(1, (len / step).ceil());
      final pts = <ui.Offset>[];
      for (var i = 0; i <= n; i++) {
        final t = m.getTangentForOffset(len * i / n);
        if (t != null) pts.add(t.position);
      }
      if (pts.length > 1) out.add(pts);
    }
  }
  if (_sampled.length > 600) _sampled.clear();
  _sampled[key] = out;
  return out;
}

ui.Path _parse(String d) {
  final p = ui.Path();
  final t = _token.allMatches(d).map((m) => m.group(0)!).toList();
  var i = 0;
  var cmd = 'M';
  double cx = 0, cy = 0, px = 0, py = 0;
  double num() => i < t.length ? (double.tryParse(t[i++]) ?? 0) : 0;
  while (i < t.length) {
    final s = t[i];
    if (_command.hasMatch(s)) {
      cmd = s;
      i++;
      if (cmd == 'Z' || cmd == 'z') {
        p.close();
        continue;
      }
    }
    switch (cmd) {
      case 'M':
        cx = num();
        cy = num();
        p.moveTo(cx, cy);
        px = cx;
        py = cy;
        cmd = 'L';
      case 'L':
        cx = num();
        cy = num();
        p.lineTo(cx, cy);
        px = cx;
        py = cy;
      case 'C':
        final x1 = num(), y1 = num(), x2 = num(), y2 = num();
        cx = num();
        cy = num();
        p.cubicTo(x1, y1, x2, y2, cx, cy);
        px = x2;
        py = y2;
      case 'S':
        final x1 = 2 * cx - px, y1 = 2 * cy - py;
        final x2 = num(), y2 = num();
        cx = num();
        cy = num();
        p.cubicTo(x1, y1, x2, y2, cx, cy);
        px = x2;
        py = y2;
      case 'Q':
        final x1 = num(), y1 = num();
        cx = num();
        cy = num();
        p.quadraticBezierTo(x1, y1, cx, cy);
        px = cx;
        py = cy;
      default:
        i++;
    }
  }
  return p;
}

Pts transformed(Pts pts, double sx, double sy, double ox, double oy) => [
      for (final p in pts) ui.Offset(p.dx * sx + ox, p.dy * sy + oy),
    ];

/// The points of a flat x, y list.
Pts ptsOf(List<double> xy) => [
      for (var i = 0; i + 1 < xy.length; i += 2) ui.Offset(xy[i], xy[i + 1]),
    ];

/// [pts] with a point every [step] along it.
Pts resample(Pts pts, double step) {
  final o = <ui.Offset>[pts[0]];
  var acc = 0.0;
  for (var i = 1; i < pts.length; i++) {
    final a = pts[i - 1], b = pts[i];
    final dx = b.dx - a.dx, dy = b.dy - a.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len == 0) continue;
    var t = step - acc;
    while (t <= len) {
      o.add(ui.Offset(a.dx + dx * t / len, a.dy + dy * t / len));
      t += step;
    }
    acc = len - (t - step);
  }
  final z = pts.last, y = o.last;
  if ((z.dx - y.dx).abs() + (z.dy - y.dy).abs() > 0.3) o.add(z);
  return o;
}

/// [pts] pushed off its line by seeded noise: at most [amp] points, in waves about [wl] long.
Pts wobble(Pts pts, double amp, double wl, int seed) {
  if (amp == 0) return pts;
  final o = <ui.Offset>[];
  var len = 0.0;
  for (var i = 0; i < pts.length; i++) {
    if (i > 0) len += (pts[i] - pts[i - 1]).distance;
    o.add(
      ui.Offset(
        pts[i].dx + (fbm(len / wl, seed * 0.37, seed & 255) - 0.5) * 2 * amp,
        pts[i].dy +
            (fbm(len / wl, seed * 0.71 + 9, (seed + 77) & 255) - 0.5) * 2 * amp,
      ),
    );
  }
  return o;
}

ui.Path polyPath(Pts pts) => ui.Path()..addPolygon(pts, true);

ui.Path openPath(Pts pts, [int from = 0, int? to]) {
  final end = to ?? pts.length - 1;
  final p = ui.Path()..moveTo(pts[from].dx, pts[from].dy);
  for (var i = from + 1; i <= end; i++) {
    p.lineTo(pts[i].dx, pts[i].dy);
  }
  return p;
}

ui.Rect boundsOf(Pts pts, [int from = 0, int? to]) {
  var a = 1e9, b = 1e9, c = -1e9, d = -1e9;
  final end = to ?? pts.length - 1;
  for (var i = from; i <= end; i++) {
    final p = pts[i];
    if (p.dx < a) a = p.dx;
    if (p.dy < b) b = p.dy;
    if (p.dx > c) c = p.dx;
    if (p.dy > d) d = p.dy;
  }
  return ui.Rect.fromLTRB(a, b, c, d);
}

double lengthOf(Pts pts) {
  var len = 0.0;
  for (var i = 1; i < pts.length; i++) {
    len += (pts[i] - pts[i - 1]).distance;
  }
  return len;
}

double areaOf(Pts p) {
  var a = 0.0;
  for (var i = 0, j = p.length - 1; i < p.length; j = i++) {
    a += (p[j].dx + p[i].dx) * (p[j].dy - p[i].dy);
  }
  return (a / 2).abs();
}
