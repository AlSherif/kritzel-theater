// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../../library/library.dart';
import '../../domain/drawing_analyzer.dart';
import 'answer_reading.dart';
import 'parts_request.dart';

/// Reads a parts answer ([json], already checked by the gateway) into [FigureParts]. Nothing is
/// cut or dropped (owner, 2026-12-15): every part is kept, also beyond the 8 asked for and
/// without a usable box or label; boxes and attach points are clamped to 0..1 (corners swapped
/// when inverted), with the values as written kept in the part's extras when they changed.
/// `attachedTo` refers to the answer's list (-1: the body) (re-indexed when entries that weren't objects are set
/// aside in the extras); it becomes null when it points at a missing entry, at the part itself,
/// or closes a cycle (each part in list order whose chain leads back to it is attached to the
/// body instead), and the value as written is kept in the part's extras. The `mouth` box (parts
/// format 2, plan mouths) is read like a part's box: `[]` (or no field) is no mouth; a box that
/// had to be clamped keeps the value as written in the answer's extras, and one that can't be
/// used is kept there too (never dropped). Throws [AnalysisInvalidOutput] when the answer has
/// no `parts` list. [convention] defaults to the model's ([boxConventionOf]).
FigureParts parseParts(
  Map<String, Object?> json, {
  required String model,
  double? costUsd,
  required String language,
  BoxConvention? convention,
  double minBoxSide = AnalysisLimits.minBoxSide,
}) {
  final answer = json['parts'];
  if (answer is! List) throw const AnalysisInvalidOutput();
  final boxes = convention ?? boxConventionOf(model);
  final top = FieldReader(json, boxes, minBoxSide: minBoxSide)
    ..markRead('parts');
  final mouth = readMouth(top);
  final notObjects = [
    for (final part in answer)
      if (part is! Map) part
  ];
  if (notObjects.isNotEmpty) top.addExtra('parts', notObjects);

  final readers = <FieldReader>[];
  final newIndex = <int, int>{};
  for (final (index, part) in answer.indexed) {
    if (part is! Map) continue;
    newIndex[index] = readers.length;
    readers.add(FieldReader(part, boxes, minBoxSide: minBoxSide));
  }

  final parents = <int?>[
    for (final (i, read) in readers.indexed)
      if (read.integer('attachedTo') case final to? when to != -1)
        newIndex[to] == i ? null : newIndex[to]
      else
        null,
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
      for (final (i, read) in readers.indexed) _part(read, parents[i]),
    ],
    mouth: mouth,
    extras: top.extras,
  );
}

/// The mouth box of [read]'s `mouth` field: null for `[]` or no field (no mouth drawn); a box
/// that can't be used is kept in the extras ([FieldReader.box]).
NormRect? readMouth(FieldReader read, [String key = 'mouth']) {
  if (read.source[key] case final List<Object?> value when value.isEmpty) {
    read.markRead(key);
    return null;
  }
  return read.box(key);
}

PartFinding _part(FieldReader read, int? parent) {
  final raw = read.source['attachedTo'];
  if (raw != null && raw != -1 && parent == null) read.keep('attachedTo');
  return PartFinding(
    label: read.text('label'),
    summary: read.text('summary'),
    box: read.box('box'),
    attach: read.point('attach'),
    attachedTo: parent,
    link: read.choice('link', PartLink.values),
    extras: read.extras,
  );
}
