// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../domain/drawing_analysis.dart';
import 'answer_reading.dart';
import 'parts_request.dart';

/// Reads a parts answer ([json], already checked by the gateway) into [FigureParts]. Boxes and
/// attach points are clamped to 0..1 (corners swapped when inverted); a part without a usable box
/// or label is dropped; at most [AnalysisLimits.maxParts] are kept. `attachedTo` refers to the
/// answer's list and is re-indexed to the kept parts; it becomes null when it points at a dropped
/// or missing part, at the part itself, or closes a cycle (each part in list order whose chain
/// leads back to it is attached to the body instead). Throws [AnalysisInvalidOutput] when the
/// answer has no `parts` list. [convention] defaults to the model's ([boxConventionOf]).
FigureParts parseParts(
  Map<String, Object?> json, {
  required String model,
  double? costUsd,
  required String language,
  BoxConvention? convention,
}) {
  final answer = json['parts'];
  if (answer is! List) throw const AnalysisInvalidOutput();
  final boxes = convention ?? boxConventionOf(model);

  // The usable parts with their place in the answer.
  final kept = <({int index, Map<Object?, Object?> part, NormRect box})>[];
  for (final (index, part) in answer.indexed) {
    if (kept.length == AnalysisLimits.maxParts) break;
    if (part is! Map) continue;
    final box = readBox(part['box'], boxes);
    final label = readText(part['label'], AnalysisLimits.maxPartLabelLength);
    if (box == null || label == null) continue;
    kept.add((index: index, part: part, box: box));
  }
  final newIndex = {for (final (i, k) in kept.indexed) k.index: i};

  final parents = <int?>[
    for (final (i, k) in kept.indexed)
      switch (k.part['attachedTo']) {
        final num to
            when to == to.roundToDouble() && newIndex[to.toInt()] != i =>
          newIndex[to.toInt()],
        _ => null,
      },
  ];
  for (var i = 0; i < parents.length; i++) {
    final seen = {i};
    for (var p = parents[i]; p != null; p = parents[p]) {
      if (!seen.add(p)) {
        if (p == i) parents[i] = null;
        break;
      }
    }
  }

  return FigureParts(
    formatVersion: partsFormatVersion,
    model: model,
    costUsd: costUsd,
    language: language,
    parts: [
      for (final (i, k) in kept.indexed)
        PartFinding(
          label: readText(k.part['label'], AnalysisLimits.maxPartLabelLength)!,
          summary:
              readText(k.part['summary'], AnalysisLimits.maxPartSummaryLength),
          box: k.box,
          attach: readPoint(k.part['attach'], boxes),
          attachedTo: parents[i],
          link: readEnum(k.part['link'], PartLink.values),
        ),
    ],
  );
}
