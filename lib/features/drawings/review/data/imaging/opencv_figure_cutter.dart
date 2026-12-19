// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../library/library.dart';
import '../../domain/cut_assist.dart';
import '../../domain/mask.dart';
import '../../domain/mask_ops.dart';
import '../../domain/review.dart';
import '../../domain/review_ports.dart';
import '../../../library/library_data.dart';

/// "Refine edge": width of the uncertain band on each side of the mask's edge, as a share of
/// the working image's long side (at least [_minBand] px). Inside the eroded mask is sure
/// foreground, outside the dilated mask sure background.
const _bandShare = 0.01;
const _minBand = 4;

/// GrabCut iterations.
const _grabCutIterations = 3;

/// Saved sprites: σ of the Gaussian that softens the alpha's edge (a 1–2 px soft edge).
const _spriteEdgeSigma = 0.7;

/// Saving: σ of the Gaussian that smooths the scaled-up mask before the threshold, in working
/// pixels. Linear interpolation alone keeps the working mask's stair steps at whole scales.
const _contourSigma = 0.7;

/// [FigureCutter] with OpenCV. Every call runs in a short-lived background isolate; images are
/// never logged.
final class OpenCvFigureCutter implements FigureCutter {
  const OpenCvFigureCutter();

  @override
  Future<ReviewImage> prepare(Uint8List drawing,
          {int maxLongSide = reviewLongSide}) =>
      Isolate.run(() => prepareSync(drawing, maxLongSide: maxLongSide));

  @override
  Future<Mask> refineEdge(ReviewImage image, Mask mask) =>
      Isolate.run(() => refineEdgeSync(image, mask));

  @override
  Future<List<Mask>> separate(
          ReviewImage image, Mask figure, List<MaskPoint> seeds,
          {List<int>? groups}) =>
      Isolate.run(() => separateSync(image, figure, seeds, groups: groups));

  @override
  Future<Mask?> cutInBox(ReviewImage image, NormRect box) =>
      Isolate.run(() => cutInBoxSync(image, box));

  @override
  Future<List<FigureCut?>> cutOut(Uint8List drawing, List<Mask> workMasks) =>
      Isolate.run(() => cutOutSync(drawing, workMasks));

  @override
  Future<Mask> readMask(Uint8List png) => Isolate.run(() => readMaskSync(png));

  @override
  Future<List<Mask?>> growWithInk(
          ReviewImage image, List<Mask?> masks, List<NormRect> boxes) =>
      Isolate.run(() => growWithInkSync(image, masks, boxes));

  @override
  Future<List<Mask>> trimToInk(ReviewImage image, List<Mask> masks) =>
      Isolate.run(() => trimToInkSync(image, masks));

  @override
  Future<List<Mask>> fillHoles(List<Mask> masks) =>
      Isolate.run(() => [for (final m in masks) fillHolesSync(m)]);
}

/// The decoded image; the caller owns it.
cv.Mat _decode(Uint8List bytes, [int flags = cv.IMREAD_COLOR]) {
  if (bytes.isEmpty) throw ArgumentError('Not a readable image');
  final mat = cv.imdecode(bytes, flags);
  if (mat.isEmpty) {
    mat.dispose();
    throw ArgumentError('Not a readable image');
  }
  return mat;
}

/// [OpenCvFigureCutter.prepare] on the calling isolate: the drawing scaled down (area
/// interpolation) to a long side of at most [maxLongSide], as PNG.
ReviewImage prepareSync(Uint8List drawing, {int maxLongSide = reviewLongSide}) {
  final mats = MatScope();
  try {
    final image = mats.track(_decode(drawing));
    final scale = math.min(1.0, maxLongSide / math.max(image.cols, image.rows));
    final width = math.max(1, (image.cols * scale).round());
    final height = math.max(1, (image.rows * scale).round());
    final small = scale < 1
        ? mats.track(
            cv.resize(image, (width, height), interpolation: cv.INTER_AREA))
        : image;
    final (ok, png) = cv.imencode('.png', small);
    if (!ok) throw StateError('PNG encoding failed');
    return ReviewImage(width: width, height: height, bytes: png);
  } finally {
    mats.dispose();
  }
}

/// Seed taps: radius of the marker disc at each seed, as a share of the working image's long
/// side (at least 2 px).
const _seedRadiusShare = 0.006;

/// One seed alone: cost of a step across the relief's highest ridge, in steps on flat ground.
const _ridgeCost = 48;

/// ...pixels whose geodesic cost from the tap is above the cost split (Otsu) times this are the
/// rest of the figure.
const _restCostFactor = 1.5;

/// One seed alone: marks as [rest] the figure pixels far from the tap at ([tx], [ty]) along the
/// relief (geodesic cost: one per step plus up to [_ridgeCost] for crossing an outline), split
/// at the cost distribution's Otsu level. False if nothing is far enough.
bool _markRest(Int32List markers, Uint8List mask, Uint8List relief, int w,
    int h, int tx, int ty, int rest) {
  if (tx < 0 || ty < 0 || tx >= w || ty >= h || mask[ty * w + tx] == 0) {
    return false;
  }
  const unreached = 1 << 30;
  final cost = Int32List(w * h)..fillRange(0, w * h, unreached);
  // Bucket queue: step costs are small integers.
  final buckets = <int, List<int>>{};
  final start = ty * w + tx;
  cost[start] = 0;
  buckets[0] = [start];
  var current = 0, pending = 1, maxCost = 0;
  while (pending > 0) {
    final bucket = buckets.remove(current);
    if (bucket == null) {
      current++;
      continue;
    }
    for (var i = 0; i < bucket.length; i++) {
      final p = bucket[i];
      pending--;
      if (cost[p] != current) continue;
      maxCost = math.max(maxCost, current);
      final x = p % w;
      for (final q in [if (x > 0) p - 1, if (x + 1 < w) p + 1, p - w, p + w]) {
        if (q < 0 || q >= mask.length || mask[q] == 0) continue;
        final c = current + 1 + relief[q] * _ridgeCost ~/ 255;
        if (c >= cost[q]) continue;
        cost[q] = c;
        (buckets[c] ??= []).add(q);
        pending++;
      }
    }
    current++;
  }
  if (maxCost == 0) return false;
  // Otsu over the reached costs.
  final histogram = List.filled(256, 0);
  var total = 0;
  for (var p = 0; p < cost.length; p++) {
    if (cost[p] == unreached) continue;
    histogram[cost[p] * 255 ~/ maxCost]++;
    total++;
  }
  var sum = 0.0;
  for (var t = 0; t < 256; t++) {
    sum += t * histogram[t];
  }
  var sumB = 0.0, weightB = 0, best = 0.0, level = 0;
  for (var t = 0; t < 256; t++) {
    weightB += histogram[t];
    if (weightB == 0) continue;
    final weightF = total - weightB;
    if (weightF == 0) break;
    sumB += t * histogram[t];
    final mB = sumB / weightB, mF = (sum - sumB) / weightF;
    final between = weightB * weightF * (mB - mF) * (mB - mF);
    if (between > best) {
      best = between;
      level = t;
    }
  }
  final threshold = level * maxCost / 255 * _restCostFactor;
  var any = false;
  for (var p = 0; p < cost.length; p++) {
    if (cost[p] == unreached || cost[p] <= threshold || markers[p] >= 2) {
      continue;
    }
    markers[p] = rest;
    any = true;
  }
  return any;
}

/// [OpenCvFigureCutter.separate] on the calling isolate. Markers: a small disc per seed (inside
/// the figure) and the outside of the figure; relief: the segmenter's outline relief. Pixels
/// the watershed leaves on its lines go to the nearest part.
List<Mask> separateSync(ReviewImage image, Mask figure, List<MaskPoint> seeds,
    {List<int>? groups}) {
  assert(groups == null || groups.length == seeds.length);
  // Seed i seeds part group(i); without groups, every seed is a part of its own.
  int group(int i) => groups == null ? i : groups[i];
  final partCount = seeds.isEmpty
      ? 0
      : groups == null
          ? seeds.length
          : groups.reduce(math.max) + 1;
  final mats = MatScope();
  try {
    final picture = mats.track(_decode(image.bytes));
    if (picture.cols != figure.width || picture.rows != figure.height) {
      throw ArgumentError('The mask (${figure.width} × ${figure.height}) must '
          'have the image\'s size (${picture.cols} × ${picture.rows})');
    }
    final bounds = figure.bounds;
    if (bounds == null || seeds.isEmpty) return [figure];
    const pad = 2;
    final x0 = math.max(0, bounds.x - pad), y0 = math.max(0, bounds.y - pad);
    final x1 = math.min(figure.width, bounds.x + bounds.width + pad);
    final y1 = math.min(figure.height, bounds.y + bounds.height + pad);
    final w = x1 - x0, h = y1 - y0;

    final grayAll =
        bytesOf(mats.track(cv.cvtColor(picture, cv.COLOR_BGR2GRAY)));
    final paperLevel = paperLevelOf(grayAll);
    final mask = Uint8List(w * h);
    final gray = Int16List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final q = (y0 + y) * figure.width + x0 + x;
        mask[y * w + x] = figure.pixels[q];
        gray[y * w + x] = grayAll[q];
      }
    }
    final maskMat = mats.track(matFromBytes(mask, w, h));
    final (distMat, distLabels) = cv.distanceTransform(
        maskMat, cv.DIST_L2, cv.DIST_MASK_5, cv.DIST_LABEL_CCOMP);
    mats
      ..track(distMat)
      ..track(distLabels);
    final dist = floatsOf(distMat);
    final (_, maxDist, _, _) = cv.minMaxLoc(distMat);
    final outline = outlineMap(gray, paperLevel);
    final relief = outlineRelief(outline, dist, maxDist, w, h);

    // Markers: 1 outside the figure, 2 + i around seed i (only on the figure's pixels).
    final markers = Int32List(w * h);
    for (var p = 0; p < mask.length; p++) {
      if (mask[p] == 0) markers[p] = 1;
    }
    final radius =
        math.max(2.0, _seedRadiusShare * math.max(figure.width, figure.height));
    // Each seed's own pixel first, then its disc where no other seed has claimed a pixel, so
    // seeds tapped close together keep a marker each.
    for (var i = 0; i < seeds.length; i++) {
      final x = (seeds[i].x - x0).floor(), y = (seeds[i].y - y0).floor();
      if (x < 0 || y < 0 || x >= w || y >= h || mask[y * w + x] == 0) continue;
      if (markers[y * w + x] < 2) markers[y * w + x] = group(i) + 2;
    }
    for (var i = 0; i < seeds.length; i++) {
      final sx = seeds[i].x - x0, sy = seeds[i].y - y0;
      for (var y = (sy - radius).floor(); y <= (sy + radius).ceil(); y++) {
        for (var x = (sx - radius).floor(); x <= (sx + radius).ceil(); x++) {
          if (x < 0 || y < 0 || x >= w || y >= h) continue;
          if ((x - sx) * (x - sx) + (y - sy) * (y - sy) > radius * radius) {
            continue;
          }
          if (mask[y * w + x] == 0 || markers[y * w + x] >= 2) continue;
          markers[y * w + x] = group(i) + 2;
        }
      }
    }
    final placed = {
      for (final m in markers)
        if (m >= 2) m
    };
    if (placed.isEmpty) return [figure];
    // One seed alone: the rest of the figure is seeded automatically at its distance peaks far
    // from the tap (where the automatic split would put its markers), so the tapped part comes
    // off the scribble or neighbour it is stuck to.
    final rest = partCount + 2;
    if (placed.length == 1) {
      final tap =
          seeds[List.generate(seeds.length, group).indexOf(placed.single - 2)];
      if (!_markRest(markers, mask, relief, w, h, (tap.x - x0).floor(),
          (tap.y - y0).floor(), rest)) {
        return [figure];
      }
    }
    final markerMat = mats.track(matFromInt32s(markers, w, h));
    cv.watershed(
        mats.track(cv.cvtColor(
            mats.track(matFromBytes(relief, w, h)), cv.COLOR_GRAY2BGR)),
        markerMat);
    final flooded = int32sOf(markerMat);

    // Part per seed. Outlines are ridges the first flood to reach runs along, so outline pixels,
    // like those left on watershed lines (or reached by the outside), go to the nearest part's
    // inside: every pixel of the figure ends in exactly one part.
    final part = Int32List(w * h)..fillRange(0, w * h, -1);
    final queue = <int>[];
    for (var p = 0; p < part.length; p++) {
      if (mask[p] != 0 && outline[p] == 0 && flooded[p] >= 2) {
        part[p] = flooded[p] - 2;
        queue.add(p);
      }
    }
    // A seed whose whole region is stroke (a stick figure) starts from its outline pixels.
    final started = {for (final p in queue) part[p]};
    for (var p = 0; p < part.length; p++) {
      final label = flooded[p] - 2;
      if (mask[p] != 0 && label >= 0 && !started.contains(label)) {
        part[p] = label;
        queue.add(p);
      }
    }
    for (var i = 0; i < queue.length; i++) {
      final p = queue[i];
      final x = p % w;
      for (final q in [if (x > 0) p - 1, if (x + 1 < w) p + 1, p - w, p + w]) {
        if (q < 0 || q >= part.length || part[q] >= 0) continue;
        part[q] = part[p];
        queue.add(q);
      }
    }
    final parts = [
      for (var i = 0; i <= partCount; i++)
        Mask.empty(figure.width, figure.height)
    ];
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = y * w + x;
        if (mask[p] == 0 || part[p] < 0) continue;
        parts[part[p]].pixels[(y0 + y) * figure.width + x0 + x] = 255;
      }
    }
    final nonEmpty = [
      for (final m in parts)
        if (!m.isEmpty) m
    ]..sort((a, b) => b.area.compareTo(a.area));
    return nonEmpty;
  } finally {
    mats.dispose();
  }
}

/// [OpenCvFigureCutter.refineEdge] on the calling isolate. GrabCut runs on the mask's box plus
/// a margin, initialised from the mask: eroded mask = sure foreground, outside the dilated mask
/// = sure background, the band between = probable foreground (inside the mask) or probable
/// background (outside).
Mask refineEdgeSync(ReviewImage image, Mask mask) {
  final mats = MatScope();
  try {
    final picture = mats.track(_decode(image.bytes));
    if (picture.cols != mask.width || picture.rows != mask.height) {
      throw ArgumentError('The mask (${mask.width} × ${mask.height}) must have '
          'the image\'s size (${picture.cols} × ${picture.rows})');
    }
    final bounds = mask.bounds;
    if (bounds == null) return mask;
    final band = math.max(
        _minBand, (math.max(mask.width, mask.height) * _bandShare).round());
    final margin = band * 3;
    final x0 = math.max(0, bounds.x - margin);
    final y0 = math.max(0, bounds.y - margin);
    final x1 = math.min(mask.width, bounds.x + bounds.width + margin);
    final y1 = math.min(mask.height, bounds.y + bounds.height + margin);
    final w = x1 - x0, h = y1 - y0;

    final region = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      region.setRange(
          y * w, (y + 1) * w, mask.pixels, (y0 + y) * mask.width + x0);
    }
    final regionMat = mats.track(matFromBytes(region, w, h));
    final kernel = mats.track(cv
        .getStructuringElement(cv.MORPH_ELLIPSE, (2 * band + 1, 2 * band + 1)));
    final eroded = bytesOf(mats.track(cv.erode(regionMat, kernel)));
    final dilated = bytesOf(mats.track(cv.dilate(regionMat, kernel)));
    final seeds = Uint8List(w * h);
    var background = 0;
    for (var i = 0; i < seeds.length; i++) {
      if (eroded[i] != 0) {
        seeds[i] = cv.GC_FGD;
      } else if (dilated[i] == 0) {
        seeds[i] = cv.GC_BGD;
        background++;
      } else {
        seeds[i] = region[i] != 0 ? cv.GC_PR_FGD : cv.GC_PR_BGD;
      }
    }
    // GrabCut needs background samples; a mask covering the whole image has none.
    if (background == 0) return mask;
    final crop =
        mats.track(mats.track(picture.region(cv.Rect(x0, y0, w, h))).clone());
    final gcMask = mats.track(matFromBytes(seeds, w, h));
    try {
      cv.grabCut(crop, gcMask, cv.Rect(0, 0, w, h), mats.track(cv.Mat.empty()),
          mats.track(cv.Mat.empty()), _grabCutIterations,
          mode: cv.GC_INIT_WITH_MASK);
    } on cv.CvException {
      return mask;
    }
    final labels = bytesOf(gcMask);
    final foreground = Uint8List(w * h);
    for (var i = 0; i < foreground.length; i++) {
      final label = labels[i];
      if (label == cv.GC_FGD || label == cv.GC_PR_FGD) foreground[i] = 1;
    }
    _peelPaper(crop, foreground, eroded, seeds, w, h);
    _dropLooseBits(foreground, eroded, w, h);
    final result = Mask.empty(mask.width, mask.height);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (foreground[y * w + x] != 0) {
          result.pixels[(y0 + y) * mask.width + x0 + x] = 255;
        }
      }
    }
    return result.isEmpty ? mask : result;
  } finally {
    mats.dispose();
  }
}

/// Cut assist: GrabCut runs on the grown box plus this share of its long side around it (the
/// background samples), at least [_minBand] px.
const _cutInBoxMarginShare = 0.15;

/// Cut assist: kernel of the closing that bridges gaps in the kept ink before the holes are
/// filled, as a share of the image's long side (the segmenter's closing).
const _cutInBoxCloseShare = 0.008;

/// [OpenCvFigureCutter.cutInBox] on the calling isolate. GrabCut is initialised with the AI's box
/// grown by [CutAssistRules.boxGrowth] ([grownBox]) (outside it sure background) on a crop around it; its
/// foreground is kept to the ink map ([inkMap], dilated by [CutAssistRules.inkDilation]), gaps
/// are bridged, holes filled, and the largest part is the figure. Null if that part is under
/// [CutAssistRules.minBoxShare] of the box, runs along [CutAssistRules.maxFullSides] sides of the
/// grown box, or GrabCut has no background to learn from.
Mask? cutInBoxSync(ReviewImage image, NormRect box) {
  final mats = MatScope();
  try {
    final picture = mats.track(_decode(image.bytes));
    final width = picture.cols, height = picture.rows;
    final grown = grownBox(box).toPixels(width, height);
    final margin = math.max(_minBand,
        (math.max(grown.width, grown.height) * _cutInBoxMarginShare).round());
    final x0 = math.max(0, grown.x - margin),
        y0 = math.max(0, grown.y - margin);
    final x1 = math.min(width, grown.x + grown.width + margin);
    final y1 = math.min(height, grown.y + grown.height + margin);
    final w = x1 - x0, h = y1 - y0;
    // GrabCut needs background samples outside the rectangle.
    if (w == grown.width && h == grown.height) return null;
    final crop =
        mats.track(mats.track(picture.region(cv.Rect(x0, y0, w, h))).clone());
    final gcMask = mats.track(cv.Mat.zeros(h, w, cv.MatType.CV_8UC1));
    final rect = cv.Rect(grown.x - x0, grown.y - y0, grown.width, grown.height);
    try {
      cv.grabCut(crop, gcMask, rect, mats.track(cv.Mat.empty()),
          mats.track(cv.Mat.empty()), _grabCutIterations,
          mode: cv.GC_INIT_WITH_RECT);
    } on cv.CvException {
      return null;
    }
    final labels = bytesOf(gcMask);

    // The ink map of the whole picture (the segmenter's, at the same working size), dilated.
    final grayMat = mats.track(cv.cvtColor(picture, cv.COLOR_BGR2GRAY));
    final paperLevel = paperLevelOf(bytesOf(grayMat));
    final longSide = math.max(width, height);
    final ink = mats
        .track(inkMap(picture, grayMat, paperLevel, width * height, longSide));
    final d = CutAssistRules.inkDilation;
    final inkNear = bytesOf(mats.track(cv.dilate(
        mats.track(ink.region(cv.Rect(x0, y0, w, h))),
        mats.track(cv.getStructuringElement(
            cv.MORPH_ELLIPSE, (2 * d + 1, 2 * d + 1))))));

    final kept = Uint8List(w * h);
    for (var i = 0; i < kept.length; i++) {
      final label = labels[i];
      if ((label == cv.GC_FGD || label == cv.GC_PR_FGD) && inkNear[i] != 0) {
        kept[i] = 255;
      }
    }
    final closeSize = math.max(3, (longSide * _cutInBoxCloseShare).round()) | 1;
    final closed = mats.track(cv.morphologyEx(
        mats.track(matFromBytes(kept, w, h)),
        cv.MORPH_CLOSE,
        mats.track(cv
            .getStructuringElement(cv.MORPH_ELLIPSE, (closeSize, closeSize)))));
    // Only inside the grown box (the closing can reach past it).
    final inBox = bytesOf(closed);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final inside = x >= rect.x &&
            y >= rect.y &&
            x < rect.x + rect.width &&
            y < rect.y + rect.height;
        if (!inside) inBox[y * w + x] = 0;
      }
    }
    // The largest outer contour, filled: holes inside the figure (an unpainted inside) close.
    final (contours, hierarchy) = cv.findContours(
        mats.track(matFromBytes(inBox, w, h)),
        cv.RETR_EXTERNAL,
        cv.CHAIN_APPROX_NONE);
    final Uint8List part;
    try {
      if (contours.isEmpty) return null;
      var best = 0;
      var bestArea = -1.0;
      for (var i = 0; i < contours.length; i++) {
        final a = cv.contourArea(contours[i]);
        if (a > bestArea) {
          best = i;
          bestArea = a;
        }
      }
      final filled = mats.track(cv.Mat.zeros(h, w, cv.MatType.CV_8UC1));
      cv.drawContours(filled, contours, best, cv.Scalar(255), thickness: -1);
      part = bytesOf(filled);
    } finally {
      contours.dispose();
      hierarchy.dispose();
    }

    final boxPixels = box.toPixels(width, height);
    var area = 0;
    for (final v in part) {
      if (v != 0) area++;
    }
    if (area <
        boxPixels.width * boxPixels.height * CutAssistRules.minBoxShare) {
      return null;
    }
    if (_fullSides(part, w, rect) >= CutAssistRules.maxFullSides) return null;
    final result = Mask.empty(width, height);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (part[y * w + x] != 0) {
          result.pixels[(y0 + y) * width + x0 + x] = 255;
        }
      }
    }
    return result;
  } finally {
    mats.dispose();
  }
}

/// How many sides of [rect] (in the [w]-wide [part]) the part covers along at least
/// [CutAssistRules.fullSideShare] of their length.
int _fullSides(Uint8List part, int w, cv.Rect rect) {
  int along(int count, bool Function(int i) set) {
    var n = 0;
    for (var i = 0; i < count; i++) {
      if (set(i)) n++;
    }
    return n;
  }

  final left = rect.x, top = rect.y;
  final right = rect.x + rect.width - 1, bottom = rect.y + rect.height - 1;
  final share = CutAssistRules.fullSideShare;
  return [
    along(rect.height, (i) => part[(top + i) * w + left] != 0) >=
        rect.height * share,
    along(rect.height, (i) => part[(top + i) * w + right] != 0) >=
        rect.height * share,
    along(rect.width, (i) => part[top * w + left + i] != 0) >=
        rect.width * share,
    along(rect.width, (i) => part[bottom * w + left + i] != 0) >=
        rect.width * share,
  ].where((full) => full).length;
}

/// Paper-coloured pixels (Lab distance to the paper below this) at the edge of a figure are
/// paper, not figure.
const _paperDistance = 20.0;

/// Takes paper back off [foreground] (GrabCut's result, [w] × [h]): from the result's edge,
/// paper-coloured pixels outside the sure foreground ([eroded]) are removed, as far as they
/// connect through paper. GrabCut keeps such a margin when a figure has paper-light parts (a
/// light belly, an unpainted inside); the figure's edge is where its ink starts, and the
/// paper inside an outline stays because the outline blocks the way in. The paper colour is
/// the median of the sure background ([seeds] == `GC_BGD`).
void _peelPaper(cv.Mat crop, Uint8List foreground, Uint8List eroded,
    Uint8List seeds, int w, int h) {
  final labMat = cv.cvtColor(crop, cv.COLOR_BGR2Lab);
  final Uint8List lab;
  try {
    lab = bytesOf(labMat);
  } finally {
    labMat.dispose();
  }
  final histograms = List.generate(3, (_) => List.filled(256, 0));
  var count = 0;
  for (var i = 0; i < seeds.length; i++) {
    if (seeds[i] != cv.GC_BGD) continue;
    for (var c = 0; c < 3; c++) {
      histograms[c][lab[i * 3 + c]]++;
    }
    count++;
  }
  if (count == 0) return;
  final paper = [
    for (final histogram in histograms) _median(histogram, count),
  ];
  bool paperLike(int i) {
    final dl = lab[i * 3] - paper[0],
        da = lab[i * 3 + 1] - paper[1],
        db = lab[i * 3 + 2] - paper[2];
    return dl * dl + da * da + db * db < _paperDistance * _paperDistance;
  }

  bool peelable(int i) => foreground[i] != 0 && eroded[i] == 0 && paperLike(i);
  final queue = Int32List(w * h);
  final queued = Uint8List(w * h);
  var head = 0, tail = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (!peelable(i)) continue;
      var edge = x == 0 || y == 0 || x == w - 1 || y == h - 1;
      for (var dy = -1; dy <= 1 && !edge; dy++) {
        for (var dx = -1; dx <= 1 && !edge; dx++) {
          edge = foreground[(y + dy) * w + x + dx] == 0;
        }
      }
      if (edge) {
        queue[tail++] = i;
        queued[i] = 1;
      }
    }
  }
  while (head < tail) {
    final i = queue[head++];
    foreground[i] = 0;
    final x = i % w, y = i ~/ w;
    for (var dy = -1; dy <= 1; dy++) {
      final ny = y + dy;
      if (ny < 0 || ny >= h) continue;
      for (var dx = -1; dx <= 1; dx++) {
        final nx = x + dx;
        if (nx < 0 || nx >= w) continue;
        final n = ny * w + nx;
        if (queued[n] != 0 || !peelable(n)) continue;
        queued[n] = 1;
        queue[tail++] = n;
      }
    }
  }
}

/// Loose bits below this share of the result are specks.
const _speckShare = 0.005;

/// Removes small pieces of [foreground] that don't reach the sure foreground ([eroded]):
/// specks GrabCut left in the band. Larger loose pieces (a balloon's string) stay. Nothing is
/// removed if there is no sure foreground (a thin figure).
void _dropLooseBits(Uint8List foreground, Uint8List eroded, int w, int h) {
  if (!eroded.any((v) => v != 0)) return;
  final int count;
  final Int32List labels;
  final mats = MatScope();
  try {
    final labelMat = mats.track(cv.Mat.empty()),
        stats = mats.track(cv.Mat.empty()),
        centroids = mats.track(cv.Mat.empty());
    final binary = mats.track(
        matFromBytes([for (final v in foreground) v != 0 ? 255 : 0], w, h));
    count = cv.connectedComponentsWithStats(binary, labelMat, stats, centroids,
        8, cv.MatType.CV_32S, cv.CCL_DEFAULT);
    labels = int32sOf(labelMat);
  } finally {
    mats.dispose();
  }
  final areas = List.filled(count, 0);
  var total = 0;
  for (final label in labels) {
    if (label > 0) {
      areas[label]++;
      total++;
    }
  }
  final keep = Uint8List(count);
  for (var label = 1; label < count; label++) {
    if (areas[label] >= total * _speckShare) keep[label] = 1;
  }
  for (var i = 0; i < labels.length; i++) {
    if (eroded[i] != 0 && labels[i] > 0) keep[labels[i]] = 1;
  }
  for (var i = 0; i < labels.length; i++) {
    if (labels[i] > 0 && keep[labels[i]] == 0) foreground[i] = 0;
  }
}

int _median(List<int> histogram, int count) {
  var seen = 0;
  for (var v = 0; v < histogram.length; v++) {
    seen += histogram[v];
    if (seen * 2 >= count) return v;
  }
  return histogram.length - 1;
}

/// [OpenCvFigureCutter.cutOut] on the calling isolate: each working mask scaled up smoothly
/// ([smoothMaskToDrawing]); the mask PNG is binary, the sprite's alpha is the mask with a soft
/// edge ([softAlpha]).
List<FigureCut?> cutOutSync(Uint8List drawing, List<Mask> workMasks) {
  final image = _decode(drawing);
  try {
    // The measured look (ADR-0014) needs the paper colour; a failed measurement only leaves
    // the figure for the background measuring.
    Lab? paper;
    try {
      paper = sheetOf(image).paperLab;
    } on Object {
      paper = null;
    }
    return [
      for (final work in workMasks)
        if (smoothMaskToDrawing(work, image.cols, image.rows) case final cut?)
          _cut(image, cut.box, cut.mask, paper)
        else
          null,
    ];
  } finally {
    image.dispose();
  }
}

FigureCut _cut(cv.Mat image, PixelBox box, Mask mask, Lab? paper) {
  final alpha = softAlpha(mask);
  MeasuredLook? look;
  if (paper != null) {
    try {
      look = measureCut(image, box, alpha, paper);
    } on Object {
      look = null;
    }
  }
  return FigureCut(
    box: box,
    spritePng: _spritePng(image, box, alpha),
    maskPng: _maskPng(mask),
    look: look,
  );
}

/// [work] (a mask of the whole drawing at working resolution) scaled to the drawing's
/// [drawingWidth] × [drawingHeight] pixels with linear interpolation, smoothed with a Gaussian
/// of σ = 0.7 working pixels when scaled up, and thresholded at 128, so the contour is smooth
/// instead of stepping by the scale; trimmed to the figure's box in the drawing. Parts
/// narrower than 3 working pixels (thin arms, pen lines, loose pixels), which the smoothing
/// would wipe out, are added back at nearest-neighbour scale. Null only if [work] is empty.
({PixelBox box, Mask mask})? smoothMaskToDrawing(
    Mask work, int drawingWidth, int drawingHeight) {
  final bounds = work.bounds;
  if (bounds == null) return null;
  final sx = drawingWidth / work.width, sy = drawingHeight / work.height;
  // The figure's box in the working mask, two pixels wider on each side (interpolation and
  // smoothing reach beyond the mask).
  const pad = 2;
  final cx0 = math.max(0, bounds.x - pad), cy0 = math.max(0, bounds.y - pad);
  final cx1 = math.min(work.width, bounds.x + bounds.width + pad);
  final cy1 = math.min(work.height, bounds.y + bounds.height + pad);
  final cw = cx1 - cx0, ch = cy1 - cy0;
  final crop = Uint8List(cw * ch);
  for (var y = 0; y < ch; y++) {
    crop.setRange(
        y * cw, (y + 1) * cw, work.pixels, (cy0 + y) * work.width + cx0);
  }
  // The same area in the drawing.
  final x0 = math.max(0, (cx0 * sx).floor());
  final y0 = math.max(0, (cy0 * sy).floor());
  final x1 = math.min(drawingWidth, (cx1 * sx).ceil());
  final y1 = math.min(drawingHeight, (cy1 * sy).ceil());
  final w = x1 - x0, h = y1 - y0;
  // Pixel centres map onto pixel centres: drawing pixel x0 + x sits at working position
  // (x0 + x + 0.5) / sx - 0.5, i.e. crop pixel x / sx + (x0 + 0.5) / sx - 0.5 - cx0.
  final mats = MatScope();
  try {
    final transform =
        mats.track(cv.Mat.fromList(2, 3, cv.MatType.CV_64FC1, <double>[
      sx, 0.0, sx * (cx0 + 0.5) - (x0 + 0.5), //
      0.0, sy, sy * (cy0 + 0.5) - (y0 + 0.5),
    ]));
    final cropMat = mats.track(matFromBytes(crop, cw, ch));
    var scaled = mats.track(cv.warpAffine(cropMat, transform, (w, h),
        flags: cv.INTER_LINEAR, borderMode: cv.BORDER_REPLICATE));
    final scale = math.max(sx, sy);
    if (scale > 1) {
      scaled = mats.track(cv.gaussianBlur(scaled, (0, 0), _contourSigma * scale,
          borderType: cv.BORDER_REPLICATE));
    }
    final pixels = bytesOf(scaled);
    for (var i = 0; i < pixels.length; i++) {
      pixels[i] = pixels[i] >= 128 ? 255 : 0;
    }
    // The thin parts: what an opening with a 3 × 3 square takes away.
    final opened = bytesOf(mats.track(cv.morphologyEx(cropMat, cv.MORPH_OPEN,
        mats.track(cv.getStructuringElement(cv.MORPH_RECT, (3, 3))))));
    final thin = Uint8List(crop.length);
    var anyThin = false;
    for (var i = 0; i < crop.length; i++) {
      if (crop[i] != 0 && opened[i] == 0) {
        thin[i] = 255;
        anyThin = true;
      }
    }
    if (anyThin) {
      final thinScaled = bytesOf(mats.track(cv.warpAffine(
          mats.track(matFromBytes(thin, cw, ch)), transform, (w, h),
          flags: cv.INTER_NEAREST, borderMode: cv.BORDER_CONSTANT)));
      for (var i = 0; i < pixels.length; i++) {
        if (thinScaled[i] != 0) pixels[i] = 255;
      }
    }
    final trimmed = Mask(w, h, pixels).trimmed();
    if (trimmed == null) return null;
    final b = trimmed.box;
    return (
      box: PixelBox(x: x0 + b.x, y: y0 + b.y, width: b.width, height: b.height),
      mask: trimmed.mask,
    );
  } finally {
    mats.dispose();
  }
}

/// The sprite alpha of [mask]: opaque inside the mask, and outside it the mask blurred with a
/// Gaussian of σ = 0.7 px, a 1–2 px soft edge (thin lines stay opaque). The box stays the
/// mask's tight box (the stage stands figures on its bottom), so the soft edge ends at the
/// box's border. Thresholded at 128 it gives the mask back except that 1 px notches fill, so a
/// sprite still stands in for a lost mask file ([readMaskSync]).
Uint8List softAlpha(Mask mask) => withMats((mats) {
      final maskMat =
          mats.track(matFromBytes(mask.pixels, mask.width, mask.height));
      final blurred = mats.track(cv.gaussianBlur(
          maskMat, (0, 0), _spriteEdgeSigma,
          borderType: cv.BORDER_CONSTANT));
      return bytesOf(mats.track(cv.max(blurred, maskMat)));
    });

/// The RGBA PNG of [box] in [image] (BGR) with [alpha] (of [box]'s size).
Uint8List _spritePng(cv.Mat image, PixelBox box, Uint8List alpha) {
  if (!box.fitsIn(image.cols, image.rows)) {
    throw ArgumentError.value(box, 'box', 'outside the drawing');
  }
  return withMats((mats) {
    final crop =
        mats.track(image.region(cv.Rect(box.x, box.y, box.width, box.height)));
    final channels = mats.track(cv.split(crop));
    final rgba = mats.track(cv.merge(mats.track(cv.VecMat.fromList([
      mats.track(channels[0]),
      mats.track(channels[1]),
      mats.track(channels[2]),
      mats.track(matFromBytes(alpha, box.width, box.height)),
    ]))));
    final (ok, png) = cv.imencode('.png', rgba);
    if (!ok) throw StateError('PNG encoding failed');
    return png;
  });
}

Uint8List _maskPng(Mask mask) => withMats((mats) {
      final (ok, png) = cv.imencode('.png',
          mats.track(matFromBytes(mask.pixels, mask.width, mask.height)));
      if (!ok) throw StateError('PNG encoding failed');
      return png;
    });

/// [OpenCvFigureCutter.readMask] on the calling isolate: grey levels (or a sprite's alpha) from
/// 128 on are inside.
Mask readMaskSync(Uint8List png) => withMats((mats) {
      final mat = mats.track(_decode(png, cv.IMREAD_UNCHANGED));
      final channel = switch (mat.channels) {
        1 => mat,
        4 => mats.track(mats.track(cv.split(mat))[3]),
        _ => mats.track(cv.cvtColor(mat, cv.COLOR_BGR2GRAY)),
      };
      final pixels = bytesOf(channel);
      for (var i = 0; i < pixels.length; i++) {
        pixels[i] = pixels[i] >= 128 ? 255 : 0;
      }
      return Mask(mat.cols, mat.rows, pixels);
    });

/// The drawing's ink ([inkMap]) of [image] and its pieces: strokes and paint bridged across
/// [CutAssistRules.inkGapShare] of the long side, labelled 8-connected (0: no ink nearby).
({Uint8List ink, Int32List labels, int count}) _inkPieces(ReviewImage image) =>
    withMats((mats) {
      final picture = mats.track(_decode(image.bytes));
      final w = picture.cols, h = picture.rows;
      final gray = mats.track(cv.cvtColor(picture, cv.COLOR_BGR2GRAY));
      final longSide = math.max(w, h);
      final ink = mats.track(
          inkMap(picture, gray, paperLevelOf(bytesOf(gray)), w * h, longSide));
      final gap = math.max(1, (longSide * CutAssistRules.inkGapShare).round());
      final bridged = mats.track(cv.dilate(
          ink,
          mats.track(cv.getStructuringElement(
              cv.MORPH_ELLIPSE, (2 * gap + 1, 2 * gap + 1)))));
      final labelMat = mats.track(cv.Mat.empty());
      final count = cv.connectedComponents(
          bridged, labelMat, 8, cv.MatType.CV_32S, cv.CCL_DEFAULT);
      return (
        ink: Uint8List.fromList(bytesOf(ink)),
        labels: Int32List.fromList(int32sOf(labelMat)),
        count: count,
      );
    });

/// [OpenCvFigureCutter.growWithInk] on the calling isolate (the cut-out spike's "grown with ink
/// pieces", plan cut-out-fix): each mask grows by the ink pieces it touches that lie at least half
/// inside its finding's grown box ([grownBox]) and at most a third in the other masks, until
/// nothing is added; only a piece's ink inside the grown box is added; then holes are filled.
List<Mask?> growWithInkSync(
    ReviewImage image, List<Mask?> masks, List<NormRect> boxes) {
  assert(masks.length == boxes.length);
  if (masks.every((m) => m == null)) return [...masks];
  final pieces = _inkPieces(image);
  final width = image.width, height = image.height;
  final labels = pieces.labels, ink = pieces.ink, count = pieces.count;
  // Every piece's pixels, once.
  final starts = Int32List(count + 1);
  for (final l in labels) {
    starts[l]++;
  }
  var sum = 0;
  for (var l = 0; l <= count; l++) {
    final n = starts[l];
    starts[l] = sum;
    sum += n;
  }
  final order = Int32List(labels.length);
  final fill = Int32List.fromList(starts);
  for (var p = 0; p < labels.length; p++) {
    order[fill[labels[p]]++] = p;
  }
  Iterable<int> pixelsOf(int l) sync* {
    final end = l == count ? labels.length : starts[l + 1];
    for (var i = starts[l]; i < end; i++) {
      yield order[i];
    }
  }

  final result = <Mask?>[];
  for (final (i, mask) in masks.indexed) {
    if (mask == null) {
      result.add(null);
      continue;
    }
    if (mask.width != width || mask.height != height) {
      throw ArgumentError('mask of the wrong size');
    }
    final claimed = Uint8List(width * height);
    for (final (k, other) in masks.indexed) {
      if (k == i || other == null) continue;
      for (var p = 0; p < claimed.length; p++) {
        if (other.pixels[p] != 0) claimed[p] = 1;
      }
    }
    final b = grownBox(boxes[i]).toPixels(width, height);
    bool inBox(int p) {
      final x = p % width, y = p ~/ width;
      return x >= b.x && x < b.x + b.width && y >= b.y && y < b.y + b.height;
    }

    final size = Int32List(count),
        insideBox = Int32List(count),
        taken = Int32List(count);
    for (var p = 0; p < labels.length; p++) {
      final l = labels[p];
      if (l == 0) continue;
      size[l]++;
      if (inBox(p)) insideBox[l]++;
      if (claimed[p] != 0) taken[l]++;
    }
    bool eligible(int l) =>
        l != 0 && insideBox[l] * 2 >= size[l] && taken[l] * 3 <= size[l];
    final out = Uint8List.fromList(mask.pixels);
    final added = List.filled(count, false);
    var changed = true;
    while (changed) {
      changed = false;
      final touched = <int>{};
      for (var p = 0; p < labels.length; p++) {
        if (out[p] != 0) touched.add(labels[p]);
      }
      for (final l in touched) {
        if (added[l] || !eligible(l)) continue;
        added[l] = true;
        changed = true;
        for (final p in pixelsOf(l)) {
          if (ink[p] != 0 && inBox(p)) out[p] = 255;
        }
      }
    }
    result.add(fillHolesSync(Mask(width, height, out)));
  }
  return result;
}

/// [OpenCvFigureCutter.trimToInk] on the calling isolate: each mask kept to the ink map dilated
/// by [CutAssistRules.trimGap] pixels (an ellipse).
List<Mask> trimToInkSync(ReviewImage image, List<Mask> masks) {
  if (masks.isEmpty) return const [];
  final pieces = _inkPieces(image);
  final width = image.width, height = image.height;
  final near = withMats((mats) {
    const g = CutAssistRules.trimGap;
    return Uint8List.fromList(bytesOf(mats.track(cv.dilate(
        mats.track(matFromBytes(pieces.ink, width, height)),
        mats.track(cv.getStructuringElement(
            cv.MORPH_ELLIPSE, (2 * g + 1, 2 * g + 1)))))));
  });
  return [
    for (final mask in masks)
      () {
        final out = Uint8List(width * height);
        for (var p = 0; p < out.length; p++) {
          if (mask.pixels[p] != 0 && near[p] != 0) out[p] = 255;
        }
        return Mask(width, height, out);
      }(),
  ];
}

/// [OpenCvFigureCutter.fillHoles] for one mask on the calling isolate.
Mask fillHolesSync(Mask mask) => withMats((mats) {
      final mat =
          mats.track(matFromBytes(mask.pixels, mask.width, mask.height));
      final (contours, hierarchy) =
          cv.findContours(mat, cv.RETR_EXTERNAL, cv.CHAIN_APPROX_SIMPLE);
      try {
        cv.drawContours(mat, contours, -1, cv.Scalar.all(255), thickness: -1);
      } finally {
        contours.dispose();
        hierarchy.dispose();
      }
      return Mask(mask.width, mask.height, Uint8List.fromList(bytesOf(mat)));
    });
