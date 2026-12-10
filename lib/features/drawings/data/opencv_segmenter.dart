// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ffi' as ffi;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../domain/figure.dart';
import '../domain/mask.dart';
import '../domain/segmenter.dart';

/// Long side the drawing is reduced to for segmentation; masks are scaled back up.
const _workLongSide = 1024;

/// Ink map: block size of the adaptive threshold (share of the long side) and how much darker
/// than its neighbourhood a pixel must be.
const _adaptiveBlockShare = 1 / 30;
const _adaptiveOffset = 12.0;

/// Ink map: saturation (0–255) from which a pixel counts as coloured fill.
const _minSaturation = 55.0;

/// Ink map: grey levels below the paper's brightness from which a pixel counts as dark paint.
const _darkBelowPaper = 90;

/// Specks below this share of the area are removed from the ink map.
const _speckShare = 0.0002;

/// Kernel of the gap-bridging closing, as a share of the long side.
const _closeShare = 0.008;

/// Components below this share of the area are dropped...
const _minComponentShare = 0.002;

/// ...and those below this share are merged into a larger one within [_mergeDistanceShare]
/// of the long side (detached eyes, whiskers). A hole enclosing an island of at least this share
/// is not filled (an enclosure or a frame around other figures).
const _smallShare = 0.01;
const _mergeDistanceShare = 0.02;

/// Border junk: a component touching three or more borders is dropped only if at least this
/// share of it lies in the band of [_borderBandShare] along the borders...
const _edgeBandAreaShare = 0.6;
const _borderBandShare = 0.05;

/// ...or it fills less than this share of its box (a frame, a table edge). A large figure
/// filling the page is kept.
const _edgeMaxFill = 0.15;

/// Splitting: distance peaks above this share of the component's largest distance...
const _peakShare = 0.45;

/// ...and at least this share of its box diagonal apart are markers...
const _peakSeparationShare = 0.15;

/// ...and only components less solid than this are split.
const _maxSolidityToSplit = 0.9;

/// Split parts below this share of their component are merged into a neighbour (a fox's head is
/// not a figure of its own).
const _minPartShare = 0.1;

/// Neighbouring split parts whose mean colours (8-bit Lab, outlines left out) are closer than
/// this are one figure.
const _sameColour = 20.0;

/// A split part counts as painted from this mean chroma (8-bit Lab) on.
const _minPaintChroma = 10.0;

/// Watershed relief: weight of the ink's darkness (outlines separate figures) against the
/// inverted distance to the silhouette's edge.
const _reliefInk = 0.8;

/// Outlines: grey levels below this share of the paper's brightness.
const _outlineShare = 0.35;

/// [Segmenter] with OpenCV, on the device. Every call runs in a short-lived background isolate.
/// Images are never logged.
final class OpenCvSegmenter implements Segmenter {
  const OpenCvSegmenter();

  @override
  Future<List<Candidate>> segment(Uint8List drawingJpeg) =>
      Isolate.run(() => segmentSync(drawingJpeg));
}

/// The cut-out sprite of [candidate] in [drawing] (JPEG or PNG): an RGBA PNG of the candidate's
/// box size whose alpha channel is its mask. Edited masks give sprites the same way.
Future<Uint8List> spriteFor(Uint8List drawing, Candidate candidate) =>
    Isolate.run(() => spriteForSync(drawing, candidate));

/// [spriteFor] on the calling isolate.
Uint8List spriteForSync(Uint8List drawing, Candidate candidate) =>
    spritePngOf(_decode(drawing), candidate.box, candidate.mask);

/// The RGBA PNG of [box] in [image] (BGR) whose alpha channel is [mask] (of [box]'s size).
Uint8List spritePngOf(cv.Mat image, PixelBox box, Mask mask) {
  if (!box.fitsIn(image.cols, image.rows)) {
    throw ArgumentError.value(box, 'box', 'outside the drawing');
  }
  final crop = image.region(cv.Rect(box.x, box.y, box.width, box.height));
  final channels = cv.split(crop);
  final alpha = _matOf(mask.pixels, box.width, box.height);
  final rgba = cv.merge(
      cv.VecMat.fromList([channels[0], channels[1], channels[2], alpha]));
  final (ok, png) = cv.imencode('.png', rgba);
  if (!ok) throw StateError('PNG encoding failed');
  return png;
}

cv.Mat _decode(Uint8List bytes) {
  if (bytes.isEmpty) throw ArgumentError('Not a readable image');
  final mat = cv.imdecode(bytes, cv.IMREAD_COLOR);
  if (mat.isEmpty) throw ArgumentError('Not a readable image');
  return mat;
}

/// A single-channel 8-bit Mat holding a copy of [pixels].
cv.Mat _matOf(Uint8List pixels, int width, int height) {
  final mat = cv.Mat.zeros(height, width, cv.MatType.CV_8UC1);
  mat.data.setAll(0, pixels);
  return mat;
}

// The pixel readers below copy into Dart memory: a view of a Mat's buffer would dangle once
// the Mat is no longer referenced and its finalizer frees the buffer.

Uint8List _bytes(cv.Mat mat) => Uint8List.fromList(mat.data);

Int32List _int32s(cv.Mat mat) =>
    Int32List.fromList(mat.dataPtr.cast<ffi.Int32>().asTypedList(mat.total));

Float32List _floats(cv.Mat mat) =>
    Float32List.fromList(mat.dataPtr.cast<ffi.Float>().asTypedList(mat.total));

/// A single-channel 32-bit integer Mat holding a copy of [values].
cv.Mat _int32Mat(Int32List values, int width, int height) {
  final mat = cv.Mat.zeros(height, width, cv.MatType.CV_32SC1);
  mat.dataPtr.cast<ffi.Int32>().asTypedList(mat.total).setAll(0, values);
  return mat;
}

cv.Mat _ellipse(int size) =>
    cv.getStructuringElement(cv.MORPH_ELLIPSE, (size, size));

/// A region of the working image: its labels in the label image, box and pixel count.
final class _Region {
  _Region(this.labels, this.x0, this.y0, this.x1, this.y1, this.area);

  final Set<int> labels;
  int x0, y0, x1, y1; // x1, y1 exclusive
  int area;

  int get width => x1 - x0;
  int get height => y1 - y0;

  void absorb(_Region other) {
    labels.addAll(other.labels);
    x0 = math.min(x0, other.x0);
    y0 = math.min(y0, other.y0);
    x1 = math.max(x1, other.x1);
    y1 = math.max(y1, other.y1);
    area += other.area;
  }
}

/// A candidate at working resolution: box and box-relative mask.
typedef _Part = ({
  int x,
  int y,
  int width,
  int height,
  Uint8List mask,
  bool split
});

/// Segments [drawingJpeg] on the calling isolate (see [Segmenter.segment] and
/// docs/modules/drawings.md for the pipeline).
List<Candidate> segmentSync(Uint8List drawingJpeg) {
  final image = _decode(drawingJpeg);
  final fullWidth = image.cols, fullHeight = image.rows;
  final scale = math.min(1.0, _workLongSide / math.max(fullWidth, fullHeight));
  final small = scale < 1
      ? cv.resize(
          image, ((fullWidth * scale).round(), (fullHeight * scale).round()),
          interpolation: cv.INTER_AREA)
      : image;
  final width = small.cols, height = small.rows;
  final area = width * height;
  final longSide = math.max(width, height);

  // 1. Ink map, 2. bridge gaps, 3. solid silhouettes.
  final grayMat = cv.cvtColor(small, cv.COLOR_BGR2GRAY);
  final gray = _bytes(grayMat);
  final paperLevel = _paperLevel(gray);
  final lab = _bytes(cv.cvtColor(small, cv.COLOR_BGR2Lab));
  final ink = _inkMap(small, grayMat, paperLevel, area, longSide);
  final closeSize = math.max(3, (longSide * _closeShare).round()) | 1;
  final closed = cv.morphologyEx(ink, cv.MORPH_CLOSE, _ellipse(closeSize));
  final silhouettes = _fillHoles(closed, area);

  // 4. Components.
  final labelMat = cv.Mat.empty(), stats = cv.Mat.empty();
  final count = cv.connectedComponentsWithStats(silhouettes, labelMat, stats,
      cv.Mat.empty(), 8, cv.MatType.CV_32S, cv.CCL_DEFAULT);
  final labels = _int32s(labelMat);
  final regions = <_Region>[];
  for (var i = 1; i < count; i++) {
    final x = stats.at<int>(i, 0), y = stats.at<int>(i, 1);
    final w = stats.at<int>(i, 2), h = stats.at<int>(i, 3);
    final a = stats.at<int>(i, 4);
    if (a < _minComponentShare * area) continue;
    regions.add(_Region({i}, x, y, x + w, y + h, a));
  }
  // Border junk first, so no small figure is merged into it and dropped with it.
  // The closing erodes up to its radius along the image border, so "touching" allows for that.
  final borderMargin = closeSize ~/ 2 + 1;
  regions.removeWhere((r) =>
      _bordersTouched(r, width, height, borderMargin) >= 3 &&
      _isEdgeShaped(r, labels, width, height));
  _mergeSmall(regions, labels, width, height, area, longSide);

  // 5. Split touching figures.
  final parts = <_Part>[];
  for (final region in regions) {
    parts.addAll(_split(region, labels, gray, lab, paperLevel, width, area));
  }

  // 6. Largest first, capped; scaled back to the drawing's pixels.
  final candidates = [
    for (final part in parts)
      if (_toCandidate(part, scale, fullWidth, fullHeight) case final c?)
        (candidate: c, area: c.mask.area),
  ]..sort((a, b) => b.area.compareTo(a.area));
  return [for (final c in candidates.take(maxCandidates)) c.candidate];
}

/// Strokes and paint: darker than the neighbourhood (adaptive threshold), coloured (saturation)
/// or clearly darker than the paper, without specks.
cv.Mat _inkMap(
    cv.Mat small, cv.Mat gray, int paperLevel, int area, int longSide) {
  final block = math.max(3, (longSide * _adaptiveBlockShare).round()) | 1;
  final strokes = cv.adaptiveThreshold(gray, 255, cv.ADAPTIVE_THRESH_MEAN_C,
      cv.THRESH_BINARY_INV, block, _adaptiveOffset);
  final saturation = cv.split(cv.cvtColor(small, cv.COLOR_BGR2HSV))[1];
  final (_, coloured) =
      cv.threshold(saturation, _minSaturation, 255, cv.THRESH_BINARY);
  final (_, dark) = cv.threshold(gray,
      (paperLevel - _darkBelowPaper).toDouble(), 255, cv.THRESH_BINARY_INV);
  final ink = cv.bitwiseOR(cv.bitwiseOR(strokes, coloured), dark);

  final labelMat = cv.Mat.empty(), stats = cv.Mat.empty();
  final count = cv.connectedComponentsWithStats(ink, labelMat, stats,
      cv.Mat.empty(), 8, cv.MatType.CV_32S, cv.CCL_DEFAULT);
  final keep = Uint8List(count);
  for (var i = 1; i < count; i++) {
    if (stats.at<int>(i, 4) >= _speckShare * area) keep[i] = 255;
  }
  final labels = _int32s(labelMat);
  final pixels = Uint8List(labels.length);
  for (var p = 0; p < pixels.length; p++) {
    pixels[p] = keep[labels[p]];
  }
  return _matOf(pixels, ink.cols, ink.rows);
}

/// The paper's brightness: the 90th percentile of the grey levels.
int _paperLevel(Uint8List gray) {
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

/// Fills every hole of the silhouettes (an outlined figure with an unpainted inside becomes
/// solid), except holes around an island of at least [_smallShare] of the area: an enclosure or
/// frame drawn around other figures stays a ring.
cv.Mat _fillHoles(cv.Mat closed, int area) {
  final filled = closed.clone();
  final (contours, hierarchy) =
      cv.findContours(closed, cv.RETR_TREE, cv.CHAIN_APPROX_SIMPLE);
  final parents = [for (final h in hierarchy) h.val4];
  final children = <int, List<int>>{};
  for (var i = 0; i < parents.length; i++) {
    if (parents[i] >= 0) children.putIfAbsent(parents[i], () => []).add(i);
  }
  int depth(int i) {
    var d = 0;
    for (var p = parents[i]; p >= 0; p = parents[p]) {
      d++;
    }
    return d;
  }

  for (var i = 0; i < contours.length; i++) {
    if (depth(i).isEven) continue; // An outer contour, not a hole.
    final islands = children[i] ?? const [];
    if (islands.any((c) => cv.contourArea(contours[c]) >= _smallShare * area)) {
      continue;
    }
    cv.drawContours(filled, contours, i, cv.Scalar(255), thickness: -1);
  }
  return filled;
}

/// Merges each region below [_smallShare] of the area into the larger region it is nearest to
/// (most pixels within [_mergeDistanceShare] of the long side), if there is one.
void _mergeSmall(List<_Region> regions, Int32List labels, int width, int height,
    int area, int longSide) {
  final owner = <int, _Region>{};
  for (final r in regions) {
    for (final l in r.labels) {
      owner[l] = r;
    }
  }
  final reach = math.max(1, (longSide * _mergeDistanceShare).round());
  final small = regions.where((r) => r.area < _smallShare * area).toList();
  for (final region in small) {
    final x0 = math.max(0, region.x0 - reach),
        y0 = math.max(0, region.y0 - reach);
    final x1 = math.min(width, region.x1 + reach),
        y1 = math.min(height, region.y1 + reach);
    final w = x1 - x0, h = y1 - y0;
    final own = cv.Mat.zeros(h, w, cv.MatType.CV_8UC1);
    final ownPixels = own.data;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (region.labels.contains(labels[(y0 + y) * width + x0 + x])) {
          ownPixels[y * w + x] = 255;
        }
      }
    }
    final near = _bytes(cv.dilate(own, _ellipse(2 * reach + 1)));
    final votes = <_Region, int>{};
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (near[y * w + x] == 0) continue;
        final other = owner[labels[(y0 + y) * width + x0 + x]];
        if (other == null ||
            identical(other, region) ||
            other.area < _smallShare * area) {
          continue;
        }
        votes[other] = (votes[other] ?? 0) + 1;
      }
    }
    if (votes.isEmpty) continue;
    final target =
        votes.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    target.absorb(region);
    for (final l in region.labels) {
      owner[l] = target;
    }
    regions.remove(region);
  }
}

int _bordersTouched(_Region r, int width, int height, int margin) =>
    (r.x0 <= margin ? 1 : 0) +
    (r.y0 <= margin ? 1 : 0) +
    (r.x1 >= width - margin ? 1 : 0) +
    (r.y1 >= height - margin ? 1 : 0);

/// Whether [r] looks like the paper's edge or a frame rather than a figure: most of it lies in
/// the band along the borders, or it fills little of its box.
bool _isEdgeShaped(_Region r, Int32List labels, int width, int height) {
  if (r.area < _edgeMaxFill * r.width * r.height) return true;
  final band = (_borderBandShare * math.max(width, height)).round();
  var inBand = 0;
  for (var y = r.y0; y < r.y1; y++) {
    for (var x = r.x0; x < r.x1; x++) {
      if (!r.labels.contains(labels[y * width + x])) continue;
      if (x < band || y < band || x >= width - band || y >= height - band) {
        inBand++;
      }
    }
  }
  return inBand >= _edgeBandAreaShare * r.area;
}

/// The region as one part, or as several if it looks like touching figures: two or more
/// distance-transform peaks far enough apart, low solidity, and narrow necks between the
/// watershed parts.
List<_Part> _split(_Region region, Int32List labels, Uint8List gray,
    Uint8List lab, int paperLevel, int width, int area) {
  const pad = 2;
  final w = region.width + 2 * pad, h = region.height + 2 * pad;
  final mask = Uint8List(w * h);
  for (var y = region.y0; y < region.y1; y++) {
    for (var x = region.x0; x < region.x1; x++) {
      if (region.labels.contains(labels[y * width + x])) {
        mask[(y - region.y0 + pad) * w + x - region.x0 + pad] = 255;
      }
    }
  }
  _Part whole() =>
      _trimmed(mask, w, h, region.x0 - pad, region.y0 - pad, split: false);

  final maskMat = _matOf(mask, w, h);
  final (contours, _) =
      cv.findContours(maskMat, cv.RETR_EXTERNAL, cv.CHAIN_APPROX_SIMPLE);
  var hullArea = 0.0;
  for (final contour in contours) {
    hullArea += cv.contourArea(cv.VecPoint.fromMat(cv.convexHull(contour)));
  }
  if (hullArea <= 0 || region.area / hullArea >= _maxSolidityToSplit) {
    return [whole()];
  }

  final (distMat, _) = cv.distanceTransform(
      maskMat, cv.DIST_L2, cv.DIST_MASK_5, cv.DIST_LABEL_CCOMP);
  final dist = _floats(distMat);
  final (_, maxDist, _, _) = cv.minMaxLoc(distMat);
  final diagonal = math.sqrt(
      region.width * region.width + region.height * region.height.toDouble());
  final separation = _peakSeparationShare * diagonal;
  final peaks = _peaks(distMat, dist, w, h, maxDist * _peakShare, separation);
  if (peaks.length < 2) return [whole()];

  // Watershed on the inverted distance, seeded with a disc per peak; outside is background.
  final seeds = Int32List(w * h);
  for (var i = 0; i < peaks.length; i++) {
    final (px, py, d) = peaks[i];
    final radius = math.max(1.0, d * 0.3);
    for (var y = (py - radius).floor(); y <= (py + radius).ceil(); y++) {
      for (var x = (px - radius).floor(); x <= (px + radius).ceil(); x++) {
        if (x < 0 || y < 0 || x >= w || y >= h) continue;
        if ((x - px) * (x - px) + (y - py) * (y - py) > radius * radius) {
          continue;
        }
        if (mask[y * w + x] != 0) seeds[y * w + x] = i + 2;
      }
    }
  }
  for (var p = 0; p < mask.length; p++) {
    if (mask[p] == 0) seeds[p] = 1;
  }
  // Relief: outlines (the darkest strokes) are ridges, so each figure floods up to its
  // outline; the inverted distance breaks ties inside unoutlined paint.
  final outline = Uint8List(w * h);
  final outlineLevel = _outlineShare * paperLevel;
  for (var p = 0; p < outline.length; p++) {
    final y = p ~/ w + region.y0 - pad, x = p % w + region.x0 - pad;
    if (y < 0 || x < 0 || y >= gray.length ~/ width || x >= width) continue;
    if (gray[y * width + x] < outlineLevel) outline[p] = 255;
  }
  final ridges = _bytes(cv.gaussianBlur(_matOf(outline, w, h), (5, 5), 0));
  final relief = Uint8List(w * h);
  for (var p = 0; p < relief.length; p++) {
    final inward = 255 - (dist[p] / maxDist * 255).round().clamp(0, 255);
    relief[p] = (_reliefInk * ridges[p] + (1 - _reliefInk) * inward).round();
  }
  final markers = _int32Mat(seeds, w, h);
  cv.watershed(cv.cvtColor(_matOf(relief, w, h), cv.COLOR_GRAY2BGR), markers);
  final markerPixels = _int32s(markers);

  // Part per peak; silhouette pixels left without a peak (watershed lines, edge pixels the
  // background reached) go to a neighbouring part.
  final part = Int32List(w * h);
  final queue = <int>[];
  for (var p = 0; p < part.length; p++) {
    if (mask[p] == 0) {
      part[p] = -1;
    } else if (markerPixels[p] >= 2) {
      part[p] = markerPixels[p] - 2;
      queue.add(p);
    } else {
      part[p] = -2;
    }
  }
  for (var i = 0; i < queue.length; i++) {
    final p = queue[i];
    final x = p % w;
    for (final q in [if (x > 0) p - 1, if (x + 1 < w) p + 1, p - w, p + w]) {
      if (q < 0 || q >= part.length || part[q] != -2) continue;
      part[q] = part[p];
      queue.add(q);
    }
  }

  _fillUnassigned(part, w, h);
  _regroupRegions(part, outline, seeds, w, h, peaks.length);

  // Merge parts: small ones into the neighbour they share most boundary with, then
  // neighbours painted in the same colour (one figure's head and body, not two figures).
  final group = List.generate(peaks.length, (i) => i);
  int find(int i) => group[i] == i ? i : (group[i] = find(group[i]));
  final minSize = math.max(_smallShare * area, _minPartShare * region.area);
  while (true) {
    final sizes = <int, int>{};
    final colour = <int, List<double>>{};
    for (var p = 0; p < part.length; p++) {
      if (part[p] < 0) continue;
      final g = find(part[p]);
      sizes[g] = (sizes[g] ?? 0) + 1;
      if (outline[p] != 0) continue;
      final y = p ~/ w + region.y0 - pad, x = p % w + region.x0 - pad;
      if (y < 0 || x < 0 || y * width + x >= lab.length ~/ 3 || x >= width) {
        continue;
      }
      final sum = colour.putIfAbsent(g, () => [0, 0, 0, 0]);
      final q = (y * width + x) * 3;
      sum[0] += lab[q];
      sum[1] += lab[q + 1];
      sum[2] += lab[q + 2];
      sum[3]++;
    }
    if (sizes.length < 2) break;
    final contact = <(int, int), int>{};
    for (var p = 0; p < part.length; p++) {
      if (part[p] < 0) continue;
      final a = find(part[p]);
      for (final q in [
        if (p % w + 1 < w) p + 1,
        if (p + w < part.length) p + w
      ]) {
        if (part[q] < 0) continue;
        final b = find(part[q]);
        if (a == b) continue;
        final key = a < b ? (a, b) : (b, a);
        contact[key] = (contact[key] ?? 0) + 1;
      }
    }
    // Infinite unless both parts are painted: unpainted paper inside pencil outlines looks
    // the same in every figure.
    double colourDistance(int a, int b) {
      final ca = colour[a], cb = colour[b];
      if (ca == null || cb == null || ca[3] == 0 || cb[3] == 0) {
        return double.infinity;
      }
      double chroma(List<double> c) => math.sqrt(
          math.pow(c[1] / c[3] - 128, 2) + math.pow(c[2] / c[3] - 128, 2));
      if (chroma(ca) < _minPaintChroma || chroma(cb) < _minPaintChroma) {
        return double.infinity;
      }
      var sum = 0.0;
      for (var k = 0; k < 3; k++) {
        final d = ca[k] / ca[3] - cb[k] / cb[3];
        sum += d * d;
      }
      return math.sqrt(sum);
    }

    int? smallest;
    for (final g in sizes.keys) {
      if (sizes[g]! >= minSize) continue;
      if (smallest == null || sizes[g]! < sizes[smallest]!) smallest = g;
    }
    (int, int)? join;
    if (smallest != null) {
      for (final MapEntry(key: (a, b), value: n) in contact.entries) {
        if (a != smallest && b != smallest) continue;
        if (join == null || n > contact[join]!) join = (a, b);
      }
      if (join == null) {
        // Cut off from every other part: drop its pixels.
        for (var p = 0; p < part.length; p++) {
          if (part[p] >= 0 && find(part[p]) == smallest) part[p] = -1;
        }
        continue;
      }
      if (join.$1 == smallest) join = (join.$2, join.$1);
    } else {
      var best = _sameColour;
      for (final (a, b) in contact.keys) {
        final d = colourDistance(a, b);
        if (d < best) {
          best = d;
          join = (a, b);
        }
      }
    }
    if (join == null) break;
    group[find(join.$2)] = find(join.$1);
  }
  final groups = {
    for (final p in part)
      if (p >= 0) find(p)
  };
  if (groups.length < 2) return [whole()];
  return [
    for (final g in groups)
      _trimmed(
          Uint8List.fromList([
            for (var p = 0; p < part.length; p++)
              part[p] >= 0 && find(part[p]) == g ? 255 : 0
          ]),
          w,
          h,
          region.x0 - pad,
          region.y0 - pad,
          split: true),
  ];
}

/// Corrects the watershed where its flood order decided: the silhouette falls into regions
/// bounded by outlines; a region without a peak goes to the peak it is bound to most strongly
/// through shared outlines (a hedgehog's belly belongs to its spiky back, not to the owl
/// touching it at one end). Outline pixels then follow their nearest region.
void _regroupRegions(Int32List part, Uint8List outline, Int32List markers,
    int w, int h, int partCount) {
  final regionMask = Uint8List(w * h);
  for (var p = 0; p < part.length; p++) {
    if (part[p] >= 0 && outline[p] == 0) regionMask[p] = 255;
  }
  final labelMat = cv.Mat.empty();
  final count = cv.connectedComponents(
      _matOf(regionMask, w, h), labelMat, 4, cv.MatType.CV_32S, cv.CCL_DEFAULT);
  if (count < 3) return;
  final region = _int32s(labelMat);
  // Votes per region for its part (majority), and anchors (regions holding a peak's marker).
  final votes = List.generate(count, (_) => List.filled(partCount, 0));
  final anchored = List<int?>.filled(count, null);
  // A region holding several peaks leaks through gaps in its outline: it keeps the
  // watershed's assignment and takes no part in the regrouping.
  final mixed = List.filled(count, false);
  for (var p = 0; p < part.length; p++) {
    final r = region[p];
    if (r == 0) continue;
    votes[r][part[p]]++;
    if (markers[p] >= 2) {
      final peak = markers[p] - 2;
      if (anchored[r] != null && anchored[r] != peak) mixed[r] = true;
      anchored[r] = peak;
    }
  }
  final owner = [
    for (var r = 0; r < count; r++)
      anchored[r] ??
          (r == 0
              ? -1
              : List.generate(partCount, (i) => i)
                  .reduce((a, b) => votes[r][a] >= votes[r][b] ? a : b))
  ];
  // Contact between regions across an outline: pairs of regions within a few pixels of the
  // same outline pixel.
  const reach = 3;
  final contact = <int, Map<int, int>>{};
  for (var p = 0; p < part.length; p++) {
    if (outline[p] == 0 || part[p] < 0) continue;
    final x = p % w, y = p ~/ w;
    final near = <int>{};
    for (var dy = -reach; dy <= reach; dy++) {
      for (var dx = -reach; dx <= reach; dx++) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
        final r = region[ny * w + nx];
        if (r != 0) near.add(r);
      }
    }
    if (near.length < 2) continue;
    for (final a in near) {
      for (final b in near) {
        if (a == b) continue;
        final m = contact.putIfAbsent(a, () => {});
        m[b] = (m[b] ?? 0) + 1;
      }
    }
  }
  // Each region joins the peak it is bound to most strongly: the cheapest path through
  // neighbouring regions, where a long shared outline is cheap and a short one dear.
  final cost = List.filled(count, double.infinity);
  final done = List.filled(count, false);
  for (var r = 1; r < count; r++) {
    if (anchored[r] != null && !mixed[r]) cost[r] = 0;
  }
  while (true) {
    var r = -1;
    for (var k = 1; k < count; k++) {
      if (!done[k] && cost[k].isFinite && (r < 0 || cost[k] < cost[r])) r = k;
    }
    if (r < 0) break;
    done[r] = true;
    if (mixed[r]) continue;
    for (final MapEntry(key: other, value: n)
        in (contact[r] ?? const {}).entries) {
      if (done[other] || anchored[other] != null || mixed[other]) continue;
      final through = cost[r] + 1000 / n;
      if (through < cost[other]) {
        cost[other] = through;
        owner[other] = owner[r];
      }
    }
  }
  // Apply: region pixels take their region's part; outline pixels the nearest region's.
  final queue = <int>[];
  for (var p = 0; p < part.length; p++) {
    if (part[p] < 0) continue;
    if (region[p] != 0) {
      if (!mixed[region[p]]) part[p] = owner[region[p]];
      queue.add(p);
    } else {
      part[p] = -2;
    }
  }
  for (var i = 0; i < queue.length; i++) {
    final p = queue[i];
    final x = p % w;
    for (final q in [if (x > 0) p - 1, if (x + 1 < w) p + 1, p - w, p + w]) {
      if (q < 0 || q >= part.length || part[q] != -2) continue;
      part[q] = part[p];
      queue.add(q);
    }
  }
  _fillUnassigned(part, w, h);
}

/// Gives every silhouette pixel still without a part (-2) the part of the nearest assigned
/// pixel, searching across the background too: detached bits merged into a region (an eye, a
/// whisker) have no seed and are not reached by the flood.
void _fillUnassigned(Int32List part, int w, int h) {
  if (!part.contains(-2)) return;
  final nearest = Int32List(part.length)..fillRange(0, part.length, -1);
  final queue = <int>[];
  for (var p = 0; p < part.length; p++) {
    if (part[p] >= 0) {
      nearest[p] = part[p];
      queue.add(p);
    }
  }
  for (var i = 0; i < queue.length; i++) {
    final p = queue[i];
    final x = p % w;
    for (final q in [if (x > 0) p - 1, if (x + 1 < w) p + 1, p - w, p + w]) {
      if (q < 0 || q >= part.length || nearest[q] >= 0) continue;
      nearest[q] = nearest[p];
      queue.add(q);
    }
  }
  for (var p = 0; p < part.length; p++) {
    if (part[p] == -2) part[p] = math.max(0, nearest[p]);
  }
}

/// Distance-transform peaks: local maxima above [minDist], at least [separation] apart
/// (strongest first), as (x, y, distance).
List<(double, double, double)> _peaks(cv.Mat distMat, Float32List dist, int w,
    int h, double minDist, double separation) {
  final window = math.max(3, (separation / 2).round()) | 1;
  final local = _floats(cv.dilate(distMat, _ellipse(window)));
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

/// [mask] (w × h, its top left at [left], [top] in the working image) cut to its set pixels.
_Part _trimmed(Uint8List mask, int w, int h, int left, int top,
    {required bool split}) {
  final bounds = Mask(w, h, mask).bounds!;
  final cropped = Mask(w, h, mask).cropped(bounds);
  return (
    x: left + bounds.x,
    y: top + bounds.y,
    width: bounds.width,
    height: bounds.height,
    mask: cropped.pixels,
    split: split,
  );
}

/// [part] scaled from the working image back to the drawing's pixels, its box fitted to the
/// scaled mask; null if nothing is left.
Candidate? _toCandidate(
    _Part part, double scale, int fullWidth, int fullHeight) {
  final x0 = (part.x / scale).floor().clamp(0, fullWidth - 1);
  final y0 = (part.y / scale).floor().clamp(0, fullHeight - 1);
  final x1 = ((part.x + part.width) / scale).ceil().clamp(x0 + 1, fullWidth);
  final y1 = ((part.y + part.height) / scale).ceil().clamp(y0 + 1, fullHeight);
  final Uint8List pixels;
  if (scale == 1) {
    pixels = part.mask;
  } else {
    final scaled = cv.resize(
        _matOf(part.mask, part.width, part.height), (x1 - x0, y1 - y0),
        interpolation: cv.INTER_LINEAR);
    final (_, binary) = cv.threshold(scaled, 127, 255, cv.THRESH_BINARY);
    pixels = Uint8List.fromList(binary.data);
  }
  final mask = Mask(x1 - x0, y1 - y0, pixels);
  final bounds = mask.bounds;
  if (bounds == null) return null;
  return Candidate(
    box: PixelBox(
        x: x0 + bounds.x,
        y: y0 + bounds.y,
        width: bounds.width,
        height: bounds.height),
    mask: mask.cropped(bounds),
    fromSplit: part.split,
  );
}
