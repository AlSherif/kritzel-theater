// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import '../geometry.dart';
import '../media_painter.dart';

/// Neon (the teens' medium; design system section 4): a tube with a hot core and a glow made of
/// three wider strokes laid on with `plus` (plan Decision 2: no blur filter, as soft at the edge
/// and much cheaper). It paints no fills.
final class NeonRenderer extends MediaPainter {
  NeonRenderer(super.medium);

  /// The glow's strokes, widest first: opacity and width as a multiple of the tube's.
  static const _glow = [(0.035, 6.0), (0.07, 3.4), (0.14, 2.0)];

  @override
  Iterable<PaintStep> stroke(PaintJob j, Pts points, Rgb colour,
      {double? width,
      double? opacity,
      double grainFactor = 1,
      double glow = 1}) sync* {
    final ww = width ?? numbers.w;
    final p = resample(points, 3);
    final np = p.length;
    if (np < 2) return;
    const ch = 5;
    j.penColour = colour;
    final core = colourOf(mix(colour, white, 0.72), 0.9);
    final glows = _glow.sublist(_glow.length - numbers.glowStrokes);
    for (var i0 = 0; i0 < np - 1; i0 += ch) {
      final i1 = math.min(np - 1, i0 + ch);
      j.pen = p[i1];
      final cx = j.canvas;
      final cap =
          (i0 == 0 || i1 == np - 1) ? ui.StrokeCap.round : ui.StrokeCap.butt;
      final tr = openPath(p, i0, i1);
      for (final (alpha, wide) in glows) {
        cx.drawPath(
            tr,
            linePaint(colourOf(colour, alpha * glow), ww * wide,
                cap: cap, blend: ui.BlendMode.plus));
      }
      if (j.animated) {
        for (var q = i0; q < i1; q++) {
          final c2 =
              (q == 0 || q == np - 2) ? ui.StrokeCap.round : ui.StrokeCap.butt;
          j.canvas.drawLine(
              p[q], p[q + 1], linePaint(colourOf(colour, 0.96), ww, cap: c2));
          j.canvas.drawPath(openPath(p, q > 0 ? q - 1 : q, q + 1),
              linePaint(core, ww * 0.36, cap: c2));
          j.pen = p[q + 1];
          yield const PaintStep(3);
        }
        continue;
      }
      cx.drawPath(tr, linePaint(colourOf(colour, 0.96), ww, cap: cap));
      cx.drawPath(tr, linePaint(core, ww * 0.36, cap: cap));
      yield const PaintStep(ch * 3.0);
    }
  }

  @override
  Iterable<PaintStep> fill(PaintJob job, Pts outline, Rgb colour,
          {Rgb? second,
          double? width,
          double? spacing,
          double? reach,
          double? bed,
          double? angle}) =>
      const [];
}
