// SPDX-License-Identifier: AGPL-3.0-or-later

import 'description_vocabulary.dart';
import 'drawing_analysis.dart';
import 'figure.dart';
import 'finding_match.dart';
import 'mask.dart';
import 'mask_ops.dart';
import 'review.dart';
import 'review_ports.dart';

/// The cut assist's thresholds (plan ai-cut-assist, ADR-0017): the AI scan's boxes help the
/// local cut, the masks stay local. Tuned on 2026-12-17 against the six real photos with the
/// recorded answers (`test/features/drawings/ai_cut_assist_eval_test.dart`,
/// `docs/evaluations/ai-scan.md`, "Cut assist").
abstract final class CutAssistRules {
  /// The AI's box grows by this share of its width and height on each side (rough boxes cut
  /// figures off): for `FigureCutter.cutInBox` and for splitting a merge. Measured: 0 and 0.08
  /// gave fewer acceptable actors.
  static const boxGrowth = 0.04;

  /// `FigureCutter.cutInBox` keeps GrabCut's result to the drawing's ink map dilated by this
  /// many working pixels.
  static const inkDilation = 2;

  /// A cut part smaller than this share of the AI's box is no figure (null).
  static const minBoxShare = 0.15;

  /// A cut part running along this many sides of the grown box is a background band or area
  /// passing through it, not a figure (null)...
  static const maxFullSides = 4;

  /// ...where a side counts when the part covers at least this share of its length.
  static const fullSideShare = 0.9;

  /// A finding's box covering at least this share of a cut figure's box is that figure, not a
  /// part of a merge.
  static const mergeCoverShare = 0.7;

  /// A cut figure is a merge from this many findings on that each cover less than
  /// [mergeCoverShare] of its box. One, not two as planned: a figure much larger than the one
  /// finding it holds is that finding merged with background (the cat with its ground, the girl
  /// with the furniture); measured 13 instead of 10 of 18 actors acceptable.
  static const mergeMinFindings = 1;

  /// A cut figure lying at least this share inside a finding's grown box is a piece of it...
  static const joinInsideShare = 0.8;

  /// ...and two or more pieces are joined when the box around them overlaps the finding's box
  /// by at least this IoU...
  static const joinMinIou = 0.5;

  /// ...and by at least this much more than the best single piece (owner, 2026-12-17: figures
  /// the local search split into several pieces). Measured: inside 0.6–0.9, IoU 0.4–0.65 and
  /// gain 0.05–0.1 all give the same result; gain 0.2 loses a princess.
  static const joinMinGain = 0.1;
}

/// [box] grown by [CutAssistRules.boxGrowth] on each side, inside 0..1.
NormRect grownBox(NormRect box) {
  const g = CutAssistRules.boxGrowth;
  return NormRect.sanitized(box.x0 - box.width * g, box.y0 - box.height * g,
      box.x1 + box.width * g, box.y1 + box.height * g)!;
}

/// The review's presort with the cut assist (plan ai-cut-assist, ADR-0017): [figures] (the local
/// search's, at [image]'s size) with the AI scan's [findings], of which only those in [open]
/// take part (no saved figure was matched to them, none of [figures] shows them yet). In this
/// order:
/// 0. **pieces joined:** new figures lying inside one finding's grown box that together match it
///    clearly better than any one of them ([findJoins] with the `join…` rules of
///    [CutAssistRules]; not a piece holding another finding's centre or a background piece for
///    a figure finding) become one figure (their masks' union) with that finding, marked
///    [ReviewFigure.foundByAi]; it takes no part in the split, so a join is never split again
///    and a split part is never joined;
/// 1. **merges split:** a new figure that is a merge ([findMerges] with
///    [CutAssistRules.mergeMinFindings]; a background finding whose centre lies on a background
///    element, a `fixed` figure among the figures and [others], doesn't count) is split with [FigureCutter.separate] at the centres of
///    the findings it holds, inside their grown boxes ([grownBox]); the parts are matched to
///    those findings one to one ([matchFindings]) and marked [ReviewFigure.foundByAi]; the rest
///    of the figure (outside the boxes: a fence, the ground) and parts without a finding stay as
///    figures, so no pixel is lost;
/// 2. **matching:** the rest of the new figures take the findings they match ([withFindings]);
/// 3. **cut in the box:** every finding still open with a box is cut inside it
///    ([FigureCutter.cutInBox]) as a new figure marked [ReviewFigure.foundByAi]; a background
///    finding only if no background element covers its centre, and a cut that is a figure
///    already there (overlap ≥
///    [existingFigureOverlap]) is left out.
///
/// [join] false leaves step 0 out (for measuring it). [others] are figures shown besides (the saved ones in "Cut more"); keys of new figures follow
/// the largest key of [figures] and [others]. Nothing the AI returned is dropped: a finding that
/// ends without a figure stays open in the library's record.
Future<List<ReviewFigure>> assistCut(
  List<ReviewFigure> figures,
  List<FigureFinding> findings,
  Iterable<int> open, {
  required ReviewImage image,
  required FigureCutter cutter,
  List<ReviewFigure> others = const [],
  bool join = true,
}) async {
  final width = image.width, height = image.height;
  var nextKey =
      [...figures, ...others].fold(0, (k, f) => f.key >= k ? f.key + 1 : k);
  final taken = {
    for (final f in figures)
      if (f.ai case final ai?) ai.finding
  };
  final openSet = {
    for (final i in open)
      if (i >= 0 && i < findings.length && !taken.contains(i)) i
  };
  int px(double v, int size) => (v * size).floor().clamp(0, size - 1);
  bool keptPart(Mask m) => m.area >= m.width * m.height * minKeptPartShare;

  var result = [...figures];
  List<ReviewFigure> fresh() => [
        for (final f in result)
          if (f.savedId == null && f.ai == null && f.mask.bounds != null) f,
      ];
  // A background finding on a background element is that element (or part of it): it
  // neither splits it nor is cut again.
  bool onBackground(int index, Iterable<ReviewFigure> among) {
    final finding = findings[index];
    if (finding.role != DefaultRole.fixed) return false;
    final centre = boxCentre(finding.box!);
    final cx = px(centre.x, width), cy = px(centre.y, height);
    return among
        .any((f) => f.defaultRole == DefaultRole.fixed && f.mask.isSet(cx, cy));
  }

  final withBox = [
    for (final i in openSet.toList()..sort())
      if (findings[i].box != null && !onBackground(i, [...result, ...others])) i
  ];

  // 0. Pieces joined.
  final grown = {
    for (final j in withBox)
      j: grownBox(findings[j].box!).toPixels(width, height)
  };
  if (join) {
    final pieces = fresh();
    // A piece holding another finding's centre is that finding's too (the split below takes it
    // apart); a background piece joins only a background finding (code review).
    bool joinable(int i, int j) {
      final piece = pieces[i];
      if (piece.defaultRole == DefaultRole.fixed &&
          findings[j].role != DefaultRole.fixed) {
        return false;
      }
      for (final (k, other) in findings.indexed) {
        if (k == j || other.box == null) continue;
        final centre = boxCentre(other.box!);
        if (piece.mask.isSet(px(centre.x, width), px(centre.y, height))) {
          return false;
        }
      }
      return true;
    }

    final joins = findJoins(
      [for (final f in pieces) normalizedBox(f.mask.bounds!, width, height)],
      [for (final f in findings) f.box],
      open: withBox,
      inside: (i, j) =>
          joinable(i, j) ? _shareInside(pieces[i].mask, grown[j]!) : 0,
      insideShare: CutAssistRules.joinInsideShare,
      minIou: CutAssistRules.joinMinIou,
      minGain: CutAssistRules.joinMinGain,
    );
    for (final MapEntry(key: j, value: members) in joins.entries) {
      final index = j;
      final box = grown[index]!;
      final parts = [for (final m in members) pieces[m]];
      // The pieces inside the finding's grown box become one figure; what lies outside (a
      // neighbour's arm, a scribble) stays a figure of its own if it is big enough, otherwise it
      // goes with the join, so no pixel is lost.
      final union = Mask.empty(width, height);
      final rests = <ReviewFigure>[];
      for (final part in parts) {
        final rest = part.mask.subtract(_boxMask(box, width, height));
        final inBox = part.mask.subtract(rest);
        if (keptPart(rest)) {
          rests.add(ReviewFigure.suggested(part.key, rest, fromSplit: true));
          _addTo(union, inBox);
        } else {
          _addTo(union, part.mask);
        }
      }
      final keys = [for (final part in parts) part.key];
      final joinKey = keys.firstWhere((k) => rests.every((f) => f.key != k),
          orElse: () => nextKey++);
      final made = [
        ReviewFigure.suggested(joinKey, union)
            .withFinding(index, findings[index], foundByAi: true),
        ...rests,
      ];
      final first = result.indexWhere((f) => keys.contains(f.key));
      result = [
        ...result.take(first),
        ...made,
        ...result.skip(first).where((f) => !keys.contains(f.key)),
      ];
      openSet.remove(index);
    }
  }
  withBox.removeWhere((i) => !openSet.contains(i));

  // 1. Merges split.
  final candidates = fresh();
  final merges = findMerges(
    [for (final f in candidates) normalizedBox(f.mask.bounds!, width, height)],
    [for (final i in withBox) findings[i].box],
    holds: (i, p) => candidates[i].mask.isSet(px(p.x, width), px(p.y, height)),
    coverShare: CutAssistRules.mergeCoverShare,
    minParts: CutAssistRules.mergeMinFindings,
  );
  for (final MapEntry(key: c, value: members) in merges.entries) {
    final figure = candidates[c];
    final held = [for (final m in members) withBox[m]];
    final boxes = Mask.empty(width, height);
    for (final index in held) {
      final b = grownBox(findings[index].box!).toPixels(width, height);
      for (var y = b.y; y < b.y + b.height; y++) {
        boxes.pixels.fillRange(y * width + b.x, y * width + b.x + b.width, 255);
      }
    }
    final inBoxes = figure.mask.subtract(figure.mask.subtract(boxes));
    if (inBoxes.isEmpty) continue;
    final parts = await cutter.separate(image, inBoxes, [
      for (final index in held)
        (
          x: boxCentre(findings[index].box!).x * width,
          y: boxCentre(findings[index].box!).y * height,
        ),
    ]);
    final matches = matchFindings(
      [for (final part in parts) normalizedBox(part.bounds!, width, height)],
      [for (final index in held) findings[index].box],
    );
    if (matches.isEmpty) continue;
    final made = <ReviewFigure>[];
    final rest = figure.mask.subtract(inBoxes);
    // The rest keeps the figure's key; with no rest, the largest part does.
    var keepKey = !keptPart(rest);
    for (final (i, part) in parts.indexed) {
      final key = keepKey ? figure.key : nextKey++;
      keepKey = false;
      var split = ReviewFigure.suggested(key, part, fromSplit: true);
      if (matches[i] case final m?) {
        split = split.withFinding(held[m], findings[held[m]], foundByAi: true);
        openSet.remove(held[m]);
      }
      made.add(split);
    }
    if (keptPart(rest)) {
      made.add(ReviewFigure.suggested(figure.key, rest, fromSplit: true));
    }
    result = [
      for (final f in result)
        if (f.key == figure.key) ...made else f,
    ];
  }

  // 2. Matching (plan ai-scan).
  result =
      withFindings(result, findings, openSet, width: width, height: height);
  for (final f in result) {
    if (f.ai case final ai?) openSet.remove(ai.finding);
  }

  // 3. Cut in the box.
  final shown = [...result, ...others];
  for (final index in openSet.toList()..sort()) {
    final finding = findings[index];
    final box = finding.box;
    if (box == null || onBackground(index, shown)) continue;
    final mask = await cutter.cutInBox(image, box);
    if (mask == null || mask.isEmpty) continue;
    if ([...result, ...others].any((f) => _sameFigure(f.mask, mask))) {
      continue;
    }
    result.add(ReviewFigure.suggested(nextKey++, mask)
        .withFinding(index, finding, foundByAi: true));
  }
  return result;
}

/// A [width] × [height] mask set inside [box].
Mask _boxMask(PixelBox box, int width, int height) {
  final mask = Mask.empty(width, height);
  for (var y = box.y; y < box.y + box.height && y < height; y++) {
    final x1 = box.x + box.width < width ? box.x + box.width : width;
    mask.pixels.fillRange(y * width + box.x, y * width + x1, 255);
  }
  return mask;
}

/// Sets [part]'s pixels in [into].
void _addTo(Mask into, Mask part) {
  for (var p = 0; p < into.pixels.length; p++) {
    if (part.pixels[p] != 0) into.pixels[p] = 255;
  }
}

/// The share of [mask]'s pixels inside [box].
double _shareInside(Mask mask, PixelBox box) {
  final area = mask.area;
  if (area == 0) return 0;
  var inside = 0;
  for (var y = box.y; y < box.y + box.height && y < mask.height; y++) {
    for (var x = box.x; x < box.x + box.width && x < mask.width; x++) {
      if (mask.pixels[y * mask.width + x] != 0) inside++;
    }
  }
  return inside / area;
}

bool _sameFigure(Mask a, Mask b) {
  final both = a.overlap(b);
  return both > 0 && both / (a.area + b.area - both) >= existingFigureOverlap;
}
