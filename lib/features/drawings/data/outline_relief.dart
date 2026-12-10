// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ffi' as ffi;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

/// Watershed relief shared by the automatic split (`opencv_segmenter.dart`) and the seed taps
/// (`opencv_figure_cutter.dart`): outlines (the darkest strokes) are ridges, so each figure floods
/// up to its outline; the inverted distance to the silhouette's edge breaks ties inside
/// unoutlined paint.

/// Weight of the outlines' darkness against the inverted distance.
const reliefInk = 0.8;

/// Outlines: grey levels below this share of the paper's brightness.
const outlineShare = 0.35;

/// The paper's brightness: the 90th percentile of the grey levels.
int paperLevelOf(Uint8List gray) {
  final histogram = List.filled(256, 0);
  for (final value in gray) {
    histogram[value]++;
  }
  var seen = 0;
  final target = gray.length * 0.9;
  for (var level = 0; level < 256; level++) {
    seen += histogram[level];
    if (seen >= target) return level;
  }
  return 255;
}

/// The outline map (255 where [gray] is below [outlineShare] of [paperLevel]) of a [w] × [h]
/// crop; [gray] holds -1 for pixels outside the image.
Uint8List outlineMap(Int16List gray, int paperLevel) {
  final outline = Uint8List(gray.length);
  final level = outlineShare * paperLevel;
  for (var p = 0; p < gray.length; p++) {
    if (gray[p] >= 0 && gray[p] < level) outline[p] = 255;
  }
  return outline;
}

/// The relief (8 bit, w × h) from [outline] and the distance transform [dist] of the
/// silhouette (largest value [maxDist]).
Uint8List outlineRelief(
    Uint8List outline, Float32List dist, double maxDist, int w, int h) {
  final blurred = cv.gaussianBlur(_matOf(outline, w, h), (5, 5), 0);
  final ridges = Uint8List.fromList(blurred.data);
  final relief = Uint8List(w * h);
  for (var p = 0; p < relief.length; p++) {
    final inward = maxDist <= 0
        ? 255
        : 255 - (dist[p] / maxDist * 255).round().clamp(0, 255);
    relief[p] = (reliefInk * ridges[p] + (1 - reliefInk) * inward).round();
  }
  return relief;
}

/// Distance-transform peaks: local maxima above [minDist], at least [separation] apart
/// (strongest first), as (x, y, distance).
List<(double, double, double)> distancePeaks(cv.Mat distMat, Float32List dist,
    int w, int h, double minDist, double separation) {
  final window = math.max(3, (separation / 2).round()) | 1;
  final local = Float32List.fromList(cv
      .dilate(
          distMat, cv.getStructuringElement(cv.MORPH_ELLIPSE, (window, window)))
      .dataPtr
      .cast<ffi.Float>()
      .asTypedList(distMat.total));
  final candidates = <(double, double, double)>[];
  final seen = Uint8List(w * h);
  for (var p = 0; p < dist.length; p++) {
    if (seen[p] != 0 || dist[p] < minDist || dist[p] < local[p] - 1e-3) {
      continue;
    }
    // A plateau of equal maxima counts once: its centre.
    final stack = [p];
    seen[p] = 1;
    var sx = 0.0, sy = 0.0, n = 0;
    while (stack.isNotEmpty) {
      final q = stack.removeLast();
      sx += q % w;
      sy += q ~/ w;
      n++;
      final x = q % w, y = q ~/ w;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx, ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
          final r = ny * w + nx;
          if (seen[r] != 0 || dist[r] < minDist || dist[r] < local[r] - 1e-3) {
            continue;
          }
          seen[r] = 1;
          stack.add(r);
        }
      }
    }
    candidates.add((sx / n, sy / n, dist[p]));
  }
  candidates.sort((a, b) => b.$3.compareTo(a.$3));
  final peaks = <(double, double, double)>[];
  for (final c in candidates) {
    final farEnough = peaks.every((p) =>
        math.sqrt(
            (p.$1 - c.$1) * (p.$1 - c.$1) + (p.$2 - c.$2) * (p.$2 - c.$2)) >=
        separation);
    if (farEnough) peaks.add(c);
  }
  return peaks;
}

cv.Mat _matOf(Uint8List pixels, int width, int height) {
  final mat = cv.Mat.zeros(height, width, cv.MatType.CV_8UC1);
  mat.data.setAll(0, pixels);
  return mat;
}
