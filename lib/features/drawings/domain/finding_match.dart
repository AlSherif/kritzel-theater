// SPDX-License-Identifier: AGPL-3.0-or-later

import 'drawing_analysis.dart';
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
