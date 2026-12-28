// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags;

import 'description_vocabulary.dart';
import 'drawing_analysis.dart';
import 'finding_match.dart';

/// A light source the AI scan found that a drawing's background plate still shows (plan
/// glow-tags, Decision 6): its [box] in the drawing (0..1), its [light] words (`resources`'
/// one reading, [LightTags]: what [kind] of light it is, its first light word as stored, and
/// its [glow] words) and the [finding]'s index in the scan record. The stage lights it on the
/// flat image (plan 5); the record stays the drawings' (ADR-0004).
final class DrawingLight {
  DrawingLight({required this.box, required this.light, required this.finding});

  final NormRect box;
  final LightTags light;
  final int finding;

  /// What kind of light it is ([LightTags.kind]).
  String get kind => light.kind;

  /// Its glow words ([LightTags.glow]).
  List<String> get glow => light.glow;

  /// Whether it glows only when the story says so.
  bool get optional => light.optional;

  @override
  bool operator ==(Object other) =>
      other is DrawingLight &&
      other.box == box &&
      other.light == light &&
      other.finding == finding;

  @override
  int get hashCode => Object.hash(box, light, finding);

  @override
  String toString() => 'DrawingLight($kind $glow at $box, finding $finding)';
}

/// The light sources of [analysis] that stay on the drawing's plate: the findings with a light
/// word and a box that no figure cut from the drawing took away ([figures] are the cut-outs'
/// boxes in 0..1, background plates left out). A finding counts as cut when the scan's own
/// matching ([matchFindings]) gives it a figure, or when at least [heldShare] of its box lies
/// inside one cut figure's box: a light cut out as part of a bigger figure (a lantern joined to
/// the child holding it by the cut assist, a window of a cut house) left the plate with it (code
/// review). The automatic plate paints every cut-out away (ADR-0015), so a light cut as a figure
/// leaves the plate, and one the family put back into the background or deleted is on it
/// again. In the findings' order.
List<DrawingLight> plateLights(
        DrawingAnalysis analysis, List<NormRect> figures) =>
    [
      for (final i in findingsOnPlate(analysis, figures))
        if (analysis.figures[i] case final f
            when LightTags.fromWords(f.lightWords, f.glowWords) != null)
          DrawingLight(
              box: f.box!,
              light: LightTags.fromWords(f.lightWords, f.glowWords)!,
              finding: i),
    ];

/// The indexes of [analysis]'s findings with a box that no figure cut from the drawing took
/// away ([figures]: the cut-outs' boxes in 0..1): not matched to one by the scan's own matching
/// ([matchFindings]) and not lying with [heldShare] of its box inside one. The rule of
/// [plateLights], shared by the drawn clouds (plan drawn-clouds). In the findings' order.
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
