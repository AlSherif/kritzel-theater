// SPDX-License-Identifier: AGPL-3.0-or-later

// Today's cut paths on the six real photos (plan cut-out-quality-spike, Decision 4), as the
// review makes them, for the whole-figure check (`test/support/test_photos.dart`): the local
// presort, the seed taps, the cut assist with recorded scan answers, and the sprite `cutOut`
// saves (what the stage shows). Offline: recorded answers only, no network.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/cut_assist.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../support/test_photos.dart';
import '../../support/sync_cutter.dart';

/// Where the spike's local outputs go (gitignored).
const cutOutBuildDir = 'build/eval/cut-out';

/// The recorded scan answers (plan ai-scan-contract) the cut assist is measured with: only the
/// default model's, recorded on the test photos (`scanAnswersDir`; plan replace-real-drawings:
/// the other models' recordings were made on the real photos and are not in the repository).
const recordedModels = [
  (dir: 'meta-muse-ember-1.1-minimal', label: 'Muse Ember 1.1 (default)'),
];

/// One photo as the review starts it: the straightened drawing, its working image and the
/// local presort.
final class SheetRun {
  SheetRun._(this.truth, this.drawing, this.drawingWidth, this.drawingHeight,
      this.image, this.local);

  factory SheetRun.of(TruthPhoto truth) {
    final drawing = truth.straightened();
    final size = cv.imdecode(drawing, cv.IMREAD_COLOR);
    final dw = size.cols, dh = size.rows;
    size.dispose();
    final image = prepareSync(drawing);
    final local = figuresFromCandidates(segmentSync(drawing),
        drawingWidth: dw,
        drawingHeight: dh,
        width: image.width,
        height: image.height);
    return SheetRun._(truth, drawing, dw, dh, image, local);
  }

  final TruthPhoto truth;
  final Uint8List drawing;
  final int drawingWidth, drawingHeight;
  final ReviewImage image;
  final List<ReviewFigure> local;

  /// The other actors an actor's mask must not hold.
  List<TruthActor> get actors => truth.actors;

  /// Path (ii): the presort after "Tap figures" and "Separate" with one tap per actor (A) and,
  /// with [background], one more per merged background element (B), as
  /// `opencv_figure_cutter_test.dart` measures them.
  List<Mask> tapped({required bool background}) {
    final session = ReviewSession(local);
    final seeds = [
      for (final a in truth.actors)
        (x: a.seed.x * image.width, y: a.seed.y * image.height),
      if (background)
        for (final b in truth.background)
          (x: b.seed.x * image.width, y: b.seed.y * image.height),
    ];
    final groups = session.seedsToSeparate(seeds,
        snapRadius: 0.015 * math.max(image.width, image.height));
    session.separate({
      for (final MapEntry(:key, :value) in groups.entries)
        key: separateSync(image, session.figure(key)!.mask, value),
    });
    return [for (final f in session.figures) f.mask];
  }

  /// Path (iii): the presort with the cut assist and [analysis]'s findings, as the review
  /// shows it: with [model] the model path, else the boxes with the repair ([repair] false:
  /// the cut assist before the cut-out fix).
  Future<List<ReviewFigure>> assisted(DrawingAnalysis analysis,
          {bool join = true, bool repair = true, FigureModel? model}) =>
      assistCut(local, analysis.figures,
          List.generate(analysis.figures.length, (i) => i),
          image: image,
          cutter: SyncCutter(),
          join: join,
          repair: repair,
          model: model);

  /// Path (iv): the sprite's mask `cutOut` saves for [work] (a working mask), placed in a mask
  /// of the whole drawing; null for an empty mask.
  Mask? sprite(Mask work) {
    final cut = cutOutSync(drawing, [work]).single;
    if (cut == null) return null;
    return placed(readMaskSync(cut.maskPng), cut.box.x, cut.box.y);
  }

  /// [part] (a box-sized mask) at [x], [y] in a mask of the whole drawing.
  Mask placed(Mask part, int x, int y) {
    final whole = Mask.empty(drawingWidth, drawingHeight);
    for (var row = 0; row < part.height; row++) {
      whole.pixels.setRange(
          (y + row) * drawingWidth + x,
          (y + row) * drawingWidth + x + part.width,
          part.pixels,
          row * part.width);
    }
    return whole;
  }
}

/// The recorded scan answer of the model [dir] (one of [recordedModels]) for [photo], or null if
/// it is missing or failed.
DrawingAnalysis? recordedScan(String dir, String photo) =>
    dir == recordedModels.first.dir
        ? recordedScanIn(scanAnswersDir, photo)
        : null;

/// The recorded scan answer in [folder] (any folder of `<photo>.json` files with the answer as
/// `raw`, e.g. a free model's run of plan free-scan-model-spike) for [photo], or null.
DrawingAnalysis? recordedScanIn(String folder, String photo) {
  final file = File('$folder/$photo.json');
  if (!file.existsSync()) return null;
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final raw = json['raw'];
  if (raw is! Map<String, dynamic>) return null;
  return parseScan(raw,
      model: (json['answeredBy'] ?? json['model']) as String, language: 'de');
}

/// The finding that is [actor]: the best box IoU with the actor's box, at least [minIou]; null
/// if the AI didn't find it.
int? findingFor(TruthActor actor, List<FigureFinding> findings,
    {double minIou = 0.25}) {
  int? best;
  var bestIou = minIou;
  for (final (i, f) in findings.indexed) {
    final b = f.box;
    if (b == null) continue;
    final iou = boxIou((x0: b.x0, y0: b.y0, x1: b.x1, y1: b.y1), actor.box);
    if (iou >= bestIou) {
      best = i;
      bestIou = iou;
    }
  }
  return best;
}

/// The mask a family would pick for [target] among [masks] (whole-sheet masks): the one holding
/// most of the target's region points and seed (exactly), then the one that passes, then the
/// best box IoU. Null if none holds any of them.
Mask? pickFor(
    TruthActor target, Iterable<TruthActor> others, Iterable<Mask> masks) {
  Mask? best;
  var bestKey = (0, 0, 0.0);
  for (final m in masks) {
    final bounds = m.bounds;
    if (bounds == null) continue;
    final held = [target.seed, ...ownPoints(target)]
        .where((p) => holdsNear(m, p))
        .length;
    if (held == 0) continue;
    final check = checkWholeFigure(target, others, m);
    final key = (held, check.pass ? 1 : 0, check.iou);
    if (best == null ||
        key.$1 > bestKey.$1 ||
        (key.$1 == bestKey.$1 &&
            (key.$2 > bestKey.$2 ||
                (key.$2 == bestKey.$2 && key.$3 > bestKey.$3)))) {
      best = m;
      bestKey = key;
    }
  }
  return best;
}

/// How a figure of the cut assist came about (for tracing losses).
String provenance(ReviewFigure f, List<ReviewFigure> local) {
  if (!f.foundByAi) {
    return local.any((l) => identical(l.mask, f.mask))
        ? 'local'
        : 'local split';
  }
  if (f.fromSplit) return 'AI split';
  return local.any((l) => l.key == f.key) ? 'AI join' : 'AI cut in box';
}

/// How much a mask (whole sheet) takes beyond its figure, as two rough numbers the whole-figure
/// check doesn't see (background scribble, fence posts, paper a box-shaped cut took along):
/// its area as a share of [target]'s expected box, and the share of its pixels outside that box.
({double area, double outside})? spillOf(TruthActor target, Mask? mask) {
  final bounds = mask?.bounds;
  if (mask == null || bounds == null) return null;
  final w = mask.width, h = mask.height;
  final bx0 = (target.box.x0 * w).floor(), bx1 = (target.box.x1 * w).ceil();
  final by0 = (target.box.y0 * h).floor(), by1 = (target.box.y1 * h).ceil();
  var all = 0, outside = 0;
  for (var y = bounds.y; y < bounds.y + bounds.height; y++) {
    for (var x = bounds.x; x < bounds.x + bounds.width; x++) {
      if (mask.pixels[y * w + x] == 0) continue;
      all++;
      if (x < bx0 || x >= bx1 || y < by0 || y >= by1) outside++;
    }
  }
  return (
    area: all / ((bx1 - bx0) * (by1 - by0)),
    outside: outside / all,
  );
}
