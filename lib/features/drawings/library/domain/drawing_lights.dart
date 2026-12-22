// SPDX-License-Identifier: AGPL-3.0-or-later

import 'description_vocabulary.dart';
import 'drawing_analysis.dart';
import 'finding_match.dart';

/// A light source the AI scan found that a drawing's background plate still shows (plan
/// glow-tags, Decision 6): its [box] in the drawing (0..1), what [kind] of light it is (its
/// first light word, as stored: `sun`, `lamp`, … or a word outside the list), its [glow] words
/// (`optional`, a colour hint) and the [finding]'s index in the scan record. The stage lights it
/// on the flat image (plan 5); the record stays the drawings' (ADR-0004).
final class DrawingLight {
  DrawingLight(
      {required this.box,
      required this.kind,
      List<String> glow = const [],
      required this.finding})
      : glow = List.unmodifiable(glow);

  final NormRect box;
  final String kind;
  final List<String> glow;
  final int finding;

  /// Whether it glows only when the story says so.
  bool get optional => glow.contains('optional');

  @override
  bool operator ==(Object other) =>
      other is DrawingLight &&
      other.box == box &&
      other.kind == kind &&
      other.finding == finding &&
      other.glow.join('\n') == glow.join('\n');

  @override
  int get hashCode => Object.hash(box, kind, finding, Object.hashAll(glow));

  @override
  String toString() => 'DrawingLight($kind $glow at $box, finding $finding)';
}

/// The light sources of [analysis] that stay on the drawing's plate: the findings with a light
/// word and a box that no figure cut from the drawing matches ([matchFindings], the scan's own
/// matching; [figures] are the cut-outs' boxes in 0..1, background plates left out). The
/// automatic plate paints every cut-out away (ADR-0015), so a light cut as a figure leaves the
/// plate, and one the family put back into the background or deleted is on it again. In the
/// findings' order.
List<DrawingLight> plateLights(
    DrawingAnalysis analysis, List<NormRect> figures) {
  final cut = matchFindings(figures, [
    for (final f in analysis.figures) f.box,
  ]).values.toSet();
  return [
    for (final (i, f) in analysis.figures.indexed)
      if (f.box case final box?
          when f.lightWords.isNotEmpty && !cut.contains(i))
        DrawingLight(
            box: box, kind: f.lightWords.first, glow: f.glowWords, finding: i),
  ];
}
