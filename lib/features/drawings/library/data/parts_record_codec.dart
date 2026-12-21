// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/description_vocabulary.dart' show NormRect;
import '../domain/drawing_analysis.dart';
import '../domain/ids.dart';
import '../domain/metadata.dart' show UnknownFields;
import '../domain/stored_analysis.dart';
import 'analysis_codec.dart'
    show isNewerRecordJson, partFromJson, partToJson, rectFromJson, rectToJson;
import 'drawings_database.dart';

// The JSON of a figure's parts record (`figure_part_analyses`, schema v10; plan figure-parts):
// the parsed answer with its extras (`result_json`) and the parts before it (`before_json`), each
// part as the description section stores it (`partToJson`). A value that can't be read is a
// [FormatException] and the record then reads as absent. Texts are stored as the AI wrote them:
// nothing is cut or dropped (owner, 2026-12-15). Never image data, never the prompt.
//
// Robustness (ADR-0026, rule 2): a field this version doesn't know is kept beside the typed
// record ([StoredParts.unknown], [StoredParts.beforeUnknown]) and written back unchanged; a
// record of a newer version is read as far as it is understood and never rewritten
// ([isNewerPartsRecord]); only a broken value (a wrong type, a box outside 0..1) is rejected.

/// The version of the record's JSON. Raise it with a migration in [storedPartsFromRow].
/// Version 2 (plan mouths): the answer's `mouth` and the mouth before it, unknown fields kept.
/// A version 1 record reads with no mouth.
const partsRecordVersion = 2;

const _resultKeys = {
  'version',
  'formatVersion',
  'model',
  'costUsd',
  'language',
  'parts',
  'mouth',
  'extras',
};

const _beforeKeys = {'version', 'parts', 'mouth'};

UnknownFields _unknown(Map<String, Object?> o, Set<String> known) => {
      for (final MapEntry(:key, :value) in o.entries)
        if (!known.contains(key)) key: value,
    };

Map<String, Object?> _map(Object? json, String what) {
  if (json is! Map<String, Object?>) {
    throw FormatException('$what: not an object');
  }
  return json;
}

List<Object?> _list(Object? json, String what) {
  if (json is! List) throw FormatException('$what: not a list');
  return json;
}

/// The record's version; a newer one is read as far as it is understood (ADR-0026).
int _checkVersion(Map<String, Object?> o) {
  final version = o['version'];
  if (version is! int || version < 1) {
    throw FormatException('Parts record version $version');
  }
  return version;
}

/// [parts] as the record's `result_json`: everything the parser kept, extras and the mouth
/// included, and [unknown] fields of a record read before written back unchanged.
String encodeFigureParts(FigureParts parts,
        {UnknownFields unknown = const {}}) =>
    jsonEncode({
      ...unknown,
      'version': partsRecordVersion,
      'formatVersion': parts.formatVersion,
      'model': parts.model,
      'costUsd': parts.costUsd,
      'language': parts.language,
      'parts': [for (final p in parts.parts) partToJson(p)],
      'mouth': rectToJson(parts.mouth),
      'extras': parts.extras,
    });

/// The answer stored as [json] (a version 1 record has no mouth).
FigureParts decodeFigureParts(String json) => _decodeResult(json).parts;

({FigureParts parts, UnknownFields unknown}) _decodeResult(String json) {
  final o = _map(jsonDecode(json), 'parts record');
  _checkVersion(o);
  final formatVersion = o['formatVersion'];
  final model = o['model'], language = o['language'], cost = o['costUsd'];
  if (formatVersion is! int) {
    throw const FormatException('formatVersion: missing');
  }
  if (model is! String || language is! String) {
    throw const FormatException('model or language: missing');
  }
  if (cost != null && cost is! num) {
    throw const FormatException('costUsd: not a number');
  }
  return (
    parts: FigureParts(
      formatVersion: formatVersion,
      model: model,
      costUsd: (cost as num?)?.toDouble(),
      language: language,
      parts: [for (final p in _list(o['parts'], 'parts')) partFromJson(p)],
      mouth: rectFromJson(o['mouth']),
      extras: o['extras'] == null ? const {} : _map(o['extras'], 'extras'),
    ),
    unknown: _unknown(o, _resultKeys),
  );
}

/// The parts and the mouth before a run, as the record's `before_json`, with [unknown] fields
/// of a record read before written back unchanged.
String encodePartsBefore(List<PartFinding> before,
        {NormRect? mouth, UnknownFields unknown = const {}}) =>
    jsonEncode({
      ...unknown,
      'version': partsRecordVersion,
      'parts': [for (final p in before) partToJson(p)],
      'mouth': rectToJson(mouth),
    });

/// The parts and the mouth stored as `before_json` (a version 1 record has no mouth).
PartsValue decodePartsBefore(String json) {
  final (:parts, :mouth, unknown: _) = _decodeBefore(json);
  return (parts: parts, mouth: mouth);
}

({List<PartFinding> parts, NormRect? mouth, UnknownFields unknown})
    _decodeBefore(String json) {
  final o = _map(jsonDecode(json), 'parts before');
  _checkVersion(o);
  return (
    parts: [for (final p in _list(o['parts'], 'parts')) partFromJson(p)],
    mouth: rectFromJson(o['mouth']),
    unknown: _unknown(o, _beforeKeys),
  );
}

FigurePartAnalysesCompanion storedPartsToRow(
        FigureId figure, StoredParts stored) =>
    FigurePartAnalysesCompanion.insert(
      figureId: figure.value,
      analysedAt: stored.analysedAt,
      model: stored.result.model,
      formatVersion: stored.result.formatVersion,
      language: stored.result.language,
      resultJson: encodeFigureParts(stored.result, unknown: stored.unknown),
      beforeJson: encodePartsBefore(stored.before,
          mouth: stored.beforeMouth, unknown: stored.beforeUnknown),
    );

/// The record of [row], or null if it can't be read (a broken value): such a record reads as
/// none and stays stored as it is until the figure's parts are asked for again. A record of a
/// newer version reads as far as it is understood ([isNewerPartsRecord] keeps it from being
/// replaced).
StoredParts? storedPartsFromRow(FigurePartAnalysisRow row) {
  try {
    final result = _decodeResult(row.resultJson);
    final before = _decodeBefore(row.beforeJson);
    return StoredParts(
      result: result.parts,
      analysedAt: row.analysedAt,
      before: before.parts,
      beforeMouth: before.mouth,
      unknown: result.unknown,
      beforeUnknown: before.unknown,
    );
  } on FormatException {
    return null;
  }
}

/// Whether [row] was written by a newer version of the app (a record version above
/// [partsRecordVersion] in either JSON): such a record is never overwritten (architecture
/// review A8). A broken value is not newer: asking for the parts again replaces it.
bool isNewerPartsRecord(FigurePartAnalysisRow row) =>
    isNewerRecordJson(row.resultJson, partsRecordVersion) ||
    isNewerRecordJson(row.beforeJson, partsRecordVersion);
