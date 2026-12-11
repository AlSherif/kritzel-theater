// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ffi' as ffi;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

// A patch-based exemplar fill (after Criminisi, Pérez and Toyama 2004) for the large holes the
// actor remover paints out: the hole is filled from its rim inward, patch by patch, in the order
// of a priority (confidence × strength of the edges running into the hole), each patch copied
// from the best-matching known patch around the hole (masked `cv.matchTemplate`). It runs on a
// small working copy; the chosen source offsets are then applied at full resolution, so the
// copied pixels are the drawing's own. Every Mat is disposed in a `finally` once its pixels are
// copied into Dart memory, so no Dart list reads a freed buffer.

/// Side of a fill patch, in working pixels (odd).
const exemplarPatch = 9;

/// Long side of the working copy of a hole's search window, at most.
const exemplarWorkLongSide = 768;

/// A hole has at most this many pixels on the working copy; a larger one is filled on a smaller
/// copy (coarser patches, still copied from full-resolution pixels).
const exemplarMaxWorkingHole = 6000;

/// The work a hole's fill may take: the number of candidate patch positions compared, summed
/// over its patches. A hole that needs more is filled by Telea instead. Set from the host
/// measurements of the fill evaluation (plan background-plates, T4): about a second per hole on
/// the host.
const exemplarWorkBudget = 40000000;

/// Added to the edge strength in the priority, so flat areas are still filled from the rim with
/// the most known neighbours first.
const _flatPriority = 0.01;

/// The outcome of [exemplarFill]: whether the hole was filled, and the full-resolution pixels of
/// the hole that could not be copied (left for an inpainting pass).
typedef ExemplarResult = ({bool filled, List<int> leftover, int work});

/// Fills the pixels of hole [label] (in [labels], the connected parts of [holes]) in [out] (BGR,
/// full resolution, [width] × [height]) from the pixels of [image] (BGR, the same size) around
/// it. [holes] marks every hole (255); they are never used as a source. [box] is the hole's box
/// `(x, y, w, h)`. Writes [out] only if it returns `filled: true`.
ExemplarResult exemplarFill({
  required Uint8List image,
  required Uint8List holes,
  required Int32List labels,
  required int label,
  required int width,
  required int height,
  required (int, int, int, int) box,
  required int area,
  required Uint8List out,
  int budget = exemplarWorkBudget,
}) {
  const none = (filled: false, leftover: <int>[], work: 0);
  final (bx, by, bw, bh) = box;
  // The search window: about three times the hole's box, inside the drawing.
  final x0 = math.max(0, bx - bw), y0 = math.max(0, by - bh);
  final x1 = math.min(width, bx + 2 * bw), y1 = math.min(height, by + 2 * bh);
  final ww = x1 - x0, wh = y1 - y0;
  final scale = [
    1.0,
    exemplarWorkLongSide / math.max(ww, wh),
    math.sqrt(exemplarMaxWorkingHole / area),
  ].reduce(math.min);
  final sw = math.max(1, (ww * scale).round()),
      sh = math.max(1, (wh * scale).round());
  if (sw < exemplarPatch || sh < exemplarPatch) return none;
  final sx = sw / ww, sy = sh / wh;

  // The working copy of the window and, per working pixel, whether this hole (target) or any
  // hole (blocked) covers part of it.
  final work = _workingCopy(image, width, x0, y0, ww, wh, sw, sh);
  final target = Uint8List(sw * sh), blocked = Uint8List(sw * sh);
  final colOf = Int32List(ww), rowOf = Int32List(wh);
  for (var x = 0; x < ww; x++) {
    colOf[x] = math.min(sw - 1, (x * sx).floor());
  }
  for (var y = 0; y < wh; y++) {
    rowOf[y] = math.min(sh - 1, (y * sy).floor());
  }
  for (var y = 0; y < wh; y++) {
    final row = (y0 + y) * width + x0, wrow = rowOf[y] * sw;
    for (var x = 0; x < ww; x++) {
      final i = row + x;
      if (holes[i] == 0) continue;
      final w = wrow + colOf[x];
      blocked[w] = 1;
      if (labels[i] == label) target[w] = 1;
    }
  }

  // Source patches lie wholly in pixels no hole touches.
  const half = exemplarPatch ~/ 2;
  final rw = sw - exemplarPatch + 1, rh = sh - exemplarPatch + 1;
  final valid = _validSources(blocked, sw, sh, rw, rh);
  if (!valid.contains(1)) return none;

  final known = Uint8List(sw * sh);
  final confidence = Float64List(sw * sh);
  final gray = Float64List(sw * sh);
  var remaining = 0;
  for (var i = 0; i < sw * sh; i++) {
    if (blocked[i] == 0) {
      known[i] = 1;
      confidence[i] = 1;
    } else if (target[i] == 1) {
      remaining++;
    }
    gray[i] = _gray(work, i);
  }
  // Per working pixel of the hole: the source offset of the patch that filled it.
  final offsetX = Int32List(sw * sh), offsetY = Int32List(sw * sh);
  // The hole's box on the working copy, for scanning the fill front.
  var tx0 = sw, ty0 = sh, tx1 = -1, ty1 = -1;
  for (var y = 0; y < sh; y++) {
    for (var x = 0; x < sw; x++) {
      if (target[y * sw + x] == 0) continue;
      tx0 = math.min(tx0, x);
      ty0 = math.min(ty0, y);
      tx1 = math.max(tx1, x);
      ty1 = math.max(ty1, y);
    }
  }
  if (tx1 < 0) return none;

  var spent = 0;
  final search = cv.Mat.zeros(sh, sw, cv.MatType.CV_8UC3);
  try {
    search.data.setAll(0, work);
    while (remaining > 0) {
      // The front pixel with the highest priority (first in scan order on ties).
      var best = -1;
      var bestPriority = -1.0;
      for (var y = ty0; y <= ty1; y++) {
        for (var x = tx0; x <= tx1; x++) {
          final i = y * sw + x;
          if (target[i] == 0 || known[i] == 1) continue;
          if (!_onFront(known, sw, sh, x, y)) continue;
          final p = _priority(known, confidence, gray, sw, sh, x, y);
          if (p > bestPriority) {
            bestPriority = p;
            best = i;
          }
        }
      }
      if (best < 0) return none; // Not reachable from known pixels.
      // The patch around it, moved inside the working copy.
      final cx = (best % sw).clamp(half, sw - 1 - half);
      final cy = (best ~/ sw).clamp(half, sh - 1 - half);
      spent += rw * rh;
      if (spent > budget) return none;
      final source =
          _bestSource(search, work, known, valid, sw, rw, rh, cx, cy);
      if (source < 0) return none;
      final qx = source % rw + half, qy = source ~/ rw + half;
      final dx = qx - cx, dy = qy - cy;
      final c = _patchConfidence(confidence, sw, sh, cx, cy);
      for (var v = -half; v <= half; v++) {
        for (var u = -half; u <= half; u++) {
          final i = (cy + v) * sw + cx + u;
          if (target[i] == 0 || known[i] == 1) continue;
          final s = (cy + v + dy) * sw + cx + u + dx;
          for (var ch = 0; ch < 3; ch++) {
            work[3 * i + ch] = work[3 * s + ch];
          }
          gray[i] = gray[s];
          known[i] = 1;
          confidence[i] = c;
          offsetX[i] = dx;
          offsetY[i] = dy;
          remaining--;
        }
      }
    }
  } finally {
    search.dispose();
  }

  // The offsets at full resolution: each hole pixel copies the drawing's pixel at its patch's
  // offset; a pixel whose source falls into a hole is left for inpainting.
  final leftover = <int>[];
  for (var y = by; y < by + bh; y++) {
    for (var x = bx; x < bx + bw; x++) {
      final i = y * width + x;
      if (labels[i] != label) continue;
      final w = rowOf[y - y0] * sw + colOf[x - x0];
      final fx = x + (offsetX[w] / sx).round(),
          fy = y + (offsetY[w] / sy).round();
      if (fx < 0 || fy < 0 || fx >= width || fy >= height) {
        leftover.add(i);
        continue;
      }
      final s = fy * width + fx;
      if (holes[s] != 0) {
        leftover.add(i);
        continue;
      }
      out[3 * i] = image[3 * s];
      out[3 * i + 1] = image[3 * s + 1];
      out[3 * i + 2] = image[3 * s + 2];
    }
  }
  return (filled: true, leftover: leftover, work: spent);
}

/// The window `(x0, y0, ww, wh)` of [image] (BGR, [width] wide) at `sw × sh` (area
/// interpolation), as BGR bytes.
Uint8List _workingCopy(Uint8List image, int width, int x0, int y0, int ww,
    int wh, int sw, int sh) {
  cv.Mat? window, small;
  try {
    window = cv.Mat.zeros(wh, ww, cv.MatType.CV_8UC3);
    final data = window.data;
    for (var y = 0; y < wh; y++) {
      final from = 3 * ((y0 + y) * width + x0);
      data.setRange(3 * y * ww, 3 * (y + 1) * ww, image, from);
    }
    if (sw == ww && sh == wh) return Uint8List.fromList(window.data);
    small = cv.resize(window, (sw, sh), interpolation: cv.INTER_AREA);
    return Uint8List.fromList(small.data);
  } finally {
    window?.dispose();
    small?.dispose();
  }
}

/// Per patch position (top-left, `rw × rh`): 1 if no pixel of the patch is [blocked].
Uint8List _validSources(Uint8List blocked, int sw, int sh, int rw, int rh) {
  // A summed-area table of the blocked pixels.
  final sums = Int32List((sw + 1) * (sh + 1));
  for (var y = 0; y < sh; y++) {
    var row = 0;
    for (var x = 0; x < sw; x++) {
      row += blocked[y * sw + x];
      sums[(y + 1) * (sw + 1) + x + 1] = sums[y * (sw + 1) + x + 1] + row;
    }
  }
  final valid = Uint8List(rw * rh);
  const p = exemplarPatch;
  for (var y = 0; y < rh; y++) {
    for (var x = 0; x < rw; x++) {
      final count = sums[(y + p) * (sw + 1) + x + p] -
          sums[y * (sw + 1) + x + p] -
          sums[(y + p) * (sw + 1) + x] +
          sums[y * (sw + 1) + x];
      if (count == 0) valid[y * rw + x] = 1;
    }
  }
  return valid;
}

double _gray(Uint8List bgr, int i) =>
    0.114 * bgr[3 * i] + 0.587 * bgr[3 * i + 1] + 0.299 * bgr[3 * i + 2];

bool _onFront(Uint8List known, int sw, int sh, int x, int y) =>
    (x > 0 && known[y * sw + x - 1] == 1) ||
    (x < sw - 1 && known[y * sw + x + 1] == 1) ||
    (y > 0 && known[(y - 1) * sw + x] == 1) ||
    (y < sh - 1 && known[(y + 1) * sw + x] == 1);

double _patchConfidence(
    Float64List confidence, int sw, int sh, int cx, int cy) {
  const half = exemplarPatch ~/ 2;
  var sum = 0.0;
  for (var y = math.max(0, cy - half); y <= math.min(sh - 1, cy + half); y++) {
    for (var x = math.max(0, cx - half);
        x <= math.min(sw - 1, cx + half);
        x++) {
      sum += confidence[y * sw + x];
    }
  }
  return sum / (exemplarPatch * exemplarPatch);
}

/// Confidence × (strength of the strongest edge running into the front at (x, y) + a little).
double _priority(Uint8List known, Float64List confidence, Float64List gray,
    int sw, int sh, int x, int y) {
  // The front's normal: the gradient of the known mask (3 × 3 Sobel).
  int k(int u, int v) {
    final xx = (x + u).clamp(0, sw - 1), yy = (y + v).clamp(0, sh - 1);
    return known[yy * sw + xx];
  }

  final nx = (k(1, -1) + 2 * k(1, 0) + k(1, 1)) -
      (k(-1, -1) + 2 * k(-1, 0) + k(-1, 1));
  final ny = (k(-1, 1) + 2 * k(0, 1) + k(1, 1)) -
      (k(-1, -1) + 2 * k(0, -1) + k(1, -1));
  final norm = math.sqrt(nx * nx + ny * ny);
  var data = 0.0;
  if (norm > 0) {
    // The isophote: the strongest gradient among the known pixels of the patch, turned by 90°.
    const half = exemplarPatch ~/ 2;
    var bestGx = 0.0, bestGy = 0.0, bestMag = 0.0;
    for (var v = math.max(1, y - half); v <= math.min(sh - 2, y + half); v++) {
      for (var u = math.max(1, x - half);
          u <= math.min(sw - 2, x + half);
          u++) {
        final i = v * sw + u;
        if (known[i] == 0 ||
            known[i - 1] == 0 ||
            known[i + 1] == 0 ||
            known[i - sw] == 0 ||
            known[i + sw] == 0) {
          continue;
        }
        final gx = (gray[i + 1] - gray[i - 1]) / 2;
        final gy = (gray[i + sw] - gray[i - sw]) / 2;
        final mag = gx * gx + gy * gy;
        if (mag > bestMag) {
          bestMag = mag;
          bestGx = gx;
          bestGy = gy;
        }
      }
    }
    data = (-bestGy * nx + bestGx * ny).abs() / (norm * 255);
  }
  return _patchConfidence(confidence, sw, sh, x, y) * (data + _flatPriority);
}

/// The top-left index (in `rw × rh`) of the valid source patch most like the known pixels of
/// the patch centred at (cx, cy), or -1 if there is none; the first in scan order on ties.
int _bestSource(cv.Mat search, Uint8List work, Uint8List known, Uint8List valid,
    int sw, int rw, int rh, int cx, int cy) {
  const half = exemplarPatch ~/ 2, p = exemplarPatch;
  final templ = Uint8List(p * p * 3), mask = Uint8List(p * p);
  for (var v = 0; v < p; v++) {
    for (var u = 0; u < p; u++) {
      final i = (cy - half + v) * sw + cx - half + u;
      final t = v * p + u;
      templ[3 * t] = work[3 * i];
      templ[3 * t + 1] = work[3 * i + 1];
      templ[3 * t + 2] = work[3 * i + 2];
      mask[t] = known[i] == 1 ? 255 : 0;
    }
  }
  cv.Mat? templMat, maskMat, result;
  final Float32List scores;
  try {
    templMat = cv.Mat.zeros(p, p, cv.MatType.CV_8UC3);
    templMat.data.setAll(0, templ);
    maskMat = cv.Mat.zeros(p, p, cv.MatType.CV_8UC1);
    maskMat.data.setAll(0, mask);
    result = cv.matchTemplate(search, templMat, cv.TM_SQDIFF, mask: maskMat);
    scores = Float32List.fromList(
        result.dataPtr.cast<ffi.Float>().asTypedList(result.total));
  } finally {
    templMat?.dispose();
    maskMat?.dispose();
    result?.dispose();
  }
  var best = -1;
  var bestScore = double.infinity;
  for (var i = 0; i < rw * rh; i++) {
    if (valid[i] == 0) continue;
    final s = scores[i];
    if (s < bestScore) {
      bestScore = s;
      best = i;
    }
  }
  return best;
}
