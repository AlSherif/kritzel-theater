// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../domain/colours.dart';
import '../domain/figure.dart';
import '../domain/metadata.dart';
import 'opencv_segmenter.dart' show inkMap;
import 'outline_relief.dart' show paperLevelOf;

// The measured metadata (ADR-0014) with OpenCV: decoding, scaling and the segmenter's ink map;
// the colour rules are `domain/colours.dart`. Every Mat is disposed in a `finally` once its
// pixels are copied into Dart memory, so no Dart list ever reads a freed buffer. Images are never
// logged.

/// Measures a stored drawing (JPEG); throws an [ArgumentError] if it can't be read.
typedef DrawingMeasurer = Future<MeasuredDrawing> Function(Uint8List jpeg);

/// [measureDrawingSync] in a short-lived background isolate.
Future<MeasuredDrawing> measureDrawingInBackground(Uint8List jpeg) =>
    Isolate.run(() => measureDrawingSync(jpeg));

/// Long side of the sheet copy the ink map and the drawing's colours are measured on (the
/// segmenter's working size).
const _workLongSide = 1024;

/// Pixels closer than this (CIE76) to the paper colour don't count for a figure's colours.
const paperDistance = 12.0;

/// A sprite pixel is opaque from this alpha on.
const opaqueAlpha = 128;

/// At most this many pixels feed the k-means...
const _maxColourSamples = 40000;

/// ...and at most this many the brightness and the paper test.
const _maxSamples = 250000;

/// The sheet at the working size, copied into Dart memory: BGR pixels and the ink map (255:
/// ink).
final class Sheet {
  Sheet(this.width, this.height, this.bgr, this.ink);

  final int width;
  final int height;
  final Uint8List bgr;
  final Uint8List ink;

  /// The paper's colour: the median of each channel over the pixels outside the ink map (over
  /// every pixel if all are ink), as (r, g, b).
  late final (int, int, int) paper = () {
    final histograms = [
      List.filled(256, 0),
      List.filled(256, 0),
      List.filled(256, 0)
    ];
    var count = 0;
    final anyPaper = ink.any((v) => v == 0);
    for (var p = 0; p < ink.length; p++) {
      if (anyPaper && ink[p] != 0) continue;
      count++;
      for (var c = 0; c < 3; c++) {
        histograms[c][bgr[3 * p + c]]++;
      }
    }
    int median(List<int> histogram) {
      var seen = 0;
      for (var v = 0; v < 256; v++) {
        seen += histogram[v];
        if (2 * seen >= count) return v;
      }
      return 255;
    }

    return (
      median(histograms[2]),
      median(histograms[1]),
      median(histograms[0])
    );
  }();

  Lab get paperLab {
    final (r, g, b) = paper;
    return labOf(r, g, b);
  }
}

cv.Mat _decode(Uint8List bytes, int flags) {
  if (bytes.isEmpty) throw ArgumentError('Not a readable image');
  final mat = cv.imdecode(bytes, flags);
  if (mat.isEmpty) {
    mat.dispose();
    throw ArgumentError('Not a readable image');
  }
  return mat;
}

/// The [Sheet] of a decoded drawing ([image], BGR; not disposed here).
Sheet sheetOf(cv.Mat image) {
  final scale = math.min(1.0, _workLongSide / math.max(image.cols, image.rows));
  cv.Mat? small, gray, ink;
  final owned = scale < 1;
  try {
    small = owned
        ? cv.resize(
            image,
            (
              math.max(1, (image.cols * scale).round()),
              math.max(1, (image.rows * scale).round())
            ),
            interpolation: cv.INTER_AREA)
        : image;
    gray = cv.cvtColor(small, cv.COLOR_BGR2GRAY);
    final grayBytes = Uint8List.fromList(gray.data);
    final w = small.cols, h = small.rows;
    ink = inkMap(small, gray, paperLevelOf(grayBytes), w * h, math.max(w, h));
    return Sheet(
        w, h, Uint8List.fromList(small.data), Uint8List.fromList(ink.data));
  } finally {
    if (owned) small?.dispose();
    gray?.dispose();
    ink?.dispose();
  }
}

/// A stored drawing's measurement on the calling isolate.
MeasuredDrawing measureDrawingSync(Uint8List jpeg) {
  final image = _decode(jpeg, cv.IMREAD_COLOR);
  final Sheet sheet;
  try {
    sheet = sheetOf(image);
  } finally {
    image.dispose();
  }
  return measureSheet(sheet);
}

/// The measurement of [sheet]: colours over its ink, brightness over every pixel, the paper's
/// colour and the ink's share.
MeasuredDrawing measureSheet(Sheet sheet) {
  final n = sheet.width * sheet.height;
  final bgr = sheet.bgr;
  final step = math.max(1, (n / _maxSamples).ceil());
  var lightness = 0.0, counted = 0;
  for (var p = 0; p < n; p += step) {
    lightness += lightnessOf(bgr[3 * p + 2], bgr[3 * p + 1], bgr[3 * p]);
    counted++;
  }
  var inkCount = 0;
  for (final v in sheet.ink) {
    if (v != 0) inkCount++;
  }
  final inkStep = math.max(1, (inkCount / _maxColourSamples).ceil());
  final samples = Uint8List(3 * ((inkCount + inkStep - 1) ~/ inkStep));
  var seen = 0, taken = 0;
  for (var p = 0; p < n; p++) {
    if (sheet.ink[p] == 0) continue;
    if (seen++ % inkStep != 0) continue;
    samples[taken++] = bgr[3 * p + 2];
    samples[taken++] = bgr[3 * p + 1];
    samples[taken++] = bgr[3 * p];
  }
  final (pr, pg, pb) = sheet.paper;
  return MeasuredDrawing(
    colours: mainColours(Uint8List.sublistView(samples, 0, taken)),
    brightness: _clampBrightness(lightness / counted),
    paperArgb: argbOf(pr, pg, pb),
    inkShare: inkCount / n,
  );
}

double _clampBrightness(double value) => value.clamp(0.0, 100.0);

/// A figure's look from its sprite pixels [bgra] (BGRA, [box]'s size): opaque pixels (alpha ≥
/// [opaqueAlpha]) count; for the colours only those at least [paperDistance] from [paper];
/// [drawingWidth] × [drawingHeight] is the drawing's size.
MeasuredLook measureLook(Uint8List bgra, PixelBox box, Lab paper,
    int drawingWidth, int drawingHeight) {
  final n = box.width * box.height;
  if (bgra.length != n * 4) {
    throw ArgumentError('${bgra.length} bytes for a ${box.width} × '
        '${box.height} sprite');
  }
  var opaque = 0;
  for (var p = 0; p < n; p++) {
    if (bgra[4 * p + 3] >= opaqueAlpha) opaque++;
  }
  final step = math.max(1, (opaque / _maxSamples).ceil());
  var lightness = 0.0, counted = 0, seen = 0;
  // Every sampled pixel may count for the colours: one buffer, trimmed and thinned below.
  final colourPixels = Uint8List(3 * ((opaque + step - 1) ~/ step));
  var colourCount = 0;
  for (var p = 0; p < n; p++) {
    if (bgra[4 * p + 3] < opaqueAlpha) continue;
    if (seen++ % step != 0) continue;
    final r = bgra[4 * p + 2], g = bgra[4 * p + 1], b = bgra[4 * p];
    final lab = labOf(r, g, b);
    lightness += lab.l;
    counted++;
    if (labDistance(lab, paper) < paperDistance) continue;
    colourPixels[3 * colourCount] = r;
    colourPixels[3 * colourCount + 1] = g;
    colourPixels[3 * colourCount + 2] = b;
    colourCount++;
  }
  final keepEvery = math.max(1, (colourCount / _maxColourSamples).ceil());
  final colourBytes =
      Uint8List(3 * ((colourCount + keepEvery - 1) ~/ keepEvery));
  for (var i = 0, j = 0; i < colourCount; i += keepEvery, j++) {
    colourBytes.setRange(3 * j, 3 * j + 3, colourPixels, 3 * i);
  }
  return MeasuredLook(
    colours: mainColours(colourBytes),
    brightness: counted == 0 ? 0 : _clampBrightness(lightness / counted),
    areaShare: math.min(1, opaque / (drawingWidth * drawingHeight)),
    heightShare: math.min(1, box.height / drawingHeight),
  );
}

/// The look of a cut being saved: the drawing's pixels in [box] of [image] (BGR, not disposed
/// here) with [alpha] (the sprite's alpha, [box]'s size).
MeasuredLook measureCut(
    cv.Mat image, PixelBox box, Uint8List alpha, Lab paper) {
  cv.Mat? region, copy;
  final Uint8List bgr;
  try {
    region = image.region(cv.Rect(box.x, box.y, box.width, box.height));
    copy = region.clone();
    bgr = Uint8List.fromList(copy.data);
  } finally {
    region?.dispose();
    copy?.dispose();
  }
  final n = box.width * box.height;
  final bgra = Uint8List(n * 4);
  for (var p = 0; p < n; p++) {
    bgra[4 * p] = bgr[3 * p];
    bgra[4 * p + 1] = bgr[3 * p + 1];
    bgra[4 * p + 2] = bgr[3 * p + 2];
    bgra[4 * p + 3] = alpha[p];
  }
  return measureLook(bgra, box, paper, image.cols, image.rows);
}

/// What the background measuring needs of one stored drawing: the drawing (JPEG), whether the
/// drawing itself is measured, and the sprites (RGBA PNG) with their boxes of the figures to
/// measure (a background plate's sprite is an opaque JPEG, measured as fully opaque).
typedef StoredMeasuring = ({
  Uint8List jpeg,
  bool drawing,
  List<(PixelBox, Uint8List)> sprites,
});

/// The results, in the order asked; null for a sprite that couldn't be read.
typedef StoredMeasurements = ({
  MeasuredDrawing? drawing,
  List<MeasuredLook?> figures,
});

/// Measures a stored drawing and its figures' sprites (the background backfill).
typedef StoredMeasurer = Future<StoredMeasurements> Function(
    StoredMeasuring request);

/// [measureStoredSync] in a short-lived background isolate.
Future<StoredMeasurements> measureStoredInBackground(StoredMeasuring request) =>
    Isolate.run(() => measureStoredSync(request));

/// [StoredMeasurer] on the calling isolate (one decode of the drawing for all its figures).
StoredMeasurements measureStoredSync(StoredMeasuring request) {
  final image = _decode(request.jpeg, cv.IMREAD_COLOR);
  final int width, height;
  final Sheet sheet;
  try {
    width = image.cols;
    height = image.rows;
    sheet = sheetOf(image);
  } finally {
    image.dispose();
  }
  final paper = sheet.paperLab;
  return (
    drawing: request.drawing ? measureSheet(sheet) : null,
    figures: [
      for (final (box, png) in request.sprites)
        _spriteLook(png, box, paper, width, height),
    ],
  );
}

MeasuredLook? _spriteLook(
    Uint8List png, PixelBox box, Lab paper, int width, int height) {
  final cv.Mat sprite;
  try {
    sprite = _decode(png, cv.IMREAD_UNCHANGED);
  } on ArgumentError {
    return null;
  }
  Uint8List bgra;
  try {
    if ((sprite.channels != 4 && sprite.channels != 3) ||
        sprite.cols != box.width ||
        sprite.rows != box.height ||
        !box.fitsIn(width, height)) {
      return null;
    }
    bgra = Uint8List.fromList(sprite.data);
  } finally {
    sprite.dispose();
  }
  if (bgra.length == 3 * box.width * box.height) {
    // A background plate (opaque JPEG, ADR-0015): every pixel is opaque.
    final bgr = bgra;
    bgra = Uint8List(4 * box.width * box.height);
    for (var p = 0, q = 0; p < bgr.length; p += 3, q += 4) {
      bgra[q] = bgr[p];
      bgra[q + 1] = bgr[p + 1];
      bgra[q + 2] = bgr[p + 2];
      bgra[q + 3] = 255;
    }
  }
  return measureLook(bgra, box, paper, width, height);
}
