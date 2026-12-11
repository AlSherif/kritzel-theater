// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ffi' as ffi;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

/// Share of a filled hole's texture (its detail above a soft blur) that stays inside the hole;
/// the rest gives way to a smooth colour from the surroundings, so copied line snippets fade
/// into a soft background (owner, 2026-12-11: variant E of the fill review).
const keptFillTexture = 0.35;

/// Long side of the working copy the smooth colour is inpainted on, in pixels.
const _baseSide = 256;

/// Inpainting radius (Telea) on the working copy, in working pixels.
const _baseInpaintRadius = 9.0;

/// Blur of the inpainted working copy (Gaussian sigma), in working pixels.
const _baseBlur = 2.5;

/// [filled] (BGR, the drawing after the hole filling) with the texture inside [holes] (8-bit,
/// width × height of [filled], non-zero = painted out) faded: deep inside a hole a pixel is
/// the smooth colour of the surroundings (the holes inpainted by Telea on a copy with a long
/// side of 256 px, blurred and scaled back) plus [keptFillTexture] of the fill's detail (the
/// fill minus its Gaussian blur, sigma 0.4 % of the long side, at least 2 px); the blend ramps
/// linearly from the plain fill at the rim to the faded one at a depth of 1.2 % of the long side
/// (at least 6 px), so no seam appears. Pixels outside [holes] stay. Deterministic. The caller
/// disposes the result.
cv.Mat fadeFillTexture(cv.Mat filled, Uint8List holes) {
  final width = filled.cols, height = filled.rows;
  var x0 = width, y0 = height, x1 = -1, y1 = -1;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (holes[y * width + x] == 0) continue;
      x0 = math.min(x0, x);
      x1 = math.max(x1, x);
      y0 = math.min(y0, y);
      y1 = math.max(y1, y);
    }
  }
  if (x1 < 0) return filled.clone();

  final long = math.max(width, height);
  final ramp = math.max(6.0, 0.012 * long);
  final sigma = math.max(2.0, 0.004 * long);
  // The work region: the holes' box with room for the detail blur's kernel (about 4 sigma), so
  // every hole pixel sees the same neighbourhood as on the whole drawing.
  final margin = (4 * sigma).ceil() + 2;
  final rx = math.max(0, x0 - margin), ry = math.max(0, y0 - margin);
  final rw = math.min(width, x1 + 1 + margin) - rx;
  final rh = math.min(height, y1 + 1 + margin) - ry;
  final region = cv.Rect(rx, ry, rw, rh);
  final regionHoles = Uint8List(rw * rh);
  for (var y = 0; y < rh; y++) {
    final row = (ry + y) * width + rx;
    for (var x = 0; x < rw; x++) {
      if (holes[row + x] != 0) regionHoles[y * rw + x] = 255;
    }
  }

  final Uint8List base;
  final Float32List blurred, distances;
  cv.Mat? holeMat, small, smallHoles, kernel, grown, inpainted, soft, full;
  cv.Mat? view, crop, cropFloat, blur, regionMat, distance, distLabels;
  try {
    // The smooth colour of the surroundings, on a small copy.
    holeMat = cv.Mat.zeros(height, width, cv.MatType.CV_8UC1);
    holeMat.data.setAll(0, holes);
    final sw = math.max(1, width * _baseSide ~/ long);
    final sh = math.max(1, height * _baseSide ~/ long);
    small = cv.resize(filled, (sw, sh), interpolation: cv.INTER_AREA);
    // Every working pixel that covers any hole pixel counts as a hole (a nearest sample could
    // miss a thin hole at a large scale), grown by one working pixel.
    smallHoles = cv.resize(holeMat, (sw, sh), interpolation: cv.INTER_AREA);
    final (_, anyHole) = cv.threshold(smallHoles, 0, 255, cv.THRESH_BINARY);
    smallHoles.dispose();
    smallHoles = anyHole;
    kernel = cv.getStructuringElement(cv.MORPH_RECT, (3, 3));
    grown = cv.dilate(smallHoles, kernel);
    inpainted = cv.inpaint(small, grown, _baseInpaintRadius, cv.INPAINT_TELEA);
    soft = cv.gaussianBlur(inpainted, (0, 0), _baseBlur);
    full = cv.resize(soft, (width, height), interpolation: cv.INTER_CUBIC);
    view = full.region(region);
    crop = view.clone();
    base = Uint8List.fromList(crop.data);
    view.dispose();
    view = null;
    crop.dispose();
    crop = null;

    // The fill's soft version; the detail is the fill minus it.
    view = filled.region(region);
    crop = view.clone();
    cropFloat = crop.convertTo(cv.MatType.CV_32FC3);
    blur = cv.gaussianBlur(cropFloat, (0, 0), sigma);
    blurred = Float32List.fromList(
        blur.dataPtr.cast<ffi.Float>().asTypedList(3 * rw * rh));

    // Distance of each hole pixel to the nearest pixel outside the holes. The region reaches
    // past the holes by the margin, so its border lies outside them except where the region
    // meets the drawing's border; there, as on the whole drawing, the distance is measured to
    // the nearest non-hole pixel inside the drawing.
    regionMat = cv.Mat.zeros(rh, rw, cv.MatType.CV_8UC1);
    regionMat.data.setAll(0, regionHoles);
    final (d, l) = cv.distanceTransform(
        regionMat, cv.DIST_L2, cv.DIST_MASK_5, cv.DIST_LABEL_CCOMP);
    distance = d;
    distLabels = l;
    distances =
        Float32List.fromList(d.dataPtr.cast<ffi.Float>().asTypedList(rw * rh));
  } finally {
    holeMat?.dispose();
    small?.dispose();
    smallHoles?.dispose();
    kernel?.dispose();
    grown?.dispose();
    inpainted?.dispose();
    soft?.dispose();
    full?.dispose();
    view?.dispose();
    crop?.dispose();
    cropFloat?.dispose();
    blur?.dispose();
    regionMat?.dispose();
    distance?.dispose();
    distLabels?.dispose();
  }

  final result = filled.clone();
  try {
    final pixels = result.data;
    for (var y = 0; y < rh; y++) {
      for (var x = 0; x < rw; x++) {
        final local = y * rw + x;
        if (regionHoles[local] == 0) continue;
        final rim = math.min(1.0, distances[local] / ramp);
        final at = 3 * ((ry + y) * width + rx + x);
        for (var c = 0; c < 3; c++) {
          final f = pixels[at + c].toDouble();
          final inner = base[3 * local + c] +
              keptFillTexture * (f - blurred[3 * local + c]);
          pixels[at + c] = (rim * inner + (1 - rim) * f).round().clamp(0, 255);
        }
      }
    }
    return result;
  } catch (_) {
    result.dispose();
    rethrow;
  }
}
