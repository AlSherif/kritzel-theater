// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show SkyKind, SkyTags;

import 'description_vocabulary.dart';
import 'drawing_analysis.dart';
import 'plate_findings.dart' show findingsOnPlate;

/// A drawn cloud the AI scan found that a background plate still shows (plan drawn-clouds):
/// its [box] in the drawing (0..1) and the [finding]'s index in the scan record. A finding is a
/// cloud when its kind words name one (`resources`' one reading, [SkyTags]). The stage darkens it
/// in place in rain and storm; the record stays the drawings' (ADR-0004).
final class DrawingCloud {
  DrawingCloud({required this.box, required this.finding});

  final NormRect box;
  final int finding;

  @override
  bool operator ==(Object other) =>
      other is DrawingCloud && other.box == box && other.finding == finding;

  @override
  int get hashCode => Object.hash(box, finding);

  @override
  String toString() => 'DrawingCloud(at $box, finding $finding)';
}

/// The drawn clouds of [analysis] that stay on a plate from which the figures with the boxes
/// [figures] (0..1) were painted out: the findings whose kind words name a cloud and which no
/// such figure took away (the light sources' rule, [findingsOnPlate]). In the findings' order.
List<DrawingCloud> plateClouds(
        DrawingAnalysis analysis, List<NormRect> figures) =>
    [
      for (final i in findingsOnPlate(analysis, figures))
        if (analysis.figures[i] case final f
            when SkyTags.of(f.tags) == SkyKind.cloud)
          DrawingCloud(box: f.box!, finding: i),
    ];
