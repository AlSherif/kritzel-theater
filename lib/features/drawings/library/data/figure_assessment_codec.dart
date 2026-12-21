// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/drawing_analysis.dart';
import '../domain/ids.dart';
import '../domain/metadata.dart' show UnknownFields;
import '../domain/stored_analysis.dart';
import 'analysis_codec.dart'
    show
        appliedFigureFromJson,
        appliedFigureToJson,
        findingFromJson,
        findingToJson,
        isNewerRecordJson;
import 'drawings_database.dart';
import 'metadata_codec.dart'
    show decodeFigureDescription, encodeFigureDescription;

// The JSON of a figure's assessment record (`figure_assessments`, schema v12; plan
// ask-the-ai-again): the parsed answer with its extras (`result_json`: the record's fields and
// the finding's side by side) and what applying it changed (`applied_json`: the figure's
// changes as the scan record stores them, `appliedFigureToJson`). A value that can't be read is
// a [FormatException] and the record then reads as absent. Texts are stored as the AI wrote
// them: nothing is cut or dropped (owner, 2026-12-15). Never image data, never the prompt.
//
// Robustness (ADR-0026, rule 2): a field this version doesn't know is kept beside the typed
// record ([StoredAssessment.unknown], [StoredAssessment.appliedUnknown]) and written back
// unchanged; a record of a newer version is read as far as it is understood and never
// rewritten ([isNewerAssessmentRecord]); only a broken value (a wrong type) is rejected.

/// The version of the record's JSON. Raise it with a migration in [storedAssessmentFromRow].
const assessmentRecordVersion = 1;

const _recordKeys = {
  'version',
  'formatVersion',
  'model',
  'costUsd',
  'language'
};

/// The keys `findingToJson` writes.
const _findingKeys = {
  'box',
  'name',
  'role',
  'makesSounds',
  'orientation',
  'sizeClass',
  'what',
  'summary',
  'tags',
  'colours',
  'sameAs',
  'extras',
};

const _appliedKeys = {'version', 'figure', 'finding', 'fields', 'description'};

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

/// The record's version; a newer one is read as far as it is understood (ADR-0026).
void _checkVersion(Map<String, Object?> o) {
  final version = o['version'];
  if (version is! int || version < 1) {
    throw FormatException('Assessment record version $version');
  }
}

/// [assessment] as the record's `result_json`: everything the parser kept, extras included,
/// and [unknown] fields of a record read before written back unchanged.
String encodeAssessment(FigureAssessment assessment,
        {UnknownFields unknown = const {}}) =>
    jsonEncode({
      ...unknown,
      'version': assessmentRecordVersion,
      'formatVersion': assessment.formatVersion,
      'model': assessment.model,
      'costUsd': assessment.costUsd,
      'language': assessment.language,
      ...findingToJson(assessment.finding),
    });

({FigureAssessment assessment, UnknownFields unknown}) _decodeResult(
    String json) {
  final o = _map(jsonDecode(json), 'assessment record');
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
    assessment: FigureAssessment(
      formatVersion: formatVersion,
      model: model,
      costUsd: (cost as num?)?.toDouble(),
      language: language,
      finding: findingFromJson(o),
    ),
    unknown: _unknown(o, {..._recordKeys, ..._findingKeys}),
  );
}

/// What the apply changed ([applied]) as the record's `applied_json`, with [unknown] fields of
/// a record read before written back unchanged.
String encodeAssessmentApplied(AppliedFigure applied,
        {UnknownFields unknown = const {}}) =>
    jsonEncode({
      ...unknown,
      'version': assessmentRecordVersion,
      ...appliedFigureToJson(applied,
          description: (d) => d == null ? null : encodeFigureDescription(d)),
    });

({AppliedFigure applied, UnknownFields unknown}) _decodeApplied(String json) {
  final o = _map(jsonDecode(json), 'assessment applied');
  _checkVersion(o);
  return (
    applied: appliedFigureFromJson(o, description: decodeFigureDescription),
    unknown: _unknown(o, _appliedKeys),
  );
}

FigureAssessmentsCompanion storedAssessmentToRow(
        FigureId figure, StoredAssessment stored) =>
    FigureAssessmentsCompanion.insert(
      figureId: figure.value,
      assessedAt: stored.assessedAt,
      model: stored.assessment.model,
      formatVersion: stored.assessment.formatVersion,
      language: stored.assessment.language,
      resultJson: encodeAssessment(stored.assessment, unknown: stored.unknown),
      appliedJson: encodeAssessmentApplied(stored.applied,
          unknown: stored.appliedUnknown),
    );

/// The record of [row], or null if it can't be read (a broken value, or the changes of another
/// figure): such a record reads as none and stays stored as it is until the figure is assessed
/// again. A record of a newer version reads as far as it is understood
/// ([isNewerAssessmentRecord] keeps it from being replaced).
StoredAssessment? storedAssessmentFromRow(FigureAssessmentRow row) {
  try {
    final result = _decodeResult(row.resultJson);
    final applied = _decodeApplied(row.appliedJson);
    if (applied.applied.figure.value != row.figureId) {
      throw const FormatException('applied: another figure');
    }
    return StoredAssessment(
      assessment: result.assessment,
      assessedAt: row.assessedAt,
      applied: applied.applied,
      unknown: result.unknown,
      appliedUnknown: applied.unknown,
    );
  } on FormatException {
    return null;
  }
}

/// Whether [row] was written by a newer version of the app (a record version above
/// [assessmentRecordVersion] in either JSON): such a record is never overwritten (architecture
/// review A8). A broken value is not newer: asking again replaces it.
bool isNewerAssessmentRecord(FigureAssessmentRow row) =>
    isNewerRecordJson(row.resultJson, assessmentRecordVersion) ||
    isNewerRecordJson(row.appliedJson, assessmentRecordVersion);
