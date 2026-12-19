// SPDX-License-Identifier: AGPL-3.0-or-later

// Overlays to judge the cut-out quality spike by eye (plan cut-out-quality-spike): the region
// points on each photo for the owner to confirm, and a path's figures with the check's result.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../support/real_photos.dart';
import 'cut_out_paths.dart';

final _yellow = cv.Scalar(0, 210, 255),
    _red = cv.Scalar(40, 40, 230),
    _green = cv.Scalar(60, 170, 40),
    _blue = cv.Scalar(220, 120, 30),
    _grey = cv.Scalar(150, 150, 150);

/// The working image of [run] with each actor's box (yellow, numbered), seed (small grey dot) and
/// region points: head red, middle green, lower blue, each with the finger radius the check
/// allows. Written as a JPEG to [path].
void regionOverlay(SheetRun run, String path, {int quality = 80}) {
  final picture = cv.imdecode(run.image.bytes, cv.IMREAD_COLOR);
  final w = picture.cols, h = picture.rows;
  final radius = (WholeFigureRules.regionRadius * (w > h ? w : h)).round();
  cv.Point at(NormPoint p) => cv.Point((p.x * w).round(), (p.y * h).round());
  for (final (i, a) in run.truth.actors.indexed) {
    cv.rectangle(
        picture,
        cv.Rect(
            (a.box.x0 * w).round(),
            (a.box.y0 * h).round(),
            ((a.box.x1 - a.box.x0) * w).round(),
            ((a.box.y1 - a.box.y0) * h).round()),
        _yellow,
        thickness: 2);
    cv.putText(
        picture,
        '$i',
        cv.Point((a.box.x0 * w).round() + 3, (a.box.y0 * h).round() + 16),
        cv.FONT_HERSHEY_SIMPLEX,
        0.55,
        _yellow,
        thickness: 2);
    cv.circle(picture, at(a.seed), 3, _grey, thickness: -1);
    if (a.regions case final r?) {
      for (final (p, colour, letter) in [
        (r.head, _red, 'H'),
        (r.middle, _green, 'M'),
        (r.lower, _blue, 'L'),
      ]) {
        cv.circle(picture, at(p), radius, colour, thickness: 1);
        cv.circle(picture, at(p), 3, colour, thickness: -1);
        cv.putText(picture, letter, cv.Point(at(p).x + 5, at(p).y - 5),
            cv.FONT_HERSHEY_SIMPLEX, 0.45, colour,
            thickness: 1);
      }
    }
  }
  _write(picture, path, quality);
}

/// The working image of [run] with each actor's mask in [masks] outlined: green when it passes
/// the whole-figure check, red when it fails (with what fails next to it); plus the region
/// points. Written as a JPEG to [path].
void actorsOverlay(SheetRun run, Map<TruthActor, Mask?> masks, String path,
    {int quality = 80}) {
  final picture = cv.imdecode(run.image.bytes, cv.IMREAD_COLOR);
  final w = picture.cols, h = picture.rows;
  final actors = run.truth.actors;
  for (final MapEntry(key: a, value: m) in masks.entries) {
    final check = checkWholeFigure(a, actors, m);
    final colour = check.pass ? _green : _red;
    if (m != null && m.bounds != null) {
      final mat = cv.Mat.zeros(h, w, cv.MatType.CV_8UC1);
      mat.data.setAll(0, m.pixels);
      final (contours, hierarchy) =
          cv.findContours(mat, cv.RETR_EXTERNAL, cv.CHAIN_APPROX_SIMPLE);
      cv.drawContours(picture, contours, -1, colour, thickness: 2);
      contours.dispose();
      hierarchy.dispose();
      mat.dispose();
    }
    if (!check.pass) {
      cv.putText(
          picture,
          check.reason,
          cv.Point((a.box.x0 * w).round(), (a.box.y1 * h).round() + 14),
          cv.FONT_HERSHEY_SIMPLEX,
          0.45,
          _red,
          thickness: 1);
    }
    if (a.regions case final r?) {
      for (final (p, c) in [
        (r.head, _red),
        (r.middle, _green),
        (r.lower, _blue),
      ]) {
        cv.circle(picture, cv.Point((p.x * w).round(), (p.y * h).round()), 3, c,
            thickness: -1);
      }
    }
  }
  _write(picture, path, quality);
}

void _write(cv.Mat picture, String path, int quality) {
  File(path).parent.createSync(recursive: true);
  final (ok, bytes) = cv.imencode('.jpg', picture,
      params: cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, quality]));
  picture.dispose();
  if (ok) File(path).writeAsBytesSync(bytes);
}

/// The cut-outs `cutOut` saves for [masks] (working size; label, mask), side by side on light
/// grey at [height] pixels with their label: what the stage would show. Written as a JPEG.
void cutOutStrip(SheetRun run, List<(String, Mask?)> masks, String path,
    {int height = 260, int quality = 80}) {
  final tileW = (height * 0.8).round(), canvasH = height + 24;
  final canvasW = tileW * masks.length;
  final canvas = Uint8List(canvasW * canvasH * 3)
    ..fillRange(0, canvasW * canvasH * 3, 235);
  for (final (t, (_, mask)) in masks.indexed) {
    final cut = mask == null ? null : cutOutSync(run.drawing, [mask]).single;
    if (cut == null) continue;
    final rgba = cv.imdecode(cut.spritePng, cv.IMREAD_UNCHANGED);
    final scale = math.min((tileW - 8) / rgba.cols, (height - 8) / rgba.rows);
    final sw = math.max(1, (rgba.cols * scale).round()),
        sh = math.max(1, (rgba.rows * scale).round());
    final small = cv.resize(rgba, (sw, sh), interpolation: cv.INTER_AREA);
    final px = Uint8List.fromList(small.data);
    final ox = t * tileW + (tileW - sw) ~/ 2, oy = 4 + (height - 8 - sh) ~/ 2;
    for (var y = 0; y < sh; y++) {
      for (var x = 0; x < sw; x++) {
        final s = (y * sw + x) * 4, d = ((oy + y) * canvasW + ox + x) * 3;
        final a = px[s + 3] / 255;
        for (var c = 0; c < 3; c++) {
          canvas[d + c] = (px[s + c] * a + canvas[d + c] * (1 - a)).round();
        }
      }
    }
    small.dispose();
    rgba.dispose();
  }
  final strip = cv.Mat.fromList(canvasH, canvasW, cv.MatType.CV_8UC3, canvas);
  for (final (t, (label, _)) in masks.indexed) {
    cv.putText(strip, label, cv.Point(t * tileW + 4, height + 17),
        cv.FONT_HERSHEY_SIMPLEX, 0.45, cv.Scalar.all(40),
        thickness: 1);
  }
  _write(strip, path, quality);
}
