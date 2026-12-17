// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/drawing_analysis.dart';
import '../domain/ids.dart';
import '../domain/stored_analysis.dart';
import 'analysis_codec.dart' show isNewerRecordJson, partFromJson, partToJson;
import 'drawings_database.dart';

// The JSON of a figure's parts record (`figure_part_analyses`, schema v10; plan figure-parts):
// the parsed answer with its extras (`result_json`) and the parts before it (`before_json`), each
// part as the description section stores it (`partToJson`). A value that can't be read is a
// [FormatException] and the record then reads as absent. Texts are stored as the AI wrote them:
// nothing is cut or dropped (owner, 2026-12-15). Never image data, never the prompt.

/// The version of the record's JSON. Raise it with a migration in [storedPartsFromRow].
const partsRecordVersion = 1;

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

void _checkVersion(Map<String, Object?> o) {
  final version = o['version'];
  if (version is! int || version < 1) {
    throw FormatException('Parts record version $version');
  }
  if (version > partsRecordVersion) {
    throw FormatException(
        'Parts record version $version is newer than $partsRecordVersion');
  }
}

/// [parts] as the record's `result_json`: everything the parser kept, extras included.
String encodeFigureParts(FigureParts parts) => jsonEncode({
      'version': partsRecordVersion,
      'formatVersion': parts.formatVersion,
      'model': parts.model,
      'costUsd': parts.costUsd,
      'language': parts.language,
      'parts': [for (final p in parts.parts) partToJson(p)],
      'extras': parts.extras,
    });

FigureParts decodeFigureParts(String json) {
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
  return FigureParts(
    formatVersion: formatVersion,
    model: model,
    costUsd: (cost as num?)?.toDouble(),
    language: language,
    parts: [for (final p in _list(o['parts'], 'parts')) partFromJson(p)],
    extras: o['extras'] == null ? const {} : _map(o['extras'], 'extras'),
  );
}

/// The parts before a run, as the record's `before_json`.
String encodePartsBefore(List<PartFinding> before) => jsonEncode({
      'version': partsRecordVersion,
      'parts': [for (final p in before) partToJson(p)],
    });

List<PartFinding> decodePartsBefore(String json) {
  final o = _map(jsonDecode(json), 'parts before');
  _checkVersion(o);
  return [for (final p in _list(o['parts'], 'parts')) partFromJson(p)];
}

FigurePartAnalysesCompanion storedPartsToRow(
        FigureId figure, StoredParts stored) =>
    FigurePartAnalysesCompanion.insert(
      figureId: figure.value,
      analysedAt: stored.analysedAt,
      model: stored.result.model,
      formatVersion: stored.result.formatVersion,
      language: stored.result.language,
      resultJson: encodeFigureParts(stored.result),
      beforeJson: encodePartsBefore(stored.before),
    );

/// The record of [row], or null if it can't be read (a newer version, a broken value): such a
/// record reads as none and stays stored as it is until the figure's parts are asked for again.
StoredParts? storedPartsFromRow(FigurePartAnalysisRow row) {
  try {
    return StoredParts(
      result: decodeFigureParts(row.resultJson),
      analysedAt: row.analysedAt,
      before: decodePartsBefore(row.beforeJson),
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
