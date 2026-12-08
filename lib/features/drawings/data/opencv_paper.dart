// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../domain/paper_corners.dart';
import '../domain/scan_ports.dart';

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

cv.Mat _decode(Uint8List bytes) {
  // IMREAD_COLOR applies the EXIF orientation, so the pixels are upright as shown by the
  // gallery; the preview is re-encoded from these pixels, so editor and warp agree.
  final mat = cv.imdecode(bytes, cv.IMREAD_COLOR);
  if (mat.isEmpty) throw ArgumentError('Not a readable image');
  return mat;
}

/// Finds the sheet: the largest convex quadrilateral covering 20–95 % of the photo, from the
/// edges and from a brightness threshold (paper is lighter than most tables). Falls back to the
/// whole photo with a 3 % inset.
PaperDetection findPaperSync(Uint8List photo) {
  final image = _decode(photo);
  final width = image.cols, height = image.rows;
  final scale = math.min(1.0, _detectLongSide / math.max(width, height));
  final small = scale < 1
      ? cv.resize(image, ((width * scale).round(), (height * scale).round()),
          interpolation: cv.INTER_AREA)
      : image.clone();
  // "Paperness": HSV value minus saturation. White paper is high, wood and dark tables low,
  // which separates them better than plain brightness.
  final hsv = cv.split(cv.cvtColor(small, cv.COLOR_BGR2HSV));
  final paperness = cv.subtract(hsv[2], hsv[1]);
  final blurred = cv.gaussianBlur(paperness, (5, 5), 0);
  final kernel = cv.getStructuringElement(cv.MORPH_RECT, (5, 5));

  final edges = cv.dilate(cv.canny(blurred, 40, 120), kernel);
  // Otsu splits strokes from paper; a second Otsu among the light pixels splits the paper from
  // a light table (wood). A closing with a large kernel fills the strokes, so the sheet is solid.
  final (_, bright) =
      cv.threshold(blurred, 0, 255, cv.THRESH_BINARY | cv.THRESH_OTSU);
  final (_, brightest) = cv.threshold(
      blurred, 0, 255, cv.THRESH_BINARY | cv.THRESH_OTSU,
      mask: bright);
  final fillSize = math.max(3, math.max(small.cols, small.rows) ~/ 25);
  final fill = cv.getStructuringElement(cv.MORPH_RECT, (fillSize, fillSize));
  final closed = cv.morphologyEx(bright, cv.MORPH_CLOSE, fill);
  final closedBrightest = cv.morphologyEx(brightest, cv.MORPH_CLOSE, fill);

  final smallArea = small.cols * small.rows.toDouble();
  List<PaperPoint>? best;
  var bestArea = 0.0;
  for (final mask in [edges, closed, closedBrightest]) {
    final (contours, _) =
        cv.findContours(mask, cv.RETR_EXTERNAL, cv.CHAIN_APPROX_SIMPLE);
    for (final contour in contours) {
      final hull = cv.VecPoint.fromMat(cv.convexHull(contour));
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

  final corners = best == null ? null : PaperCorners.ordered(best);
  final found = corners != null && corners.isConvex;

  final previewScale =
      math.min(1.0, _previewLongSide / math.max(width, height));
  final preview = previewScale < 1
      ? cv.resize(image,
          ((width * previewScale).round(), (height * previewScale).round()),
          interpolation: cv.INTER_AREA)
      : image;
  return PaperDetection(
    width: width,
    height: height,
    corners: found ? corners : PaperCorners.inset(width, height),
    found: found,
    preview: _encodeJpeg(preview, 85),
  );
}

/// Paper is light and colourless; a table is darker or coloured (wood). Compares that
/// "paperness" (HSV value minus saturation) in a thin band just inside the quadrilateral with a
/// band just outside it. A quadrilateral drawn *on* a sheet that fills the frame (a house, a
/// wardrobe) has paper on both sides, so it is not taken for the sheet.
bool _isPaperEdge(cv.Mat paperness, List<({double x, double y})> quad) {
  final rows = paperness.rows, cols = paperness.cols;
  final inside = cv.Mat.zeros(rows, cols, cv.MatType.CV_8UC1);
  cv.fillPoly(
    inside,
    cv.VecVecPoint.fromList([
      [for (final p in quad) cv.Point(p.x.round(), p.y.round())]
    ]),
    cv.Scalar(255),
  );
  final band = math.max(3, (math.max(rows, cols) * 0.03).round());
  final kernel = cv.getStructuringElement(cv.MORPH_RECT, (band, band));
  final innerBand = cv.subtract(inside, cv.erode(inside, kernel));
  final outerBand = cv.subtract(cv.dilate(inside, kernel), inside);
  if (cv.countNonZero(outerBand) < 0.25 * cv.countNonZero(innerBand)) {
    return false; // The quad hugs the photo's border: nothing outside to compare.
  }
  final paperInside = cv.mean(paperness, mask: innerBand).val1;
  final paperOutside = cv.mean(paperness, mask: outerBand).val1;
  return paperInside - paperOutside >= _minPaperContrast;
}

/// Simplifies a convex hull to four corners, loosening the tolerance until it fits (wrinkled or
/// curled sheets have rounded corners); null if it never becomes a quadrilateral.
List<({double x, double y})>? _quadOf(cv.VecPoint hull) {
  final perimeter = cv.arcLength(hull, true);
  for (final tolerance in [0.02, 0.03, 0.04, 0.05, 0.06]) {
    final approx = cv.approxPolyDP(hull, tolerance * perimeter, true);
    if (approx.length == 4 && cv.isContourConvex(approx)) {
      return [for (final p in approx) (x: p.x.toDouble(), y: p.y.toDouble())];
    }
    if (approx.length < 4) return null;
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
  final image = _decode(photo);
  final size = corners.straightenedSize(maxLongSide: maxLongSide);
  final w = size.width, h = size.height;
  final src = cv.VecPoint2f.fromList(
      [for (final p in corners.asList) cv.Point2f(p.x, p.y)]);
  final dst = cv.VecPoint2f.fromList([
    cv.Point2f(0, 0),
    cv.Point2f(w - 1.0, 0),
    cv.Point2f(w - 1.0, h - 1.0),
    cv.Point2f(0, h - 1.0),
  ]);
  final transform = cv.getPerspectiveTransform2f(src, dst);
  final warped = cv.warpPerspective(image, transform, (w, h),
      borderMode: cv.BORDER_REPLICATE);
  return _encodeJpeg(_flattenLighting(warped), _jpegQuality);
}

/// The paper's own colour estimated on a small copy and divided out. A dilation (local
/// maximum) over a third of the sheet removes every stroke and painted area, since such a window
/// almost always also holds blank paper; a strong blur then keeps only the slow change of light
/// across the sheet (shadows, a lamp on one side). Large painted areas keep their colour.
cv.Mat _flattenLighting(cv.Mat sheet) {
  final w = sheet.cols, h = sheet.rows;
  final factor = math.max(1, math.max(w, h) ~/ 256);
  final sw = math.max(1, w ~/ factor), sh = math.max(1, h ~/ factor);
  final small = cv.resize(sheet, (sw, sh), interpolation: cv.INTER_AREA);
  final window = math.max(3, math.max(sw, sh) ~/ 3) | 1;
  final kernel = cv.getStructuringElement(cv.MORPH_RECT, (window, window));
  final paper = cv.dilate(small, kernel, borderType: cv.BORDER_REPLICATE);
  final smooth = cv.gaussianBlur(paper, (0, 0), math.max(sw, sh) / 8,
      borderType: cv.BORDER_REPLICATE);
  final background = cv.resize(smooth, (w, h), interpolation: cv.INTER_LINEAR);
  return cv.divide(sheet, background, scale: 255);
}

Uint8List _encodeJpeg(cv.Mat image, int quality) {
  final (ok, bytes) = cv.imencode('.jpg', image,
      params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, quality]));
  if (!ok) throw StateError('JPEG encoding failed');
  return bytes;
}
