// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/data/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/data/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/data/pale_fill.dart';
import 'package:kritzel_theater/features/drawings/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../fixtures/drawings/synthetic.dart';
import '../../support/real_photos.dart';

// The hole-filling evaluation (plan background-plates, T4; docs/evaluations/background-fill.md):
// the remover's fill against Telea alone on synthetic cases (with thresholds) and on the real
// photos (measured, judged by eye). Writes `<case>-before.png`, `-mask.png`, `-telea.png` and
// `-fill.png` plus `summary.json` to build/background-fill/ (uploaded by CI as the artefact
// `background-fill`; the masks are also the input of the hole-filling spike).

const _out = 'build/background-fill';

final _summary = <String, Object?>{};

cv.Mat _mat(Uint8List bytes, int width, int height, cv.MatType type) {
  final mat = cv.Mat.zeros(height, width, type);
  mat.data.setAll(0, bytes);
  return mat;
}

/// The dilated hole (as the remover sees it), 255 inside.
Uint8List _dilated(cv.Mat mask) {
  final kernel = cv.getStructuringElement(
      cv.MORPH_ELLIPSE, (2 * actorMaskDilation + 1, 2 * actorMaskDilation + 1));
  try {
    final dilated = cv.dilate(mask, kernel);
    try {
      return Uint8List.fromList(dilated.data);
    } finally {
      dilated.dispose();
    }
  } finally {
    kernel.dispose();
  }
}

void _writePng(String name, cv.Mat mat) {
  File('$_out/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(cv.imencode('.png', mat).$2);
}

/// The drawing with the outline of [band] in magenta.
void _writeBefore(
    String name, Uint8List bgr, Uint8List band, int width, int height) {
  final marked = Uint8List.fromList(bgr);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = y * width + x;
      if (band[i] == 0) continue;
      final edge = x == 0 ||
          y == 0 ||
          x == width - 1 ||
          y == height - 1 ||
          band[i - 1] == 0 ||
          band[i + 1] == 0 ||
          band[i - width] == 0 ||
          band[i + width] == 0;
      if (!edge) continue;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx, yy = y + dy;
          if (xx < 0 || yy < 0 || xx >= width || yy >= height) continue;
          final j = 3 * (yy * width + xx);
          marked[j] = 255;
          marked[j + 1] = 0;
          marked[j + 2] = 255;
        }
      }
    }
  }
  final mat = _mat(marked, width, height, cv.MatType.CV_8UC3);
  _writePng('$name-before', mat);
  mat.dispose();
}

/// Runs both fills on [bgr] with [hole] and writes the artefacts; returns the fill's and
/// Telea's pixels, the band, the hole fills and the time.
({
  Uint8List fill,
  Uint8List telea,
  Uint8List band,
  List<HoleFill> fills,
  Duration time
}) _evaluate(
    String name, Uint8List bgr, Uint8List hole, int width, int height) {
  final image = _mat(bgr, width, height, cv.MatType.CV_8UC3);
  final mask = _mat(hole, width, height, cv.MatType.CV_8UC1);
  try {
    final band = _dilated(mask);
    _writeBefore(name, bgr, band, width, height);
    _writePng('$name-mask', mask);
    var fills = const <HoleFill>[];
    final watch = Stopwatch()..start();
    final filled = removeActorsMat(image, mask, report: (f) => fills = f);
    final time = watch.elapsed;
    final telea = teleaOnlyMat(image, mask);
    try {
      _writePng('$name-fill', filled);
      _writePng('$name-telea', telea);
      _summary[name] = {
        'ms': time.inMilliseconds,
        'holes': [for (final f in fills) f.name],
      };
      File('$_out/summary.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(
            const JsonEncoder.withIndent('  ').convert(_summary));
      // ignore: avoid_print
      print(
          '$name: ${time.inMilliseconds} ms, holes ${fills.map((f) => f.name).join(', ')}');
      return (
        fill: Uint8List.fromList(filled.data),
        telea: Uint8List.fromList(telea.data),
        band: band,
        fills: fills,
        time: time,
      );
    } finally {
      filled.dispose();
      telea.dispose();
    }
  } finally {
    image.dispose();
    mask.dispose();
  }
}

int _changedOutside(Uint8List before, Uint8List after, Uint8List band) {
  var changed = 0;
  for (var i = 0; i < band.length; i++) {
    if (band[i] != 0) continue;
    for (var c = 0; c < 3; c++) {
      if (before[3 * i + c] != after[3 * i + c]) changed++;
    }
  }
  return changed;
}

/// Mean absolute difference to [truth] over the band, per channel value.
double _meanError(Uint8List a, Uint8List truth, Uint8List band) {
  var sum = 0, count = 0;
  for (var i = 0; i < band.length; i++) {
    if (band[i] == 0) continue;
    for (var c = 0; c < 3; c++) {
      sum += (a[3 * i + c] - truth[3 * i + c]).abs();
    }
    count += 3;
  }
  return sum / count;
}

/// Mean absolute step (per channel value) between each pixel on the rim of [band] and its
/// neighbours outside it: a seam shows as a larger step than the drawing has there.
double _rimStep(Uint8List bgr, Uint8List band, int width, int height) {
  var sum = 0, count = 0;
  for (var y = 1; y < height - 1; y++) {
    for (var x = 1; x < width - 1; x++) {
      final i = y * width + x;
      if (band[i] == 0) continue;
      for (final j in [i - 1, i + 1, i - width, i + width]) {
        if (band[j] != 0) continue;
        for (var c = 0; c < 3; c++) {
          sum += (bgr[3 * i + c] - bgr[3 * j + c]).abs();
        }
        count += 3;
      }
    }
  }
  return sum / count;
}

/// The mean of channel [c] over the pixels set in [band].
double _channelMean(Uint8List bgr, Uint8List band, int c) {
  var sum = 0, n = 0;
  for (var i = 0; i < band.length; i++) {
    if (band[i] == 0) continue;
    sum += bgr[3 * i + c];
    n++;
  }
  return sum / n;
}

/// A drawing with the case's figure painted into it (a red disc), as the remover gets it.
Uint8List _withFigure(FillCase c) {
  final bgr = Uint8List.fromList(c.truth);
  for (var i = 0; i < c.hole.length; i++) {
    if (c.hole[i] == 0) continue;
    bgr[3 * i] = 40;
    bgr[3 * i + 1] = 40;
    bgr[3 * i + 2] = 210;
  }
  return bgr;
}

void main() {
  group('synthetic cases', () {
    final cases = {for (final c in fillCases()) c.name: c};
    final results = <String,
        ({
      Uint8List fill,
      Uint8List telea,
      Uint8List band,
      List<HoleFill> fills,
      Duration time
    })>{};

    setUpAll(() {
      for (final c in cases.values) {
        results[c.name] =
            _evaluate(c.name, _withFigure(c), c.hole, c.width, c.height);
      }
    });

    test('every hole gets the exemplar fill; pixels outside stay', () {
      for (final c in cases.values) {
        final r = results[c.name]!;
        expect(r.fills, [HoleFill.exemplar], reason: c.name);
        expect(_changedOutside(_withFigure(c), r.fill, r.band), 0,
            reason: c.name);
      }
    });

    test('no seam at the rim: the step into the hole is like the drawing\'s',
        () {
      for (final c in cases.values) {
        final r = results[c.name]!;
        final fill = _rimStep(r.fill, r.band, c.width, c.height);
        final truth = _rimStep(c.truth, r.band, c.width, c.height);
        // ignore: avoid_print
        print('${c.name}: rim step fill $fill, truth $truth');
        // Measured only for the hatching: its stripe edges dominate the step there; the stripe
        // test checks that the pattern continues.
        if (c.name == 'synthetic-hatching') continue;
        expect(fill, lessThanOrEqualTo(truth + 2), reason: c.name);
      }
    });

    test('a hole across a colour boundary keeps the boundary on its line', () {
      final c = cases['synthetic-colour-boundary']!;
      final r = results[c.name]!;
      final horizon = c.height ~/ 2;
      final offsets = <int>[];
      for (var x = c.width ~/ 2 - 36; x <= c.width ~/ 2 + 36; x++) {
        // The first row (top down, inside the band) that is closer to grass than to sky.
        for (var y = 0; y < c.height; y++) {
          final i = y * c.width + x;
          if (r.band[i] == 0) continue;
          final b = r.fill[3 * i];
          if (b < 140) {
            offsets.add((y - horizon).abs());
            break;
          }
        }
      }
      offsets.sort();
      expect(offsets, isNotEmpty);
      final p90 = offsets[(offsets.length * 0.9).floor()];
      // ignore: avoid_print
      print('colour boundary: 90th percentile offset $p90 px');
      expect(p90, lessThanOrEqualTo(3));
    });

    test(
        'a hole inside hatching keeps the stripe period and colour, faded on '
        'purpose', () {
      final c = cases['synthetic-hatching']!;
      final r = results[c.name]!;
      final y0 = c.height ~/ 2 - 20, y1 = c.height ~/ 2 + 20;
      final x0 = c.width ~/ 2 - 40, x1 = c.width ~/ 2 + 40;
      // The stripes across the hole in the blue channel's column profile (averaged over 41
      // rows), darker than its mean by a tenth of its range: the copied texture is faded toward
      // the smooth colour around the hole (owner 2026-12-11), whose faint ripples stay above
      // that line.
      final profile = [
        for (var x = x0; x <= x1; x++)
          [for (var y = y0; y <= y1; y++) r.fill[3 * (y * c.width + x)]]
                  .reduce((a, b) => a + b) /
              (y1 - y0 + 1)
      ];
      final mean = profile.reduce((a, b) => a + b) / profile.length;
      final line =
          mean - 0.1 * (profile.reduce(math.max) - profile.reduce(math.min));
      final starts = <int>[];
      var inStripe = false;
      for (var i = 0; i < profile.length; i++) {
        final stripe = profile[i] < line;
        if (stripe && !inStripe) starts.add(x0 + i);
        inStripe = stripe;
      }
      // ignore: avoid_print
      print('hatching: stripe starts $starts');
      expect(starts.length, greaterThanOrEqualTo(6), reason: '$starts');
      for (var i = 1; i < starts.length; i++) {
        expect((starts[i] - starts[i - 1] - fillHatchPeriod).abs(),
            lessThanOrEqualTo(1),
            reason: '$starts');
      }
      // The stripes' contrast in the middle of the hole (blue channel, its spread).
      double contrast(Uint8List bgr) {
        var sum = 0.0, sq = 0.0, n = 0;
        for (var y = y0; y <= y1; y++) {
          for (var x = c.width ~/ 2 - 20; x <= c.width ~/ 2 + 20; x++) {
            final v = bgr[3 * (y * c.width + x)].toDouble();
            sum += v;
            sq += v * v;
            n++;
          }
        }
        final mean = sum / n;
        return math.sqrt(sq / n - mean * mean);
      }

      final fillContrast = contrast(r.fill), truthContrast = contrast(c.truth);
      final fillError = _meanError(r.fill, c.truth, r.band);
      final teleaError = _meanError(r.telea, c.truth, r.band);
      final colourError = [
        for (var ch = 0; ch < 3; ch++)
          (_channelMean(r.fill, r.band, ch) - _channelMean(c.truth, r.band, ch))
              .abs()
      ].reduce(math.max);
      // ignore: avoid_print
      print('hatching: contrast fill $fillContrast, truth $truthContrast; '
          'colour error $colourError; mean error fill $fillError, '
          'Telea $teleaError');
      expect(fillContrast, lessThan(truthContrast * 0.7));
      expect(fillContrast, greaterThan(truthContrast * keptFillTexture * 0.5));
      expect(colourError, lessThan(10));
      expect(fillError, lessThan(teleaError));
    });

    test('a hole on plain paper matches the paper colour, its grain faded', () {
      final c = cases['synthetic-plain-paper']!;
      final r = results[c.name]!;
      (List<double>, List<double>) stats(Uint8List bgr) {
        final sum = [0.0, 0.0, 0.0], sq = [0.0, 0.0, 0.0];
        var n = 0;
        for (var i = 0; i < r.band.length; i++) {
          if (r.band[i] == 0) continue;
          n++;
          for (var ch = 0; ch < 3; ch++) {
            final v = bgr[3 * i + ch].toDouble();
            sum[ch] += v;
            sq[ch] += v * v;
          }
        }
        final mean = [for (final s in sum) s / n];
        return (
          mean,
          [
            for (var ch = 0; ch < 3; ch++)
              math.sqrt(sq[ch] / n - mean[ch] * mean[ch])
          ],
        );
      }

      final (mean, spread) = stats(r.fill);
      final (_, truthSpread) = stats(c.truth);
      final (_, teleaSpread) = stats(r.telea);
      // ignore: avoid_print
      print('plain paper: mean $mean, spread $spread, truth $truthSpread, '
          'Telea $teleaSpread');
      final paper = [fillPaper.$1, fillPaper.$2, fillPaper.$3];
      for (var ch = 0; ch < 3; ch++) {
        expect((mean[ch] - paper[ch]).abs(), lessThan(3));
        // The grain is kept at about its share (owner 2026-12-11: copied texture fades).
        expect(
            spread[ch],
            inInclusiveRange(truthSpread[ch] * keptFillTexture * 0.75,
                truthSpread[ch] * keptFillTexture * 1.5));
      }
    });

    test('the output is deterministic', () {
      final c = cases['synthetic-colour-boundary']!;
      final image = _mat(_withFigure(c), c.width, c.height, cv.MatType.CV_8UC3);
      final mask = _mat(c.hole, c.width, c.height, cv.MatType.CV_8UC1);
      final again = removeActorsMat(image, mask);
      try {
        expect(Uint8List.fromList(again.data), results[c.name]!.fill);
      } finally {
        image.dispose();
        mask.dispose();
        again.dispose();
      }
    });

    test('a hole over the work budget falls back to Telea, then fades', () {
      final c = cases['synthetic-plain-paper']!;
      final image = _mat(_withFigure(c), c.width, c.height, cv.MatType.CV_8UC3);
      final mask = _mat(c.hole, c.width, c.height, cv.MatType.CV_8UC1);
      var fills = const <HoleFill>[];
      final result =
          removeActorsMat(image, mask, budget: 1, report: (f) => fills = f);
      final telea = teleaOnlyMat(image, mask);
      cv.Mat? faded;
      try {
        faded = fadeFillTexture(telea, _dilated(mask));
        expect(fills, [HoleFill.fallback]);
        expect(Uint8List.fromList(result.data), Uint8List.fromList(faded.data));
      } finally {
        image.dispose();
        mask.dispose();
        result.dispose();
        telea.dispose();
        faded?.dispose();
      }
    });

    test('a thin hole is inpainted', () {
      final c = cases['synthetic-plain-paper']!;
      final stroke = Uint8List(c.width * c.height);
      for (var x = 100; x < 300; x++) {
        stroke[100 * c.width + x] = 255;
        stroke[101 * c.width + x] = 255;
      }
      final image = _mat(c.truth, c.width, c.height, cv.MatType.CV_8UC3);
      final mask = _mat(stroke, c.width, c.height, cv.MatType.CV_8UC1);
      var fills = const <HoleFill>[];
      final result = removeActorsMat(image, mask, report: (f) => fills = f);
      try {
        expect(fills, [HoleFill.thin]);
      } finally {
        image.dispose();
        mask.dispose();
        result.dispose();
      }
    });
  });

  group('real photos (test/fixtures/drawings/real, expected.json)', () {
    for (final truth in loadTruth()) {
      test('${truth.name}: actors painted out within the time bound', () {
        final drawing = truth.straightened();
        final image = cv.imdecode(drawing, cv.IMREAD_COLOR);
        final width = image.cols, height = image.rows;
        final Uint8List bgr;
        try {
          bgr = Uint8List.fromList(image.data);
        } finally {
          image.dispose();
        }
        // Each actor's hole: the segmenter's candidate that holds its seed and matches its box
        // best (the cut a family confirms in the review).
        final candidates = segmentSync(drawing);
        final hole = Uint8List(width * height);
        for (final actor in truth.actors) {
          Candidate? best;
          var bestIou = 0.0;
          for (final c in candidates) {
            if (!holdsSeed(
                c.mask, c.box.x, c.box.y, actor.seed, width, height)) {
              continue;
            }
            final iou = boxIou(normalized(c.box, width, height), actor.box);
            if (iou > bestIou) {
              bestIou = iou;
              best = c;
            }
          }
          if (best == null) continue;
          for (var y = 0; y < best.box.height; y++) {
            for (var x = 0; x < best.box.width; x++) {
              if (best.mask.isSet(x, y)) {
                hole[(best.box.y + y) * width + best.box.x + x] = 255;
              }
            }
          }
        }
        final r = _evaluate(truth.name, bgr, hole, width, height);
        expect(_changedOutside(bgr, r.fill, r.band), 0);
        expect(r.time, lessThan(const Duration(seconds: 60)));
      }, timeout: const Timeout(Duration(minutes: 3)));
    }
  });
}
