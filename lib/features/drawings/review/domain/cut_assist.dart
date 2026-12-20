// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import '../../library/library_model.dart';
import 'mask.dart';
import 'cut_repair.dart';
import 'mask_ops.dart';
import 'review.dart';
import 'review_ports.dart';

/// The cut assist's thresholds (plan ai-cut-assist, ADR-0017): the AI scan's boxes help the
/// local cut, the masks stay local. Tuned on 2026-12-17 against the six real photos with the
/// recorded answers (`test/features/drawings/review/ai_cut_assist_eval_test.dart`,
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

  /// A split part is its finding only from this box IoU with the finding's box; a smaller part
  /// is a sliver, and the finding is cut in its box (plan scan-follow-ups; 0.2–0.6 give the
  /// same actors, 0.1 loses the bunny, 0.4–0.6 one more item with Haiku's answers).
  static const minSplitIou = 0.4;

  /// The model path (plan cut-out-fix): the model has this long per drawing to cut every
  /// finding, else the cut assist cuts without it.
  static const modelTimeout = Duration(seconds: 30);

  /// Ink pieces closer than this share of the long side are one piece (the ink growth).
  static const inkGapShare = 0.004;

  /// The model-free repair: a figure is cut to the ink within this many working pixels...
  static const trimGap = 4;

  /// ...and a leftover (a figure without a finding) joins a finding's figure whole when at least
  /// this share of it lies in the finding's grown box (else only its part in the box touching
  /// the figure). Measured on the six real photos (plan cut-out-quality-spike).
  static const leftoverInside = 0.6;

  /// The model path: what is left of a figure of the local search after the findings took their
  /// pixels is opened by this many pixels (a sliver along a finding's edge is no figure).
  static const restOpening = 2;
}

/// [box] grown by [CutAssistRules.boxGrowth] on each side, inside 0..1.
NormRect grownBox(NormRect box) {
  const g = CutAssistRules.boxGrowth;
  return NormRect.sanitized(box.x0 - box.width * g, box.y0 - box.height * g,
      box.x1 + box.width * g, box.y1 + box.height * g)!;
}

/// The review's presort with the cut assist (plan ai-cut-assist, ADR-0017; plan cut-out-fix,
/// ADR-0025): [figures] (the local search's, at [image]'s size) with the AI scan's [findings], of
/// which only those in [open] take part (no saved figure was matched to them, none of [figures]
/// shows them yet), and only those with a box that is not a background finding on a background
/// element.
///
/// **With [model]** (available in this build): [_modelCut] cuts every taking part finding with
/// the model, prompted by its box, within [modelTimeout]; each mask grows by the ink pieces it
/// touches ([FigureCutter.growWithInk]); a finding the model gives nothing for is cut in its box
/// ([FigureCutter.cutInBox]); the findings arbitrate their shared pixels ([arbitrateFindings]);
/// a mask that is a figure already there (saved or shown, overlap ≥ [existingFigureOverlap]) is
/// left out. The local search's figures lose the findings' pixels; a rest of at least
/// [minKeptPartShare] stays a figure without a finding.
///
/// **Without it** (no model, not available, an error or the timeout): the cut with the boxes
/// ([_boxCut], steps 0–3 below), then each figure with a finding repaired ([_repaired]; with
/// [repair] false, left out for measuring):
/// 0. **pieces joined:** new figures lying inside one finding's grown box that together match it
///    clearly better than any one of them ([findJoins] with the `join…` rules of
///    [CutAssistRules]; not a piece holding another finding's centre or a background piece for
///    a figure finding) become one figure (their masks' union) with that finding, marked
///    [ReviewFigure.foundByAi]; it takes no part in the split, so a join is never split again
///    and a split part is never joined;
/// 1. **merges split:** a new figure that is a merge ([findMerges] with
///    [CutAssistRules.mergeMinFindings]; a background finding whose centre lies on a background
///    element, a `fixed` figure among the figures and [others], doesn't count) is split with
///    [FigureCutter.separate], seeded by [splitSeeds] (each finding's own area, or its centre),
///    inside the findings' grown boxes ([grownBox]); the parts are matched to those findings one
///    to one ([matchFindings], at least [CutAssistRules.minSplitIou], else the finding is cut in
///    its box in step 3) and marked [ReviewFigure.foundByAi]; the rest
///    of the figure (outside the boxes: a fence, the ground) and parts without a finding stay as
///    figures, so no pixel is lost;
/// 2. **matching:** the rest of the new figures take the findings they match ([withFindings]);
/// 3. **cut in the box:** every finding still open with a box is cut inside it
///    ([FigureCutter.cutInBox]) as a new figure marked [ReviewFigure.foundByAi]; a background
///    finding only if no background element covers its centre, and a cut that is a figure
///    already there (overlap ≥
///    [existingFigureOverlap]) is left out.
///
/// [cancelled] is passed to the model's run (it stops at its next step once it returns true,
/// then the boxes cut as without the model). [join] false leaves step 0 out (for measuring it). [others] are figures shown besides (the saved ones in "Cut more"); keys of new figures follow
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
  bool repair = true,
  FigureModel? model,
  Duration modelTimeout = CutAssistRules.modelTimeout,
  bool Function()? cancelled,
}) async {
  final openList = open.toList();
  if (model != null) {
    try {
      // Under the same time limit: the first check copies the model on Android.
      if (await model.available().timeout(modelTimeout)) {
        final cut = await _modelCut(figures, findings, openList,
            image: image,
            cutter: cutter,
            model: model,
            others: others,
            timeout: modelTimeout,
            cancelled: cancelled);
        if (cut != null) return cut;
      }
    } on Object {
      // The model only helps: on any failure or the timeout the boxes cut as without it (no
      // details logged: they could describe the drawing).
    }
  }
  final cut = await _boxCut(figures, findings, openList,
      image: image, cutter: cutter, others: others, join: join);
  if (!repair) return cut;
  return _repaired(cut, findings, _taking(figures, findings, openList, others),
      image: image, cutter: cutter);
}

/// The findings of [open] that take part in the cut assist: open (no figure of [figures] shows
/// them), with a box, and not a background finding whose centre a background element among
/// [figures] and [others] covers. Sorted.
List<int> _taking(List<ReviewFigure> figures, List<FigureFinding> findings,
    List<int> open, List<ReviewFigure> others) {
  final taken = {
    for (final f in figures)
      if (f.ai case final ai?) ai.finding
  };
  final shown = [...figures, ...others];
  return [
    for (final i in {...open}.toList()..sort())
      if (i >= 0 &&
          i < findings.length &&
          !taken.contains(i) &&
          findings[i].box != null &&
          !_onBackground(findings[i], shown))
        i
  ];
}

/// Whether [finding] is a background finding whose centre a background element among [among]
/// covers (it is that element, or part of it).
bool _onBackground(FigureFinding finding, Iterable<ReviewFigure> among) {
  if (finding.role != DefaultRole.fixed || finding.box == null) return false;
  final centre = boxCentre(finding.box!);
  return among.any((f) {
    final w = f.mask.width, h = f.mask.height;
    return f.defaultRole == DefaultRole.fixed &&
        f.mask.isSet((centre.x * w).floor().clamp(0, w - 1),
            (centre.y * h).floor().clamp(0, h - 1));
  });
}

/// The model path of [assistCut]; null when no finding takes part (then the boxes match as
/// without the model). Throws on the model's or the cutter's failure and on the timeout.
Future<List<ReviewFigure>?> _modelCut(
  List<ReviewFigure> figures,
  List<FigureFinding> findings,
  List<int> open, {
  required ReviewImage image,
  required FigureCutter cutter,
  required FigureModel model,
  required List<ReviewFigure> others,
  required Duration timeout,
  bool Function()? cancelled,
}) async {
  final width = image.width, height = image.height;
  final taking = _taking(figures, findings, open, others);
  if (taking.isEmpty) return null;
  final boxes = [for (final i in taking) findings[i].box!];
  // On the timeout the model's run is told to stop, so it doesn't hold its memory while the
  // fallback runs.
  var stopped = false;
  final List<Mask?> raw;
  try {
    raw = await model
        .cutBoxes(image, boxes,
            cancelled: () => stopped || (cancelled?.call() ?? false))
        .timeout(timeout);
  } on TimeoutException {
    stopped = true;
    rethrow;
  }
  if (raw.length != boxes.length) {
    throw StateError('the model gave ${raw.length} masks for ${boxes.length}');
  }
  for (final m in raw) {
    if (m != null && (m.width != width || m.height != height)) {
      throw StateError('a model mask of the wrong size');
    }
  }
  final grown = await cutter.growWithInk(
      image,
      [
        for (final m in raw)
          if (m == null || m.isEmpty) null else m
      ],
      boxes);
  final masks = [...grown];
  // A finding the model gives nothing for is cut in its box, as without the model.
  for (var k = 0; k < masks.length; k++) {
    if (masks[k]?.isEmpty ?? true) {
      masks[k] = await cutter.cutInBox(image, boxes[k]);
    }
  }
  final fair = arbitrateFindings(masks, boxes);

  bool isNew(ReviewFigure f) => f.savedId == null && f.ai == null;
  final kept = [
    for (final f in figures)
      if (!isNew(f)) f
  ];
  final keptPixels = Mask.empty(width, height);
  for (final f in kept) {
    _addTo(keptPixels, f.mask);
  }
  var nextKey =
      [...figures, ...others].fold(0, (k, f) => f.key >= k ? f.key + 1 : k);
  final made = <ReviewFigure>[];
  final takenPixels = Mask.empty(width, height);
  for (final (k, m) in fair.indexed) {
    if (m == null || m.isEmpty) continue;
    if ([...kept, ...others].any((f) => _sameFigure(f.mask, m))) continue;
    final own = kept.isEmpty ? m : m.subtract(keptPixels);
    if (own.isEmpty) continue;
    _addTo(takenPixels, own);
    made.add(ReviewFigure.suggested(nextKey++, own)
        .withFinding(taking[k], findings[taking[k]], foundByAi: true));
  }
  final minArea = width * height * minKeptPartShare;
  final result = [
    for (final f in figures)
      if (!isNew(f) || f.mask.overlap(takenPixels) == 0)
        f
      else if (_opened(f.mask.subtract(takenPixels), CutAssistRules.restOpening)
          case final rest when rest.area >= minArea)
        f.copyWith(mask: rest),
    ...made,
  ];
  // The open findings the model didn't take (a background finding on a background element, a
  // finding without a box) match the local figures as without the model.
  final takingSet = taking.toSet();
  return withFindings(
      result,
      findings,
      [
        for (final i in open)
          if (!takingSet.contains(i)) i
      ],
      width: width,
      height: height);
}

/// [mask] opened by [r] pixels (eroded, then dilated, within [mask]): slivers thinner than about
/// 2r + 1 pixels drop off.
Mask _opened(Mask mask, int r) {
  final w = mask.width, h = mask.height;
  final outside = Mask(w, h, Uint8List(w * h));
  for (var p = 0; p < outside.pixels.length; p++) {
    if (mask.pixels[p] == 0) outside.pixels[p] = 255;
  }
  final eroded = Mask.empty(w, h);
  final grownOutside = dilatedSquare(outside, r);
  for (var p = 0; p < eroded.pixels.length; p++) {
    if (grownOutside.pixels[p] == 0) eroded.pixels[p] = 255;
  }
  final back = dilatedSquare(eroded, r);
  final out = Mask.empty(w, h);
  for (var p = 0; p < out.pixels.length; p++) {
    if (back.pixels[p] != 0 && mask.pixels[p] != 0) out.pixels[p] = 255;
  }
  return out;
}

/// The model-free repair of [assistCut]'s fallback (the cut-out spike's recommended repair):
/// each of [cut]'s new figures with one of the [taking] findings gets the leftovers in its
/// finding's grown box ([withLeftovers]), its holes filled, is cut to the ink
/// ([FigureCutter.trimToInk]), the actors' boxes arbitrate ([boxesArbitrate]) and its holes are
/// filled again. The repaired figures arbitrate their shared pixels ([arbitrateFindings]); the
/// leftovers lose what the figures took (a rest under [minKeptPartShare] is dropped).
Future<List<ReviewFigure>> _repaired(
    List<ReviewFigure> cut, List<FigureFinding> findings, List<int> taking,
    {required ReviewImage image, required FigureCutter cutter}) async {
  final width = image.width, height = image.height;
  final takingSet = taking.toSet();
  final targets = [
    for (final (i, f) in cut.indexed)
      if (f.savedId == null &&
          f.ai != null &&
          takingSet.contains(f.ai!.finding) &&
          f.mask.bounds != null)
        i
  ];
  if (targets.isEmpty) return cut;
  bool isLeftover(ReviewFigure f) =>
      f.savedId == null && f.ai == null && f.mask.bounds != null;
  final leftovers = [
    for (final f in cut)
      if (isLeftover(f)) f
  ];
  // What the actors' boxes hand out: the leftovers and the actors' figures, not the figures of
  // the other findings (a heart the AI found stays the heart's); background pieces only to a
  // background finding (as in step 0).
  final everything = Mask.empty(width, height),
      everythingButBackground = Mask.empty(width, height);
  for (final f in cut) {
    if (f.ai == null || findings[f.ai!.finding].role == DefaultRole.actor) {
      _addTo(everything, f.mask);
      if (!(f.ai == null && f.defaultRole == DefaultRole.fixed)) {
        _addTo(everythingButBackground, f.mask);
      }
    }
  }
  // A background piece joins only a background finding (as in step 0).
  bool mayJoin(ReviewFigure leftover, int finding) =>
      findings[finding].role == DefaultRole.fixed ||
      leftover.defaultRole != DefaultRole.fixed;
  // A leftover lying mostly in several findings' grown boxes joins only the smallest of them (a
  // heart's piece in the owl's sheet-wide box is the heart's).
  final owner = <int, int>{};
  for (final (l, leftover) in leftovers.indexed) {
    for (final t in targets) {
      final j = cut[t].ai!.finding;
      if (!mayJoin(leftover, j) ||
          shareInside(leftover.mask, grownBox(findings[j].box!)) <
              CutAssistRules.leftoverInside) {
        continue;
      }
      final best = owner[l];
      if (best == null || findings[j].box!.area < findings[best].box!.area) {
        owner[l] = j;
      }
    }
  }
  final joined = <Mask>[];
  for (final t in targets) {
    final j = cut[t].ai!.finding;
    final (mask, _) = withLeftovers(
        cut[t].mask,
        grownBox(findings[j].box!),
        [
          for (final (l, f) in leftovers.indexed)
            if (mayJoin(f, j) && (owner[l] ?? j) == j) f.mask
        ],
        [
          for (final (k, f) in findings.indexed)
            if (k != j && f.box != null) boxCentre(f.box!)
        ],
        leftoverInside: CutAssistRules.leftoverInside);
    joined.add(mask);
  }
  final trimmed = await cutter.trimToInk(image, await cutter.fillHoles(joined));
  final arbitrated = [
    for (final (n, t) in targets.indexed)
      () {
        final j = cut[t].ai!.finding;
        return boxesArbitrate(
            trimmed[n],
            findings[j].box!.toPixels(width, height),
            [
              for (final (k, f) in findings.indexed)
                if (k != j && f.box != null && f.role == DefaultRole.actor)
                  f.box!.toPixels(width, height)
            ],
            findings[j].role == DefaultRole.fixed
                ? everything
                : everythingButBackground);
      }(),
  ];
  final repaired = arbitrateFindings(await cutter.fillHoles(arbitrated), [
    for (final t in targets) findings[cut[t].ai!.finding].box!
  ], first: [
    for (final t in targets)
      findings[cut[t].ai!.finding].role == DefaultRole.actor
  ]);
  final byIndex = {
    for (final (n, t) in targets.indexed) t: repaired[n]!,
  };
  final taken = Mask.empty(width, height);
  for (final m in byIndex.values) {
    _addTo(taken, m);
  }
  final minArea = width * height * minKeptPartShare;
  return [
    for (final (i, f) in cut.indexed)
      if (byIndex[i] case final m?)
        // An arbitration that leaves nothing keeps the cut as it was.
        m.isEmpty || m.samePixels(f.mask) ? f : f.copyWith(mask: m)
      else if (!isLeftover(f) || f.mask.overlap(taken) == 0)
        f
      else if (f.mask.subtract(taken) case final rest when rest.area >= minArea)
        f.copyWith(mask: rest),
  ];
}

/// Steps 0–3 of [assistCut] (the cut with the boxes, without the model).
Future<List<ReviewFigure>> _boxCut(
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
  // Findings a split part covered only as a sliver: cut in their box, never matched (step 2).
  final cutInBoxOnly = <int>{};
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
    final heldBoxes = [for (final index in held) findings[index].box!];
    final (seeds, groups) = splitSeeds(heldBoxes, inBoxes,
        [for (final index in held) findings[index].role == DefaultRole.fixed]);
    final parts = await cutter.separate(image, inBoxes, seeds, groups: groups);
    final partBoxes = [
      for (final part in parts) normalizedBox(part.bounds!, width, height)
    ];
    final matches = matchFindings(partBoxes, heldBoxes);
    // A part that covers little of its finding's box is a sliver of it (the rest of that figure
    // lies in another local figure): the finding is cut in its box instead (step 3).
    for (final MapEntry(key: i, value: m) in [...matches.entries]) {
      if (partBoxes[i].iou(heldBoxes[m]) < CutAssistRules.minSplitIou) {
        matches.remove(i);
        cutInBoxOnly.add(held[m]);
      }
    }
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
  result = withFindings(result, findings, openSet.difference(cutInBoxOnly),
      width: width, height: height);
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

/// The seeds that split [figure] (a merge) at [boxes], the findings it holds ([background]: which
/// of them are background elements), and the part of each seed (plan scan-follow-ups, measured
/// on the six real photos). A merge of two or more figure findings is seeded with each finding's
/// own area: the figure's pixels (every third in each direction) inside its box that no other
/// box covers, except a box holding the whole of it (the inner finding keeps its pixels). Its
/// centre seeds a finding without such pixels, and every finding of a merge with fewer figure
/// findings (a figure with a background element or items around it keeps the centre seeds:
/// own areas there cost an item).
(List<MaskPoint>, List<int>?) splitSeeds(
    List<NormRect> boxes, Mask figure, List<bool> background) {
  final width = figure.width, height = figure.height;
  MaskPoint centre(NormRect b) =>
      (x: boxCentre(b).x * width, y: boxCentre(b).y * height);
  if (background.where((b) => !b).length < 2) {
    return ([for (final b in boxes) centre(b)], null);
  }
  final px = [for (final b in boxes) b.toPixels(width, height)];
  bool inBox(PixelBox b, int x, int y) =>
      x >= b.x && x < b.x + b.width && y >= b.y && y < b.y + b.height;
  bool holds(PixelBox outer, PixelBox inner) =>
      outer.x <= inner.x &&
      outer.y <= inner.y &&
      outer.x + outer.width >= inner.x + inner.width &&
      outer.y + outer.height >= inner.y + inner.height;

  final seeds = <MaskPoint>[], groups = <int>[];
  for (final (j, b) in px.indexed) {
    final others = [
      for (final (k, o) in px.indexed)
        if (k != j && !holds(o, b)) o
    ];
    var any = false;
    for (var y = b.y; y < b.y + b.height; y += _ownAreaStep) {
      for (var x = b.x; x < b.x + b.width; x += _ownAreaStep) {
        if (!figure.isSet(x, y) || others.any((o) => inBox(o, x, y))) continue;
        seeds.add((x: x + 0.5, y: y + 0.5));
        groups.add(j);
        any = true;
      }
    }
    if (!any) {
      seeds.add(centre(boxes[j]));
      groups.add(j);
    }
  }
  return (seeds, groups);
}

/// The own area's seeds lie this many working pixels apart (each seeds a small disc).
const _ownAreaStep = 3;
