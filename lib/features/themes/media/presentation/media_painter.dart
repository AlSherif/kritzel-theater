// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../definitions/definitions_model.dart';
import '../domain/medium_numbers.dart';
import '../domain/seeded.dart';
import 'geometry.dart';
import 'renderers/dry_renderer.dart';
import 'renderers/finger_paint_renderer.dart';
import 'renderers/neon_renderer.dart';
import 'tooth.dart';

/// One step of painting: a small piece drawn on the job's canvas, worth [cost] points of line,
/// or a [pause] in milliseconds while the pen lifts and travels [to] the next stroke's start.
/// A painter is a lazy sequence of steps, so the caller can draw at a set pace or all at once.
final class PaintStep {
  const PaintStep(this.cost)
      : pause = 0,
        to = null;
  const PaintStep.pause(this.pause, [this.to]) : cost = 0;

  final double cost;
  final double pause;
  final ui.Offset? to;
}

/// What one element needs while it is painted: its size, its seeded numbers, the tooth, and the
/// canvas of the moment ([canvas] changes from frame to frame while an element draws in).
final class PaintJob {
  PaintJob(this.width, this.height, this.seed, this.tooth)
      : random = SeededRandom(seed) {
    grainShift = [
      random.range(0, 300),
      random.range(0, 300),
      random.range(0, 360)
    ];
  }

  final double width, height;
  final int seed;
  final PaperTooth tooth;
  final SeededRandom random;

  /// Where this element's grain lies: shifted and turned, so no two elements share a pattern.
  late final List<double> grainShift;
  late ui.Canvas canvas;

  /// Drawing in (small steps, pen lifts) or all at once.
  bool animated = false;

  /// The pace, in points of line a second.
  double pace = 170;

  /// Where the pen is and its colour, for the pen tip.
  ui.Offset? pen;
  Rgb? penColour;

  final Map<String, ui.Shader> _shaders = {};

  /// A sub-seed for the next thing painted.
  int nextSeed() => random.below(1e9);

  ui.Shader grain(String kind, double scale, [double shift = 0]) =>
      _shaders['$kind|$scale|$shift'] ??= tooth.shader(kind, scale,
          grainShift[0] + shift, grainShift[1], grainShift[2] + shift);

  /// [r] grown by [pad] and cut to the element.
  ui.Rect clip(ui.Rect r, double pad) => ui.Rect.fromLTRB(
        math.max(0, (r.left - pad).floorToDouble()),
        math.max(0, (r.top - pad).floorToDouble()),
        math.min(width, (r.right + pad).ceilToDouble()),
        math.min(height, (r.bottom + pad).ceilToDouble()),
      );
}

ui.Paint linePaint(ui.Color c, double width,
        {ui.StrokeCap cap = ui.StrokeCap.butt, ui.BlendMode? blend}) =>
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeJoin = ui.StrokeJoin.round
      ..strokeCap = cap
      ..strokeWidth = width
      ..color = c
      ..isAntiAlias = true
      ..blendMode = blend ?? ui.BlendMode.srcOver;

/// Bites what is on the layer through the tooth [s].
ui.Paint erasePaint(ui.Shader s, double alpha) => ui.Paint()
  ..shader = s
  ..color = ui.Color.fromARGB((alpha.clamp(0.0, 1.0) * 255).round(), 0, 0, 0)
  ..blendMode = ui.BlendMode.dstOut;

/// The painter of one medium (plan media-painter, T3): how a line and a fill are painted. One
/// class per renderer; a medium's numbers come from its definition.
abstract class MediaPainter {
  MediaPainter(this.medium) : numbers = MediumNumbers(medium);

  /// The painter for [medium]'s renderer.
  factory MediaPainter.of(MediumDefinition medium) => switch (medium.renderer) {
        MediumRenderer.fingerPaint => FingerPaintRenderer(medium),
        MediumRenderer.colouredPencil => ColouredPencilRenderer(medium),
        MediumRenderer.graphite => GraphiteRenderer(medium),
        MediumRenderer.neon => NeonRenderer(medium),
      };

  final MediumDefinition medium;
  final MediumNumbers numbers;

  /// Whether fills are painted at all (neon and the line-only graphite draw lines only).
  bool get fills => numbers.fills;

  /// The opacity of a line gone over a second time, or null for the medium's own.
  double? get secondPassOpacity => null;

  /// A line along [points] in [colour]: [width] overrides the medium's own width, [opacity] its
  /// opacity, [grainFactor] scales the tooth's bite, [glow] the neon glow.
  Iterable<PaintStep> stroke(PaintJob job, Pts points, Rgb colour,
      {double? width,
      double? opacity,
      double grainFactor = 1,
      double glow = 1});

  /// The closed shape [outline] filled in [colour]; a second colour is mixed in where the
  /// medium does that. Nothing for a medium without fills.
  Iterable<PaintStep> fill(PaintJob job, Pts outline, Rgb colour,
      {Rgb? second,
      double? width,
      double? spacing,
      double? reach,
      double? bed,
      double? angle});

  /// A rough guess of a fill's cost in points of line, for the pace of an icon.
  double fillCost(double area, {double? width, double? spacing}) => 0;
}
