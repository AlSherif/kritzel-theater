// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../../library/library.dart';
import '../../domain/drawing_analyzer.dart';
import 'answer_reading.dart';
import 'parts_response.dart';

/// Reads a per-drawing parts answer ([json], already checked by the gateway; plan mouths,
/// Decision 10) into one [FigureParts] per actor of [actors], in order (null for an actor the
/// answer left out). Each entry is read as a per-figure answer ([parseParts]: nothing cut or
/// dropped, boxes clamped, links checked); its boxes, points and mouth, written as fractions
/// of the whole picture, are then mapped into the actor's own image (its [PartsActor.box]), so
/// they are stored exactly like a per-figure answer. A value that lay outside the actor's box
/// is clamped to it, the picture's value kept in the part's (or, for the mouth, the figure's)
/// extras under its key. Entries with a figure number that isn't listed (or repeats), entries
/// that aren't objects or have no `parts` list, and the answer's other fields are kept in every
/// answered figure's extras under `drawingAnswer`. The cost is shared evenly by the answered
/// figures. Throws [AnalysisInvalidOutput] when the answer has no `figures` list.
List<FigureParts?> parseDrawingParts(
  Map<String, Object?> json, {
  required String model,
  double? costUsd,
  required String language,
  required List<PartsActor> actors,
  BoxConvention? convention,
}) {
  final answer = json['figures'];
  if (answer is! List) throw const AnalysisInvalidOutput();
  final boxes = convention ?? boxConventionOf(model);
  final entries = <int, Map<String, Object?>>{};
  final unmatched = <Object?>[];
  for (final entry in answer) {
    final number = entry is Map ? entry['figure'] : null;
    final index = number is num && number == number.roundToDouble()
        ? number.toInt() - 1
        : -1;
    if (entry is! Map ||
        entry['parts'] is! List ||
        index < 0 ||
        index >= actors.length ||
        entries.containsKey(index)) {
      unmatched.add(entry);
      continue;
    }
    entries[index] = {
      for (final MapEntry(:key, :value) in entry.entries)
        if (key != 'figure') '$key': value,
    };
  }
  final others = {
    for (final MapEntry(:key, :value) in json.entries)
      if (key != 'figures') key: value,
    if (unmatched.isNotEmpty) 'figures': unmatched,
  };
  final share =
      costUsd == null || entries.isEmpty ? null : costUsd / entries.length;
  return [
    for (var i = 0; i < actors.length; i++)
      if (entries[i] case final entry?)
        _inFigure(
            parseParts(entry,
                model: model,
                costUsd: share,
                language: language,
                convention: boxes,
                // The smallest box is measured in the figure, not in the whole picture.
                minBoxSide: AnalysisLimits.minBoxSide *
                    math.min(actors[i].box.width, actors[i].box.height)),
            actors[i].box,
            others)
      else
        null,
  ];
}

/// [parts] (in fractions of the picture) in fractions of the actor's [box].
FigureParts _inFigure(FigureParts parts, NormRect box, AnswerExtras others) {
  final mouthExtras = <String, Object?>{};
  final mouth = _rect(parts.mouth, box, 'mouth', mouthExtras);
  return FigureParts(
    formatVersion: parts.formatVersion,
    model: parts.model,
    costUsd: parts.costUsd,
    language: parts.language,
    parts: [
      for (final part in parts.parts) _part(part, box),
    ],
    mouth: mouth,
    extras: {
      ...mouthExtras,
      ...parts.extras,
      if (others.isNotEmpty) 'drawingAnswer': others,
    },
  );
}

PartFinding _part(PartFinding part, NormRect box) {
  final extras = <String, Object?>{};
  final mapped = _rect(part.box, box, 'box', extras);
  final attach = _point(part.attach, box, extras);
  return PartFinding(
    label: part.label,
    summary: part.summary,
    box: mapped,
    attach: attach,
    attachedTo: part.attachedTo,
    link: part.link,
    // The value as written (in the parser's extras) wins over the mapped picture value.
    extras: {...extras, ...part.extras},
  );
}

/// [rect] mapped into [box]; clamped to it, with the picture's value kept under [key].
NormRect? _rect(NormRect? rect, NormRect box, String key, AnswerExtras keep) {
  if (rect == null) return null;
  final x0 = (rect.x0 - box.x0) / box.width,
      x1 = (rect.x1 - box.x0) / box.width,
      y0 = (rect.y0 - box.y0) / box.height,
      y1 = (rect.y1 - box.y0) / box.height;
  final mapped = NormRect.sanitized(x0, y0, x1, y1);
  if (mapped == null ||
      (mapped.x0 - x0).abs() > 1e-9 ||
      (mapped.y0 - y0).abs() > 1e-9 ||
      (mapped.x1 - x1).abs() > 1e-9 ||
      (mapped.y1 - y1).abs() > 1e-9) {
    keep[key] = rect.toList();
  }
  return mapped;
}

NormPoint? _point(NormPoint? point, NormRect box, AnswerExtras keep) {
  if (point == null) return null;
  final x = (point.x - box.x0) / box.width, y = (point.y - box.y0) / box.height;
  final mapped = NormPoint.sanitized(x, y);
  if (mapped == null ||
      (mapped.x - x).abs() > 1e-9 ||
      (mapped.y - y).abs() > 1e-9) {
    keep['attach'] = point.toList();
  }
  return mapped;
}
