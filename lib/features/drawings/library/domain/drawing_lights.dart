// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags;

import 'description_vocabulary.dart';
import 'drawing_analysis.dart';
import 'plate_findings.dart' show findingsOnPlate;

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

/// The light sources of [analysis] that stay on a plate from which the figures with the boxes
/// [figures] (0..1) were painted out (`paintedOut`: every cut-out for the automatic plate, a
/// chosen plate's own): the findings with a light word and a box that no such figure took away
/// (`findingsOnPlate`). A finding counts as cut when the scan's own
/// matching (`matchFindings`) gives it a figure, or when at least `heldShare` of its box lies
/// inside one cut figure's box: a light cut out as part of a bigger figure (a lantern joined to
/// the child holding it by the cut assist, a window of a cut house) left the plate with it (code
/// review). The automatic plate paints every cut-out away (ADR-0015), so a light cut as a figure
/// leaves it, and one the family put back into the background or deleted is on it again; a
/// chosen plate that kept a cut-out light painted shows it (review "Lights & stage" H4). In the
/// findings' order.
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
