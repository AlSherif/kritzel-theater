// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'drawable.dart';

// The icon path format (plan media-painter, T3; the look check's `kz/icons_data.dart`): an icon
// is parts separated by `;`, each `<flags> <path>` in a 48 box.
//   flags: f<n> fill with palette colour n · s<n> line with palette colour n · w<n> line weight
//          (0 to 4: 0.6, 1, 1.5, 2, 2.6) · x1 keep the line where the medium leaves outlines
//          out · m1 draw the line with the fill's medium
//   path:  SVG path data with absolute M L C Q S Z, and the shorthands @c x y r (circle),
//          @e x y a b (ellipse), @r x y w h r (rounded rectangle), @g x y r1 r2 n (gear).

/// What [readIconPath] made of an icon's text: the drawable and what it had to skip (ADR-0026:
/// reported, never silently dropped).
final class IconPathReading {
  const IconPathReading(this.drawable, this.problems);

  final DrawablePath drawable;
  final List<String> problems;
}

const _weights = [0.6, 1.0, 1.5, 2.0, 2.6];
final _segment = RegExp(r'^([a-z0-9]+)\s+(.*)$', caseSensitive: false);
final _flag = RegExp(r'([a-z])(\d)', caseSensitive: false);
final _pathOk = RegExp(r'^[MLCQSZz\d\s.,eE+-]+$');

/// Reads an icon in the icon path format. A part that can't be read is skipped and named in the
/// problems; a flag this version doesn't know is ignored and named too.
IconPathReading readIconPath(String data,
    {double box = 48, bool logo = false}) {
  final parts = <PathPart>[];
  final problems = <String>[];
  for (var seg in data.split(';')) {
    seg = seg.trim();
    if (seg.isEmpty) continue;
    final m = _segment.firstMatch(seg);
    if (m == null) {
      problems.add('part without flags: "$seg"');
      continue;
    }
    var fill = -1, line = -1, weight = 1.0, keep = false, inFill = false;
    final flags = m[1]!;
    var known = 0;
    for (final q in _flag.allMatches(flags)) {
      final v = int.parse(q[2]!);
      known += q[0]!.length;
      switch (q[1]) {
        case 'f':
          fill = v;
        case 's':
          line = v;
        case 'w':
          weight = v < _weights.length ? _weights[v] : 1;
        case 'm':
          inFill = v != 0;
        case 'x':
          keep = v != 0;
        default:
          problems.add('unknown flag "${q[0]}" in "$flags"');
      }
    }
    if (known != flags.length) {
      problems.add('unreadable flags "$flags"');
      continue;
    }
    final path = expandPathShorthands(m[2]!);
    if (!_pathOk.hasMatch(path) || !path.trimLeft().startsWith('M')) {
      problems.add('unreadable path in part "$flags"');
      continue;
    }
    if (fill < 0 && line < 0) {
      problems.add('part "$flags" has neither a fill nor a line');
      continue;
    }
    parts.add(PathPart(path,
        fill: fill,
        line: line,
        weight: weight,
        keepLine: keep,
        lineInFillMedium: inFill));
  }
  return IconPathReading(
      DrawablePath(parts, boxWidth: box, boxHeight: box, logo: logo), problems);
}

String _f(double v) => v.toString();

/// Replaces the shorthands `@c`, `@e`, `@r` and `@g` in path data by plain path commands. A
/// shorthand with a number that is none (`1.2.3`, `.`) is left as written: the `@` then fails
/// the reader's path check, and the part is reported, never thrown.
String expandPathShorthands(String d) {
  d = d.replaceAllMapped(
      RegExp(r'@c (\d+(?:\.\d+)?) (\d+(?:\.\d+)?) (\d+(?:\.\d+)?)(?![\d.])'),
      (m) {
    final x = double.parse(m[1]!), y = double.parse(m[2]!);
    final r = double.parse(m[3]!);
    return _ellipse(x, y, r, r);
  });
  d = d.replaceAllMapped(
      RegExp(
          r'@e (\d+(?:\.\d+)?) (\d+(?:\.\d+)?) (\d+(?:\.\d+)?) (\d+(?:\.\d+)?)(?![\d.])'),
      (m) {
    return _ellipse(double.parse(m[1]!), double.parse(m[2]!),
        double.parse(m[3]!), double.parse(m[4]!));
  });
  d = d.replaceAllMapped(
      RegExp(
          r'@r (\d+(?:\.\d+)?) (\d+(?:\.\d+)?) (\d+(?:\.\d+)?) (\d+(?:\.\d+)?) (\d+(?:\.\d+)?)(?![\d.])'),
      (m) {
    final x = double.parse(m[1]!),
        y = double.parse(m[2]!),
        w = double.parse(m[3]!),
        h = double.parse(m[4]!),
        r = double.parse(m[5]!);
    if (r == 0) {
      return 'M${_f(x)} ${_f(y)} L${_f(x + w)} ${_f(y)} L${_f(x + w)} ${_f(y + h)} '
          'L${_f(x)} ${_f(y + h)} Z';
    }
    return 'M${_f(x + r)} ${_f(y)} L${_f(x + w - r)} ${_f(y)} '
        'Q${_f(x + w)} ${_f(y)} ${_f(x + w)} ${_f(y + r)} L${_f(x + w)} ${_f(y + h - r)} '
        'Q${_f(x + w)} ${_f(y + h)} ${_f(x + w - r)} ${_f(y + h)} L${_f(x + r)} ${_f(y + h)} '
        'Q${_f(x)} ${_f(y + h)} ${_f(x)} ${_f(y + h - r)} L${_f(x)} ${_f(y + r)} '
        'Q${_f(x)} ${_f(y)} ${_f(x + r)} ${_f(y)} Z';
  });
  d = d.replaceAllMapped(
      RegExp(
          r'@g (\d+(?:\.\d+)?) (\d+(?:\.\d+)?) (\d+(?:\.\d+)?) (\d+(?:\.\d+)?) (\d+)(?![\d.])'),
      (m) {
    final x = double.parse(m[1]!),
        y = double.parse(m[2]!),
        r1 = double.parse(m[3]!),
        r2 = double.parse(m[4]!);
    final n = int.tryParse(m[5]!) ?? 0;
    // a gear has 3 to 64 teeth; anything else stays as written and fails the path check
    if (n < 3 || n > 64) return m[0]!;
    final st = math.pi * 2 / n;
    final s = StringBuffer();
    for (var i = 0; i < n; i++) {
      final a = i * st;
      var j = 0;
      for (final q in [
        [r2, -0.27],
        [r1, -0.16],
        [r1, 0.16],
        [r2, 0.27],
      ]) {
        s.write(i == 0 && j == 0 ? 'M' : ' L');
        s.write(
            '${(x + math.cos(a + q[1] * st * 1.8) * q[0]).toStringAsFixed(1)} '
            '${(y + math.sin(a + q[1] * st * 1.8) * q[0]).toStringAsFixed(1)}');
        j++;
      }
    }
    return '$s Z';
  });
  return d;
}

String _ellipse(double x, double y, double a, double b) {
  final k = a * 0.5523, l = b * 0.5523;
  return 'M${_f(x + a)} ${_f(y)} '
      'C${_f(x + a)} ${_f(y + l)} ${_f(x + k)} ${_f(y + b)} ${_f(x)} ${_f(y + b)} '
      'C${_f(x - k)} ${_f(y + b)} ${_f(x - a)} ${_f(y + l)} ${_f(x - a)} ${_f(y)} '
      'C${_f(x - a)} ${_f(y - l)} ${_f(x - k)} ${_f(y - b)} ${_f(x)} ${_f(y - b)} '
      'C${_f(x + k)} ${_f(y - b)} ${_f(x + a)} ${_f(y - l)} ${_f(x + a)} ${_f(y)} Z';
}
