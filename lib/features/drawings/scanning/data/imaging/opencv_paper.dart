// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../domain/paper_corners.dart';
import '../../domain/scan_ports.dart';
import '../../../library/library_data.dart';

/// Long side the photo is reduced to before looking for the paper.
const _detectLongSide = 1000;

/// Long side of the preview the corner editor shows.
const _previewLongSide = 1600;

/// A found quadrilateral must cover at least this share of the photo...
const _minPaperShare = 0.2;

/// ...and at most this share: a "quad" that is the whole frame is the photo border, not the
/// sheet's edge (the sheet fills the frame), so the inset fallback is used instead.
const _maxPaperShare = 0.95;

/// How much lighter (0–255 grey levels) the sheet must be than its surroundings.
const _minPaperContrast = 12.0;

/// Table strips: saturation (0–255, blurred) from which a border pixel counts as table (wood is
/// coloured; shaded paper stays grey, so shadows are not taken for the table)...
const _tableSaturation = 40.0;

/// ...a strip is at most this share of the photo's long side deep...
const _maxStripShare = 0.12;

/// ...and a side has one if at least this share of its border pixels starts a run of table.
const _minStripCoverage = 0.4;

/// Sides without a strip are inset by this share when a strip is trimmed elsewhere.
const _stripInset = 0.01;

/// JPEG quality of the stored drawing.
const _jpegQuality = 90;

/// [PaperScanner] with OpenCV. Every call runs in a short-lived background isolate, so a
/// 12-megapixel photo never blocks the UI. Images are never logged.
final class OpenCvPaper implements PaperScanner {
  const OpenCvPaper();

  @override
  Future<PaperDetection> findPaper(Uint8List photo) =>
      Isolate.run(() => findPaperSync(photo));

  @override
  Future<Uint8List> straighten(Uint8List photo, PaperCorners corners,
          {int maxLongSide = 2048}) =>
      Isolate.run(
          () => straightenSync(photo, corners, maxLongSide: maxLongSide));
}

/// The decoded photo; the caller owns it.
cv.Mat _decode(Uint8List bytes) {
  // IMREAD_COLOR applies the EXIF orientation, so the pixels are upright as shown by the
  // gallery; the preview is re-encoded from these pixels, so editor and warp agree.
  final mat = cv.imdecode(bytes, cv.IMREAD_COLOR);
  if (mat.isEmpty) {
    mat.dispose();
    throw ArgumentError('Not a readable image');
  }
  return mat;
}

/// Finds the sheet: the largest convex quadrilateral covering 20–95 % of the photo, from the
/// edges and from a brightness threshold (paper is lighter than most tables). A sheet that fills
/// the frame except for thin table strips along its edges gets the strips trimmed. Falls back to
/// the whole photo with a 3 % inset.
PaperDetection findPaperSync(Uint8List photo) {
  final mats = MatScope();
  try {
    final image = mats.track(_decode(photo));
    final width = image.cols, height = image.rows;
    final scale = math.min(1.0, _detectLongSide / math.max(width, height));
    final small = mats.track(scale < 1
        ? cv.resize(image, ((width * scale).round(), (height * scale).round()),
            interpolation: cv.INTER_AREA)
        : image.clone());
    // "Paperness": HSV value minus saturation. White paper is high, wood and dark tables low,
    // which separates them better than plain brightness.
    final hsv =
        mats.track(cv.split(mats.track(cv.cvtColor(small, cv.COLOR_BGR2HSV))));
    final saturation = mats.track(hsv[1]);
    final paperness = mats.track(cv.subtract(mats.track(hsv[2]), saturation));
    final blurred = mats.track(cv.gaussianBlur(paperness, (5, 5), 0));
    final kernel = mats.track(cv.getStructuringElement(cv.MORPH_RECT, (5, 5)));

    final edges =
        mats.track(cv.dilate(mats.track(cv.canny(blurred, 40, 120)), kernel));
    // Otsu splits strokes from paper; a second Otsu among the light pixels splits the paper from
    // a light table (wood). A closing with a large kernel fills the strokes, so the sheet is solid.
    final (_, bright) =
        cv.threshold(blurred, 0, 255, cv.THRESH_BINARY | cv.THRESH_OTSU);
    mats.track(bright);
    final (_, brightest) = cv.threshold(
        blurred, 0, 255, cv.THRESH_BINARY | cv.THRESH_OTSU,
        mask: bright);
    mats.track(brightest);
    final fillSize = math.max(3, math.max(small.cols, small.rows) ~/ 25);
    final fill = mats
        .track(cv.getStructuringElement(cv.MORPH_RECT, (fillSize, fillSize)));
    final closed = mats.track(cv.morphologyEx(bright, cv.MORPH_CLOSE, fill));
    final closedBrightest =
        mats.track(cv.morphologyEx(brightest, cv.MORPH_CLOSE, fill));

    final smallArea = small.cols * small.rows.toDouble();
    List<PaperPoint>? best;
    var bestArea = 0.0;
    for (final mask in [edges, closed, closedBrightest]) {
      final (contours, hierarchy) =
          cv.findContours(mask, cv.RETR_EXTERNAL, cv.CHAIN_APPROX_SIMPLE);
      mats
        ..track(contours)
        ..track(hierarchy);
      for (final contour in contours) {
        final hull =
            mats.track(cv.VecPoint.fromMat(mats.track(cv.convexHull(contour))));
        final area = cv.contourArea(hull);
        if (area < _minPaperShare * smallArea ||
            area > _maxPaperShare * smallArea ||
            area <= bestArea) {
          continue;
        }
        final quad = _quadOf(hull);
        if (quad == null || !_isPaperEdge(paperness, quad)) continue;
        best = [for (final p in quad) PaperPoint(p.x / scale, p.y / scale)];
        bestArea = area;
      }
    }

    var corners = best == null ? null : PaperCorners.ordered(best);
    if (corners == null || !corners.isConvex) {
      final trimmed = _trimTableStrips(saturation);
      corners = trimmed == null
          ? null
          : PaperCorners.ordered([
              for (final p in trimmed)
                PaperPoint(p.x * (width - 1), p.y * (height - 1))
            ]);
    }
    final found = corners != null && corners.isConvex;

    final previewScale =
        math.min(1.0, _previewLongSide / math.max(width, height));
    final preview = previewScale < 1
        ? mats.track(cv.resize(image,
            ((width * previewScale).round(), (height * previewScale).round()),
            interpolation: cv.INTER_AREA))
        : image;
    return PaperDetection(
      width: width,
      height: height,
      corners: found ? corners : PaperCorners.inset(width, height),
      found: found,
      preview: _encodeJpeg(preview, 85),
    );
  } finally {
    mats.dispose();
  }
}

/// Paper is light and colourless; a table is darker or coloured (wood). Compares that
/// "paperness" (HSV value minus saturation) in a thin band just inside the quadrilateral with a
/// band just outside it. A quadrilateral drawn *on* a sheet that fills the frame (a house, a
/// wardrobe) has paper on both sides, so it is not taken for the sheet.
bool _isPaperEdge(cv.Mat paperness, List<({double x, double y})> quad) =>
    withMats((mats) {
      final rows = paperness.rows, cols = paperness.cols;
      final inside = mats.track(cv.Mat.zeros(rows, cols, cv.MatType.CV_8UC1));
      cv.fillPoly(
        inside,
        mats.track(cv.VecVecPoint.fromList([
          [for (final p in quad) cv.Point(p.x.round(), p.y.round())]
        ])),
        cv.Scalar(255),
      );
      final band = math.max(3, (math.max(rows, cols) * 0.03).round());
      final kernel =
          mats.track(cv.getStructuringElement(cv.MORPH_RECT, (band, band)));
      final innerBand =
          mats.track(cv.subtract(inside, mats.track(cv.erode(inside, kernel))));
      final outerBand = mats
          .track(cv.subtract(mats.track(cv.dilate(inside, kernel)), inside));
      if (cv.countNonZero(outerBand) < 0.25 * cv.countNonZero(innerBand)) {
        return false; // The quad hugs the photo's border: nothing outside to compare.
      }
      final paperInside = cv.mean(paperness, mask: innerBand).val1;
      final paperOutside = cv.mean(paperness, mask: outerBand).val1;
      return paperInside - paperOutside >= _minPaperContrast;
    });

/// A sheet filling the frame except for table strips along one or more edges: per side, the
/// depth of the run of coloured (table) pixels from each border pixel inward; a side where at
/// least [_minStripCoverage] of the border starts such a run gets a line fitted through those
/// depths (a slanted strip or a wedge), the others an inset of [_stripInset]. Returns the corners
/// normalized to the photo (top left, top right, bottom right, bottom left), or null if no side
/// has a strip.
List<({double x, double y})>? _trimTableStrips(cv.Mat saturation) {
  final sat = withMats(
      (mats) => bytesOf(mats.track(cv.gaussianBlur(saturation, (9, 9), 0))));
  final w = saturation.cols, h = saturation.rows;
  final maxDepth = (_maxStripShare * math.max(w, h)).round();

  // Per side: normalized depth (share of the photo across that side) at a normalized position.
  double Function(double)? side(
      int length, int across, int Function(int, int) at) {
    final xs = <double>[], ys = <double>[];
    for (var i = 0; i < length; i++) {
      var k = 0;
      while (k < maxDepth && sat[at(i, k)] > _tableSaturation) {
        k++;
      }
      // A run as deep as the limit is no thin strip (a coloured drawing, or no paper at all).
      if (k > 0 && k < maxDepth) {
        xs.add(i / (length - 1));
        ys.add(k / across);
      }
    }
    if (xs.length < _minStripCoverage * length) return null;
    // Least squares line through the depths.
    final n = xs.length;
    final mx = xs.reduce((a, b) => a + b) / n,
        my = ys.reduce((a, b) => a + b) / n;
    var sxy = 0.0, sxx = 0.0;
    for (var i = 0; i < n; i++) {
      sxy += (xs[i] - mx) * (ys[i] - my);
      sxx += (xs[i] - mx) * (xs[i] - mx);
    }
    final slope = sxx == 0 ? 0.0 : sxy / sxx;
    return (t) => (my + slope * (t - mx)).clamp(0.0, _maxStripShare * 2);
  }

  final top = side(w, h, (i, k) => k * w + i);
  final bottom = side(w, h, (i, k) => (h - 1 - k) * w + i);
  final left = side(h, w, (i, k) => i * w + k);
  final right = side(h, w, (i, k) => i * w + w - 1 - k);
  if (top == null && bottom == null && left == null && right == null) {
    return null;
  }
  double inset(double Function(double)? line, double t) =>
      line == null ? _stripInset : math.max(_stripInset, line(t));
  // Each corner where its two sides meet; the strips are thin, so one refinement step is enough.
  ({double x, double y}) corner(double Function(double)? vertical,
      double Function(double)? horizontal, bool atRight, bool atBottom) {
    var x = inset(vertical, atBottom ? 1 : 0),
        y = inset(horizontal, atRight ? 1 : 0);
    x = inset(vertical, atBottom ? 1 - y : y);
    y = inset(horizontal, atRight ? 1 - x : x);
    return (x: atRight ? 1 - x : x, y: atBottom ? 1 - y : y);
  }

  return [
    corner(left, top, false, false),
    corner(right, top, true, false),
    corner(right, bottom, true, true),
    corner(left, bottom, false, true),
  ];
}

/// Simplifies a convex hull to four corners, loosening the tolerance until it fits (wrinkled or
/// curled sheets have rounded corners); null if it never becomes a quadrilateral.
List<({double x, double y})>? _quadOf(cv.VecPoint hull) {
  final perimeter = cv.arcLength(hull, true);
  for (final tolerance in [0.02, 0.03, 0.04, 0.05, 0.06]) {
    final approx = cv.approxPolyDP(hull, tolerance * perimeter, true);
    try {
      if (approx.length == 4 && cv.isContourConvex(approx)) {
        return [for (final p in approx) (x: p.x.toDouble(), y: p.y.toDouble())];
      }
      if (approx.length < 4) return null;
    } finally {
      approx.dispose();
    }
  }
  return null;
}

/// Warps the sheet to a rectangle sized by [PaperCorners.straightenedSize] and flattens the
/// lighting: every channel is divided by a heavily blurred copy of the sheet with the strokes
/// closed away, so the paper becomes near-white and shadows fade while the strokes keep their
/// colour. Re-encoding drops all metadata (EXIF, location).
Uint8List straightenSync(Uint8List photo, PaperCorners corners,
    {int maxLongSide = 2048}) {
  if (!corners.isConvex) {
    throw ArgumentError.value(corners, 'corners', 'must be convex');
  }
  return withMats((mats) {
    final image = mats.track(_decode(photo));
    final size = corners.straightenedSize(maxLongSide: maxLongSide);
    final w = size.width, h = size.height;
    final src = mats.track(cv.VecPoint2f.fromList(
        [for (final p in corners.asList) cv.Point2f(p.x, p.y)]));
    final dst = mats.track(cv.VecPoint2f.fromList([
      cv.Point2f(0, 0),
      cv.Point2f(w - 1.0, 0),
      cv.Point2f(w - 1.0, h - 1.0),
      cv.Point2f(0, h - 1.0),
    ]));
    final transform = mats.track(cv.getPerspectiveTransform2f(src, dst));
    final warped = mats.track(cv.warpPerspective(image, transform, (w, h),
        borderMode: cv.BORDER_REPLICATE));
    return _encodeJpeg(mats.track(_flattenLighting(warped)), _jpegQuality);
  });
}

/// The paper's own colour estimated on a small copy and divided out. A dilation (local
/// maximum) over a third of the sheet removes every stroke and painted area, since such a window
/// almost always also holds blank paper; a strong blur then keeps only the slow change of light
/// across the sheet (shadows, a lamp on one side). Large painted areas keep their colour. The
/// caller owns the result.
cv.Mat _flattenLighting(cv.Mat sheet) => withMats((mats) {
      final w = sheet.cols, h = sheet.rows;
      final factor = math.max(1, math.max(w, h) ~/ 256);
      final sw = math.max(1, w ~/ factor), sh = math.max(1, h ~/ factor);
      final small =
          mats.track(cv.resize(sheet, (sw, sh), interpolation: cv.INTER_AREA));
      final window = math.max(3, math.max(sw, sh) ~/ 3) | 1;
      final kernel =
          mats.track(cv.getStructuringElement(cv.MORPH_RECT, (window, window)));
      final paper =
          mats.track(cv.dilate(small, kernel, borderType: cv.BORDER_REPLICATE));
      final smooth = mats.track(cv.gaussianBlur(
          paper, (0, 0), math.max(sw, sh) / 8,
          borderType: cv.BORDER_REPLICATE));
      final background =
          mats.track(cv.resize(smooth, (w, h), interpolation: cv.INTER_LINEAR));
      return cv.divide(sheet, background, scale: 255);
    });

Uint8List _encodeJpeg(cv.Mat image, int quality) {
  final (ok, bytes) = cv.imencode('.jpg', image,
      params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, quality]));
  if (!ok) throw StateError('JPEG encoding failed');
  return bytes;
}
