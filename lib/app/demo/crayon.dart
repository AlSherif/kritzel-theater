// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui';

/// The paper colour of the demo drawings.
const Color paperColor = Color(0xFFFBF6EA);

/// A small seeded crayon toolkit for childlike drawings on a [Canvas]: wobbly strokes, scribble
/// fills and paper.
///
/// Deterministic: the same seed and the same calls give the same picture. All lengths are in
/// the canvas's current units, so a painter can scale the canvas to a design box first.
class Crayon {
  Crayon(this.canvas, {int seed = 0}) : _random = math.Random(seed);

  final Canvas canvas;
  final math.Random _random;

  /// How far a stroke strays from its path, perpendicular to it.
  static const double _wobble = 0.45;

  /// Distance between two sample points of a stroke.
  static const double _step = 1.2;

  /// A random value in [min, max).
  double _between(double min, double max) =>
      min + _random.nextDouble() * (max - min);

  /// Draws [path] (open or closed contours) as a crayon stroke of about [width]: one opaque
  /// pass and two lighter, slightly offset passes, each with its own wobble.
  void stroke(Path path, Color color, {double width = 2.2}) {
    for (var pass = 0; pass < 3; pass++) {
      final shift = pass == 0
          ? Offset.zero
          : Offset(_between(-0.5, 0.5), _between(-0.5, 0.5));
      final paint = Paint()
        ..color = color.withValues(alpha: pass == 0 ? 1.0 : 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * (pass == 0 ? 1.0 : _between(0.6, 0.9))
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(_wobbly(path).shift(shift), paint);
    }
  }

  /// Draws the open polyline through [points] as a crayon stroke.
  void line(List<Offset> points, Color color, {double width = 2.2}) {
    if (points.length < 2) return;
    stroke(Path()..addPolygon(points, false), color, width: width);
  }

  /// Fills the closed [path] opaquely with a lighter tint of [color], scribbled over in [color]
  /// with jittered zigzag hatching (clipped to the path).
  void fill(Path path, Color color, {double spacing = 2.4}) {
    canvas.drawPath(
        path,
        Paint()
          ..color = Color.lerp(color, const Color(0xFFFFFFFF), 0.3)!
          ..style = PaintingStyle.fill);
    final bounds = path.getBounds();
    final angle = _between(0.35, 0.75);
    final direction = Offset(math.cos(angle), math.sin(angle));
    final across = Offset(-direction.dy, direction.dx);
    // Every point of the bounds lies within this distance of its centre.
    final reach = (bounds.bottomRight - bounds.center).distance;
    final hatch = Path();
    var forward = true;
    final points = <Offset>[];
    for (var t = -reach; t <= reach; t += spacing) {
      final base = bounds.center + across * t;
      final a = base - direction * reach + across * _between(-0.6, 0.6);
      final b = base + direction * reach + across * _between(-0.6, 0.6);
      points.addAll(forward ? [a, b] : [b, a]);
      forward = !forward;
    }
    hatch.addPolygon(points, false);
    canvas
      ..save()
      ..clipPath(path);
    canvas.drawPath(
        _wobbly(hatch),
        Paint()
          ..color = color.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = spacing * 0.7
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    canvas.restore();
  }

  /// Fills and then outlines [path]: the usual way a child draws a shape.
  void shape(Path path, Color fill, Color outline,
      {double outlineWidth = 2.2}) {
    this.fill(path, fill);
    stroke(path, outline, width: outlineWidth);
  }

  /// A solid round spot (eye, nose, flower centre) of [radius] at [center].
  void spot(Offset center, double radius, Color color) {
    final path = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    canvas.drawPath(_wobbly(path), Paint()..color = color);
  }

  /// [path] resampled along its contours with a smooth random sideways wobble.
  Path _wobbly(Path path) {
    final result = Path();
    for (final metric in path.computeMetrics()) {
      final count = math.max(2, (metric.length / _step).ceil());
      var drift = 0.0;
      final points = <Offset>[];
      for (var i = 0; i <= count; i++) {
        final tangent = metric.getTangentForOffset(metric.length * i / count);
        if (tangent == null) continue;
        drift = (drift * 0.8 + _between(-1, 1) * _wobble * 0.6)
            .clamp(-_wobble * 2, _wobble * 2);
        final normal = Offset(-tangent.vector.dy, tangent.vector.dx);
        points.add(tangent.position + normal * drift);
      }
      result.addPolygon(points, metric.isClosed);
    }
    return result;
  }
}

/// Paints [size] with paper: [paperColor] with a faint, seeded grain.
void paintPaper(Canvas canvas, Size size, {int seed = 0}) {
  canvas.drawRect(Offset.zero & size, Paint()..color = paperColor);
  final random = math.Random(seed);
  final count = (size.width * size.height / 400).round();
  const grains = [Color(0x14000000), Color(0x0F6B4E2A), Color(0x18FFFFFF)];
  for (final color in grains) {
    final points = [
      for (var i = 0; i < count ~/ grains.length; i++)
        Offset(random.nextDouble() * size.width,
            random.nextDouble() * size.height),
    ];
    canvas.drawPoints(
        PointMode.points,
        points,
        Paint()
          ..color = color
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round);
  }
}
