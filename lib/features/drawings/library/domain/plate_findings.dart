// SPDX-License-Identifier: AGPL-3.0-or-later

// The plate rule in one file (ADR-0015; review "Lights & stage" H4): which cut-outs a
// background plate painted out, and so which of the AI scan's findings it still shows. The
// drawn lights (`plateLights`) and the drawn clouds (`plateClouds`) both read it, per plate.

import 'background_plates.dart';
import 'description_vocabulary.dart';
import 'drawing_analysis.dart';
import 'figure.dart';
import 'finding_match.dart';

/// The boxes (0..1 of the drawing) of the cut-outs [recipe] painted out: every one of
/// [cutOuts] for the automatic plate, only those in `removed` for a chosen plate (ids not among
/// [cutOuts] are left out). [cutOuts] are the drawing's figures without its plates; the drawing
/// is [widthPx] × [heightPx]. In [cutOuts]' order.
///
/// A chosen plate is a snapshot (ADR-0015) and keeps no boxes of its own, so its cut-outs are
/// read as they are now: one deleted or put back since ("Not a figure") is no longer painted
/// out here though the plate still shows its patch, and a re-cut one counts with its new box
/// (code review of plan review-fixes-lights-stage; ADR-0034's repaint of such plates closes the
/// first case, a follow-up in `TASKS.md`).
List<NormRect> paintedOut(PlateRecipe recipe, Iterable<Figure> cutOuts,
        {required int widthPx, required int heightPx}) =>
    [
      for (final f in cutOuts)
        if (switch (recipe) {
          AllCutOutsRemoved() => true,
          ChosenRemoved(:final removed) => removed.contains(f.id),
        })
          normalizedBox(f.box, widthPx, heightPx),
    ];

/// The indexes of [analysis]'s findings with a box that no figure cut from the drawing took
/// away ([figures]: the cut-outs' boxes in 0..1): not matched to one by the scan's own matching
/// ([matchFindings]) and not lying with [heldShare] of its box inside one. The rule of
/// `plateLights` and `plateClouds` (plan drawn-clouds). In the findings' order.
List<int> findingsOnPlate(DrawingAnalysis analysis, List<NormRect> figures) {
  final cut = matchFindings(figures, [
    for (final f in analysis.figures) f.box,
  ]).values.toSet();
  return [
    for (final (i, f) in analysis.figures.indexed)
      if (f.box case final box?
          when !cut.contains(i) &&
              !figures.any((figure) => _share(box, figure) >= heldShare))
        i,
  ];
}

/// From this share of a light's box inside a cut figure's box on, the light went with it.
const heldShare = 0.8;

/// The share of [box]'s area that lies inside [other].
double _share(NormRect box, NormRect other) {
  final w = (box.x1 < other.x1 ? box.x1 : other.x1) -
      (box.x0 > other.x0 ? box.x0 : other.x0);
  final h = (box.y1 < other.y1 ? box.y1 : other.y1) -
      (box.y0 > other.y0 ? box.y0 : other.y0);
  if (w <= 0 || h <= 0) return 0;
  return w * h / ((box.x1 - box.x0) * (box.y1 - box.y0));
}
