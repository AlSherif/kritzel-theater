// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

/// A point in a photo, in pixels of the photo as decoded (origin top left, y down).
final class PaperPoint {
  const PaperPoint(this.x, this.y);

  final double x;
  final double y;

  double distanceTo(PaperPoint other) =>
      math.sqrt(math.pow(x - other.x, 2) + math.pow(y - other.y, 2));

  @override
  bool operator ==(Object other) =>
      other is PaperPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() =>
      'PaperPoint(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
}

/// The four corners of the paper sheet in a photo, in the order the straightened drawing uses:
/// top left, top right, bottom right, bottom left (the drawing's own up).
///
/// Turning the drawing by 90° is a change of that order ([rotatedClockwise]), so straightening
/// always maps [topLeft] to the output's top left corner.
final class PaperCorners {
  const PaperCorners(
      this.topLeft, this.topRight, this.bottomRight, this.bottomLeft);

  /// Orders four points of a quadrilateral as they appear in the photo: sorted around their
  /// centre, starting with the one nearest the photo's top left (smallest x + y).
  factory PaperCorners.ordered(List<PaperPoint> points) {
    if (points.length != 4) {
      throw ArgumentError.value(points, 'points', 'needs exactly 4 points');
    }
    final cx = points.fold(0.0, (sum, p) => sum + p.x) / 4;
    final cy = points.fold(0.0, (sum, p) => sum + p.y) / 4;
    // Clockwise on screen (y down) is increasing atan2 angle.
    final sorted = [...points]..sort((a, b) => math
        .atan2(a.y - cy, a.x - cx)
        .compareTo(math.atan2(b.y - cy, b.x - cx)));
    var start = 0;
    for (var i = 1; i < 4; i++) {
      if (sorted[i].x + sorted[i].y < sorted[start].x + sorted[start].y) {
        start = i;
      }
    }
    return PaperCorners.fromList(
        [for (var i = 0; i < 4; i++) sorted[(start + i) % 4]]);
  }

  /// The whole photo minus an [inset] fraction of each side: the fallback when no paper is found.
  factory PaperCorners.inset(int width, int height, {double inset = 0.03}) {
    final dx = width * inset;
    final dy = height * inset;
    return PaperCorners(
      PaperPoint(dx, dy),
      PaperPoint(width - dx, dy),
      PaperPoint(width - dx, height - dy),
      PaperPoint(dx, height - dy),
    );
  }

  /// Corners in the order top left, top right, bottom right, bottom left.
  factory PaperCorners.fromList(List<PaperPoint> corners) {
    if (corners.length != 4) {
      throw ArgumentError.value(corners, 'corners', 'needs exactly 4 points');
    }
    return PaperCorners(corners[0], corners[1], corners[2], corners[3]);
  }

  final PaperPoint topLeft;
  final PaperPoint topRight;
  final PaperPoint bottomRight;
  final PaperPoint bottomLeft;

  /// Top left, top right, bottom right, bottom left.
  List<PaperPoint> get asList => [topLeft, topRight, bottomRight, bottomLeft];

  /// Replaces the corner at [index] (0 = top left, clockwise).
  PaperCorners withCorner(int index, PaperPoint point) {
    final corners = asList;
    corners[index] = point;
    return PaperCorners.fromList(corners);
  }

  /// The same sheet, its drawing turned a quarter clockwise: the old bottom left becomes the
  /// new top left.
  PaperCorners rotatedClockwise() =>
      PaperCorners(bottomLeft, topLeft, topRight, bottomRight);

  /// The same sheet, its drawing turned a quarter counter-clockwise: the side that was on the
  /// right becomes the top. In the corner editor the top marker moves one side clockwise.
  PaperCorners rotatedCounterClockwise() =>
      PaperCorners(topRight, bottomRight, bottomLeft, topLeft);

  /// Whether the corners form a convex quadrilateral that straightening can use: every turn
  /// goes the same way and no three corners lie on one line.
  bool get isConvex {
    final p = asList;
    int? sign;
    for (var i = 0; i < 4; i++) {
      final a = p[i], b = p[(i + 1) % 4], c = p[(i + 2) % 4];
      final cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
      if (cross.abs() < 1e-6) return false;
      final s = cross > 0 ? 1 : -1;
      if (sign != null && s != sign) return false;
      sign = s;
    }
    return true;
  }

  /// Area of the quadrilateral (shoelace formula), in square pixels.
  double get area {
    final p = asList;
    var sum = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = p[i], b = p[(i + 1) % 4];
      sum += a.x * b.y - b.x * a.y;
    }
    return sum.abs() / 2;
  }

  /// Whether every corner lies within a photo of [width] × [height] pixels (edges included).
  bool isInside(int width, int height) => asList
      .every((p) => p.x >= 0 && p.y >= 0 && p.x <= width && p.y <= height);

  /// Size of the straightened drawing: width from the longer of the top and bottom sides,
  /// height from the longer of the left and right sides, scaled down (never up) so that the
  /// long side is at most [maxLongSide].
  ({int width, int height}) straightenedSize({int maxLongSide = 2048}) {
    final width = math.max(
        topLeft.distanceTo(topRight), bottomLeft.distanceTo(bottomRight));
    final height = math.max(
        topLeft.distanceTo(bottomLeft), topRight.distanceTo(bottomRight));
    final scale = math.min(1.0, maxLongSide / math.max(width, height));
    return (
      width: math.max(1, (width * scale).round()),
      height: math.max(1, (height * scale).round()),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PaperCorners &&
      other.topLeft == topLeft &&
      other.topRight == topRight &&
      other.bottomRight == bottomRight &&
      other.bottomLeft == bottomLeft;

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomRight, bottomLeft);

  @override
  String toString() =>
      'PaperCorners($topLeft, $topRight, $bottomRight, $bottomLeft)';
}

/// What paper finding saw in a photo: its size (as decoded, upright per its orientation tag),
/// the corners and whether they were found or are the [PaperCorners.inset] fallback. [preview]
/// is a smaller JPEG of the same photo for the corner editor (same orientation, so the corners
/// map onto it by scaling).
final class PaperDetection {
  const PaperDetection({
    required this.width,
    required this.height,
    required this.corners,
    required this.found,
    required this.preview,
  });

  final int width;
  final int height;
  final PaperCorners corners;
  final bool found;
  final Uint8List preview;
}
