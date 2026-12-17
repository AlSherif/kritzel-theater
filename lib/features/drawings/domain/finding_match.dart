// SPDX-License-Identifier: AGPL-3.0-or-later

import 'description_vocabulary.dart';
import 'figure.dart';

/// Two boxes count as the same figure from this overlap (intersection over union) on.
const findingMatchIou = 0.3;

/// Matches cut figures to the AI scan's findings by their boxes (ADR-0017 as amended by plan
/// ai-scan; the cut assist of plan 4 reuses it). [figures] and [findings] are boxes in 0..1 of
/// the same drawing; a finding without a box (null) matches nothing.
///
/// One to one: first the pairs overlapping by at least [findingMatchIou], the best first; then,
/// among the rest, the pairs where each box holds the other's centre (a figure cut much smaller
/// or larger than the AI's rough box), the best overlap first; everything else stays
/// unmatched. Returns the finding index per matched figure index.
Map<int, int> matchFindings(List<NormRect> figures, List<NormRect?> findings) {
  final matches = <int, int>{};
  final usedFindings = <int>{};

  void take(List<(double, int, int)> pairs) {
    pairs.sort((a, b) {
      final byScore = b.$1.compareTo(a.$1);
      if (byScore != 0) return byScore;
      final byFigure = a.$2.compareTo(b.$2);
      return byFigure != 0 ? byFigure : a.$3.compareTo(b.$3);
    });
    for (final (_, figure, finding) in pairs) {
      if (matches.containsKey(figure) || usedFindings.contains(finding)) {
        continue;
      }
      matches[figure] = finding;
      usedFindings.add(finding);
    }
  }

  final overlapping = <(double, int, int)>[];
  final centred = <(double, int, int)>[];
  for (var i = 0; i < figures.length; i++) {
    for (var j = 0; j < findings.length; j++) {
      final finding = findings[j];
      if (finding == null) continue;
      final iou = figures[i].iou(finding);
      if (iou >= findingMatchIou) {
        overlapping.add((iou, i, j));
      } else if (_holdsCentre(figures[i], finding) &&
          _holdsCentre(finding, figures[i])) {
        centred.add((iou, i, j));
      }
    }
  }
  take(overlapping);
  take(centred);
  return matches;
}

bool _holdsCentre(NormRect box, NormRect other) {
  final cx = (other.x0 + other.x1) / 2, cy = (other.y0 + other.y1) / 2;
  return cx >= box.x0 && cx <= box.x1 && cy >= box.y0 && cy <= box.y1;
}

/// [box] (in a [width] × [height] drawing's pixels) in 0..1 of the drawing.
NormRect normalizedBox(PixelBox box, int width, int height) => NormRect(
      (box.x / width).clamp(0.0, 1.0),
      (box.y / height).clamp(0.0, 1.0),
      ((box.x + box.width) / width).clamp(0.0, 1.0),
      ((box.y + box.height) / height).clamp(0.0, 1.0),
    );

/// The centre of [box].
NormPoint boxCentre(NormRect box) =>
    NormPoint((box.x0 + box.x1) / 2, (box.y0 + box.y1) / 2);

/// Merges for the cut assist (plan ai-cut-assist): cut figures that hold findings besides (or
/// instead of) their own. [figures] are the cut figures' boxes, [findings] the findings' boxes (null: no box, never
/// part of a merge), both in 0..1 of the same drawing; [holds] says whether figure `i` holds a
/// point (its mask, not just its box). Each finding goes to the smallest figure holding its
/// centre (by box area). A figure is a merge when at least [minParts] of its findings cover
/// less than [coverShare] of its box each (a finding covering more is the figure itself). Returns, per merge, the indices of all the
/// findings it holds (in [findings] order).
Map<int, List<int>> findMerges(List<NormRect> figures, List<NormRect?> findings,
    {required bool Function(int figure, NormPoint point) holds,
    required double coverShare,
    required int minParts}) {
  final byFigure = <int, List<int>>{};
  for (var j = 0; j < findings.length; j++) {
    final finding = findings[j];
    if (finding == null) continue;
    final centre = boxCentre(finding);
    int? owner;
    for (var i = 0; i < figures.length; i++) {
      if (!holds(i, centre)) continue;
      if (owner == null || figures[i].area < figures[owner].area) owner = i;
    }
    if (owner != null) byFigure.putIfAbsent(owner, () => []).add(j);
  }
  return {
    for (final MapEntry(key: i, value: held) in byFigure.entries)
      if (held
              .where((j) => _covered(figures[i], findings[j]!) < coverShare)
              .length >=
          minParts)
        i: held,
  };
}

/// The share of [figure]'s box that [finding] covers.
double _covered(NormRect figure, NormRect finding) {
  final w = (figure.x1 < finding.x1 ? figure.x1 : finding.x1) -
      (figure.x0 > finding.x0 ? figure.x0 : finding.x0);
  final h = (figure.y1 < finding.y1 ? figure.y1 : finding.y1) -
      (figure.y0 > finding.y0 ? figure.y0 : finding.y0);
  if (w <= 0 || h <= 0) return 0;
  return w * h / figure.area;
}

/// Joins for the cut assist (owner, 2026-12-17): findings the local search split into several
/// pieces. [pieces] are the cut figures' boxes, [findings] all the findings' boxes (null: no
/// box), both in 0..1 of the same drawing; only the findings in [open] join pieces; [inside]
/// gives the share of piece `i`'s pixels inside finding `j`'s grown box (0: the piece may not
/// join it). A finding joins the pieces lying at least
/// [insideShare] inside its box, if there are two or more, the box around them overlaps the
/// finding by at least [minIou] and by at least [minGain] more than the best single piece; a
/// piece that overlaps any other finding more than this one (and by [findingMatchIou] or more)
/// is that finding's and left out. Each piece joins at most one finding, the best overlap first.
/// Returns, per finding, the indices of the pieces it joins (in [pieces] order).
Map<int, List<int>> findJoins(List<NormRect> pieces, List<NormRect?> findings,
    {required Iterable<int> open,
    required double Function(int piece, int finding) inside,
    required double insideShare,
    required double minIou,
    required double minGain}) {
  final options = <(double, int, List<int>)>[];
  for (final j in open) {
    final finding = findings[j];
    if (finding == null) continue;
    final members = <int>[];
    for (var i = 0; i < pieces.length; i++) {
      if (inside(i, j) < insideShare) continue;
      final own = pieces[i].iou(finding);
      final elsewhere = [
        for (var k = 0; k < findings.length; k++)
          if (k != j && findings[k] != null) pieces[i].iou(findings[k]!)
      ];
      if (elsewhere.any((o) => o > own && o >= findingMatchIou)) continue;
      members.add(i);
    }
    if (members.length < 2) continue;
    final union = members.map((i) => pieces[i]).reduce(_around);
    final joined = union.iou(finding);
    final best = members
        .map((i) => pieces[i].iou(finding))
        .reduce((a, b) => a > b ? a : b);
    if (joined >= minIou && joined - best >= minGain) {
      options.add((joined, j, members));
    }
  }
  options.sort((a, b) {
    final byIou = b.$1.compareTo(a.$1);
    return byIou != 0 ? byIou : a.$2.compareTo(b.$2);
  });
  final used = <int>{};
  final joins = <int, List<int>>{};
  for (final (_, j, members) in options) {
    if (members.any(used.contains)) continue;
    used.addAll(members);
    joins[j] = members;
  }
  return joins;
}

/// The box around [a] and [b].
NormRect _around(NormRect a, NormRect b) => NormRect(
    a.x0 < b.x0 ? a.x0 : b.x0,
    a.y0 < b.y0 ? a.y0 : b.y0,
    a.x1 > b.x1 ? a.x1 : b.x1,
    a.y1 > b.y1 ? a.y1 : b.y1);
