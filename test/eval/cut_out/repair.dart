// SPDX-License-Identifier: AGPL-3.0-or-later

// Repair prototypes for the cut assist's figures (plan cut-out-quality-spike, Decision 5),
// measured on the recorded answers: no change to the app's cut. Each takes the figure the cut
// assist made for a finding and returns a repaired working mask.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/library/data/imaging/ink_map.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_memory.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/outline_relief.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart'
    show DefaultRole;
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../support/test_photos.dart';
import 'cut_out_paths.dart';
import 'hints.dart';

/// A named repair of the figure made for one finding.
typedef Repair = (String, Mask Function(ReviewFigure figure));

/// The repairs measured, for the figure made for finding [j] of [findings] among [assisted]
/// (the cut assist's result on [run]); [hints] are the scan's head and lowest points per finding
/// (the paid variant), if recorded. Without [all], only the [recommendedRepair].
List<Repair> repairs(SheetRun run, List<FigureFinding> findings, int? j,
    List<ReviewFigure> assisted,
    {Map<int, ScanHints>? hints, bool all = true}) {
  if (j == null) return const [];
  final box = findings[j].box;
  if (box == null) return const [];
  final claimed = Mask.empty(run.image.width, run.image.height);
  for (final f in assisted) {
    if (f.ai case final ai? when ai.finding != j) _addTo(claimed, f.mask);
  }
  final ink = _InkPieces.of(run);
  final hint = hints?[j];
  final w = run.image.width, h = run.image.height;
  // Centres of the other findings: a leftover holding one is that finding's.
  final centres = [
    for (final (k, f) in findings.indexed)
      if (k != j && f.box != null)
        (x: (f.box!.x0 + f.box!.x1) / 2, y: (f.box!.y0 + f.box!.y1) / 2),
  ];
  // With [inBoxParts], a leftover mostly outside the box (a fence, the ground with a lost head
  // on it) gives its part inside the box when that part touches the figure.
  Mask withLeftovers(Mask mask, NormRect around, {bool inBoxParts = false}) {
    final out = Mask(w, h, Uint8List.fromList(mask.pixels));
    final rest = <Mask>[];
    for (final f in assisted) {
      if (f.ai != null || f.mask.bounds == null) continue;
      if (_shareInside(f.mask, around) < leftoverInside) {
        rest.add(f.mask);
        continue;
      }
      if (centres.any((c) => holdsNear(f.mask, c))) continue;
      _addTo(out, f.mask);
    }
    if (inBoxParts) {
      final near = _dilated(out, 2);
      for (final m in rest) {
        final part = _inside(m, around);
        if (part.bounds == null || part.overlap(near) == 0) continue;
        if (centres.any((c) => holdsNear(part, c))) continue;
        _addTo(out, part);
      }
    }
    return out;
  }

  // Pixels outside the finding's grown box that lie in another finding's box are that one's.
  final ownBox = _grown(box, 0.04).toPixels(w, h);
  final otherBoxes = [
    for (final (k, f) in findings.indexed)
      if (k != j && f.box != null) f.box!.toPixels(w, h)
  ];
  Mask othersCut(Mask mask) {
    final out = Mask(w, h, Uint8List.fromList(mask.pixels));
    bool inBox(b, int x, int y) =>
        x >= b.x && x < b.x + b.width && y >= b.y && y < b.y + b.height;
    final bounds = mask.bounds;
    if (bounds == null) return out;
    for (var y = bounds.y; y < bounds.y + bounds.height; y++) {
      for (var x = bounds.x; x < bounds.x + bounds.width; x++) {
        final p = y * w + x;
        if (out.pixels[p] == 0 || inBox(ownBox, x, y)) continue;
        if (otherBoxes.any((b) => inBox(b, x, y))) out.pixels[p] = 0;
      }
    }
    return out;
  }

  // Boxes arbitrate between actors: a pixel outside this finding's box and inside another
  // actor's is that one's; a piece of another figure or leftover inside this box only, touching
  // this figure, is this one's. Fixed and movable things (a branch, a house) don't arbitrate:
  // their boxes often cover a figure's feet.
  final own = box.toPixels(w, h);
  final actorBoxes = [
    for (final (k, f) in findings.indexed)
      if (k != j && f.box != null && f.role == DefaultRole.actor)
        f.box!.toPixels(w, h)
  ];
  final everything = Mask.empty(w, h);
  for (final f in assisted) {
    _addTo(everything, f.mask);
  }
  Mask arbitrated(Mask mask) {
    bool inBox(b, int x, int y) =>
        x >= b.x && x < b.x + b.width && y >= b.y && y < b.y + b.height;
    final out = Mask(w, h, Uint8List.fromList(mask.pixels));
    final donors = Mask.empty(w, h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = y * w + x;
        final mine = inBox(own, x, y);
        final theirs = actorBoxes.any((b) => inBox(b, x, y));
        if (out.pixels[p] != 0 && !mine && theirs) out.pixels[p] = 0;
        if (out.pixels[p] == 0 &&
            everything.pixels[p] != 0 &&
            mine &&
            !theirs) {
          donors.pixels[p] = 255;
        }
      }
    }
    final near = _dilated(out, 2);
    final labels = withMats((mats) {
      final labelMat = mats.track(cv.Mat.empty());
      cv.connectedComponents(mats.track(matFromBytes(donors.pixels, w, h)),
          labelMat, 8, cv.MatType.CV_32S, cv.CCL_DEFAULT);
      return int32sOf(labelMat);
    });
    final touching = <int>{
      for (var p = 0; p < w * h; p++)
        if (labels[p] != 0 && near.pixels[p] != 0) labels[p]
    };
    for (var p = 0; p < w * h; p++) {
      if (touching.contains(labels[p])) out.pixels[p] = 255;
    }
    return out;
  }

  final measured = <Repair>[
    ('holes filled', (f) => filledHoles(f.mask)),
    (
      'leftovers joined',
      (f) => filledHoles(withLeftovers(f.mask, _grown(box, 0.04)))
    ),
    (
      'leftovers joined, in-box parts too',
      (f) => filledHoles(
          withLeftovers(f.mask, _grown(box, 0.04), inBoxParts: true))
    ),
    (
      'leftovers joined, in-box parts too, others cut',
      (f) => othersCut(filledHoles(
          withLeftovers(f.mask, _grown(box, 0.04), inBoxParts: true)))
    ),
    (
      'leftovers joined, in-box parts too, trimmed to ink, others cut',
      (f) => othersCut(filledHoles(ink.trimmed(filledHoles(
          withLeftovers(f.mask, _grown(box, 0.04), inBoxParts: true)))))
    ),
    (
      'leftovers joined, in-box parts too, boxes arbitrate',
      (f) => filledHoles(arbitrated(
          withLeftovers(f.mask, _grown(box, 0.04), inBoxParts: true)))
    ),
    (
      recommendedRepair,
      (f) => filledHoles(arbitrated(ink.trimmed(filledHoles(
          withLeftovers(f.mask, _grown(box, 0.04), inBoxParts: true)))))
    ),
    (
      'leftovers joined, in-box parts too, trimmed to ink',
      (f) => filledHoles(ink.trimmed(filledHoles(
          withLeftovers(f.mask, _grown(box, 0.04), inBoxParts: true))))
    ),
    (
      'leftovers joined + grown with ink pieces',
      (f) => filledHoles(ink.grow(
          withLeftovers(f.mask, _grown(box, 0.04)), box, claimed,
          boxGrowth: 0.04))
    ),
    (
      'grown with ink pieces',
      (f) => filledHoles(ink.grow(f.mask, box, claimed, boxGrowth: 0.04))
    ),
    (
      'grown with ink pieces, wide box',
      (f) => filledHoles(ink.grow(f.mask, box, claimed, boxGrowth: 0.15))
    ),
    if (hint != null) ...[
      (
        'hints kept',
        (f) => filledHoles(ink.keep(f.mask, hint.points, claimed))
      ),
      (
        'hints kept + grown, wide box',
        (f) => filledHoles(ink.grow(
            ink.keep(f.mask, hint.points, claimed), hint.boxWith(box), claimed,
            boxGrowth: 0.15))
      ),
      (
        'leftovers joined, in-box parts too, box with hints',
        (f) => filledHoles(withLeftovers(
            f.mask, _grown(hint.boxWith(box), 0.04),
            inBoxParts: true))
      ),
    ],
  ];
  return all
      ? measured
      : [
          for (final r in measured)
            if (r.$1 == recommendedRepair) r
        ];
}

/// The repair the spike recommends (docs/evaluations/cut-out-quality.md): the leftovers of the
/// cut assist's split that lie in the finding's grown box joined to its figure (whole when at
/// least [leftoverInside] of a leftover lies in the box, else its part in the box when that
/// touches the figure; never one holding another finding's centre), cut to the ink within
/// [_InkPieces.trimGap] pixels, the actors' boxes arbitrating (a pixel outside the finding's box
/// and inside another actor's is that one's; a piece of any figure or leftover inside this box
/// only, touching the figure, is this one's), holes filled.
const recommendedRepair =
    'leftovers joined, in-box parts too, trimmed to ink, boxes arbitrate';

/// The drawing's ink split into pieces (strokes and paint bridged across small gaps), per run.
final class _InkPieces {
  _InkPieces._(this.width, this.height, this.labels, this.count, this.ink);

  static final _cache = Expando<_InkPieces>();

  factory _InkPieces.of(SheetRun run) => _cache[run] ??= _build(run);

  static _InkPieces _build(SheetRun run) => withMats((mats) {
        final picture =
            mats.track(cv.imdecode(run.image.bytes, cv.IMREAD_COLOR));
        final w = picture.cols, h = picture.rows;
        final gray = mats.track(cv.cvtColor(picture, cv.COLOR_BGR2GRAY));
        final longSide = math.max(w, h);
        final ink = mats.track(inkMap(
            picture, gray, paperLevelOf(bytesOf(gray)), w * h, longSide));
        final gap = math.max(1, (longSide * gapShare).round());
        final bridged = mats.track(cv.dilate(
            ink,
            mats.track(cv.getStructuringElement(
                cv.MORPH_ELLIPSE, (2 * gap + 1, 2 * gap + 1)))));
        final labelMat = mats.track(cv.Mat.empty());
        final count = cv.connectedComponents(
            bridged, labelMat, 8, cv.MatType.CV_32S, cv.CCL_DEFAULT);
        return _InkPieces._(
            w, h, int32sOf(labelMat), count, Uint8List.fromList(bytesOf(ink)));
      });

  /// Ink pieces closer than this share of the long side are one piece.
  static const gapShare = 0.004;

  final int width, height;
  final Int32List labels;
  final int count;
  final Uint8List ink;

  /// [mask] grown by the ink pieces it touches, as long as each lies at least half inside the
  /// finding's [box] grown by [boxGrowth] and no more than a third of it is [claimed] by another
  /// finding's figure; repeated until nothing is added. Only a piece's ink is added.
  Mask grow(Mask mask, NormRect box, Mask claimed,
      {required double boxGrowth}) {
    final g = NormRect.sanitized(
        box.x0 - box.width * boxGrowth,
        box.y0 - box.height * boxGrowth,
        box.x1 + box.width * boxGrowth,
        box.y1 + box.height * boxGrowth)!;
    final b = g.toPixels(width, height);
    bool inBox(int p) {
      final x = p % width, y = p ~/ width;
      return x >= b.x && x < b.x + b.width && y >= b.y && y < b.y + b.height;
    }

    final size = List.filled(count, 0),
        inside = List.filled(count, 0),
        taken = List.filled(count, 0);
    for (var p = 0; p < labels.length; p++) {
      final l = labels[p];
      if (l == 0) continue;
      size[l]++;
      if (inBox(p)) inside[l]++;
      if (claimed.pixels[p] != 0) taken[l]++;
    }
    bool eligible(int l) =>
        l != 0 && inside[l] * 2 >= size[l] && taken[l] * 3 <= size[l];
    final out = Mask(width, height, Uint8List.fromList(mask.pixels));
    final added = List.filled(count, false);
    var changed = true;
    while (changed) {
      changed = false;
      final touched = <int>{};
      for (var p = 0; p < labels.length; p++) {
        if (out.pixels[p] != 0) touched.add(labels[p]);
      }
      for (final l in touched) {
        if (added[l] || !eligible(l)) continue;
        added[l] = true;
        changed = true;
        for (var p = 0; p < labels.length; p++) {
          if (labels[p] == l && ink[p] != 0 && inBox(p)) out.pixels[p] = 255;
        }
      }
    }
    return out;
  }

  /// [mask] cut to the drawing's ink within [trimGap] pixels, then its largest piece with the
  /// pieces that reach it within the same gap: paper and shading a box-shaped cut took along drop
  /// off, the inside of an outline comes back when the holes are filled.
  Mask trimmed(Mask mask) => withMats((mats) {
        final inkMat = mats.track(matFromBytes(ink, width, height));
        final near = bytesOf(mats.track(cv.dilate(
            inkMat,
            mats.track(cv.getStructuringElement(
                cv.MORPH_ELLIPSE, (2 * trimGap + 1, 2 * trimGap + 1))))));
        final out = Uint8List(mask.pixels.length);
        for (var p = 0; p < out.length; p++) {
          if (mask.pixels[p] != 0 && near[p] != 0) out[p] = 255;
        }
        return Mask(width, height, out);
      });

  static const trimGap = 4;

  /// [mask] with the ink pieces at [points] (0..1; a piece within a finger's reach) added,
  /// except where [claimed] by another finding's figure; joined to the mask with a straight
  /// band if they don't touch it, so the figure stays one piece.
  Mask keep(Mask mask, List<NormPoint> points, Mask claimed) {
    final out = Mask(width, height, Uint8List.fromList(mask.pixels));
    final r = (WholeFigureRules.regionRadius * math.max(width, height)).round();
    for (final p in points) {
      final cx = (p.x * width).floor(), cy = (p.y * height).floor();
      final near = <int>{};
      for (var y = math.max(0, cy - r);
          y <= math.min(height - 1, cy + r);
          y++) {
        for (var x = math.max(0, cx - r);
            x <= math.min(width - 1, cx + r);
            x++) {
          final l = labels[y * width + x];
          if (l != 0) near.add(l);
        }
      }
      for (final l in near) {
        var size = 0, taken = 0;
        for (var q = 0; q < labels.length; q++) {
          if (labels[q] != l) continue;
          size++;
          if (claimed.pixels[q] != 0) taken++;
        }
        if (taken * 3 > size) continue;
        for (var q = 0; q < labels.length; q++) {
          if (labels[q] == l && ink[q] != 0) out.pixels[q] = 255;
        }
      }
    }
    return out;
  }
}

/// A leftover figure (no finding) joins a finding's figure when at least this share of it lies
/// inside the finding's grown box.
const leftoverInside = 0.6;

NormRect _grown(NormRect box, double g) => NormRect.sanitized(
    box.x0 - box.width * g,
    box.y0 - box.height * g,
    box.x1 + box.width * g,
    box.y1 + box.height * g)!;

/// [mask]'s pixels inside [box].
Mask _inside(Mask mask, NormRect box) {
  final b = box.toPixels(mask.width, mask.height);
  final out = Mask.empty(mask.width, mask.height);
  for (var y = b.y; y < b.y + b.height; y++) {
    for (var x = b.x; x < b.x + b.width; x++) {
      final p = y * mask.width + x;
      if (mask.pixels[p] != 0) out.pixels[p] = 255;
    }
  }
  return out;
}

/// [mask] dilated by [r] pixels (a square).
Mask _dilated(Mask mask, int r) => withMats((mats) {
      final mat =
          mats.track(matFromBytes(mask.pixels, mask.width, mask.height));
      final out = mats.track(cv.dilate(
          mat,
          mats.track(cv
              .getStructuringElement(cv.MORPH_RECT, (2 * r + 1, 2 * r + 1)))));
      return Mask(mask.width, mask.height, Uint8List.fromList(bytesOf(out)));
    });

/// The share of [mask]'s pixels inside [box] (0..1).
double _shareInside(Mask mask, NormRect box) {
  final b = box.toPixels(mask.width, mask.height);
  var inside = 0, all = 0;
  for (var y = 0; y < mask.height; y++) {
    for (var x = 0; x < mask.width; x++) {
      if (mask.pixels[y * mask.width + x] == 0) continue;
      all++;
      if (x >= b.x && x < b.x + b.width && y >= b.y && y < b.y + b.height) {
        inside++;
      }
    }
  }
  return all == 0 ? 0 : inside / all;
}

/// [mask] with every hole inside its outer outlines filled.
Mask filledHoles(Mask mask) => withMats((mats) {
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

void _addTo(Mask into, Mask part) {
  for (var p = 0; p < into.pixels.length; p++) {
    if (part.pixels[p] != 0) into.pixels[p] = 255;
  }
}

/// Repairs of a promptable model's mask for finding [j] (Decision 6 with Decision 5): thin parts
/// the model leaves out (claws, a string) come back as the ink pieces that touch the mask.
List<(String, Mask Function(Mask))> modelRepairs(SheetRun run,
    List<FigureFinding> findings, int? j, List<ReviewFigure> assisted) {
  final box = j == null ? null : findings[j].box;
  if (box == null) return const [];
  final claimed = Mask.empty(run.image.width, run.image.height);
  for (final f in assisted) {
    if (f.ai case final ai? when ai.finding != j) _addTo(claimed, f.mask);
  }
  final ink = _InkPieces.of(run);
  return [
    (
      'grown with ink pieces',
      (m) => filledHoles(ink.grow(m, box, claimed, boxGrowth: 0.04))
    ),
  ];
}
