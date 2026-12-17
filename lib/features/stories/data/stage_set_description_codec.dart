// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/stage_set_analysis.dart';

/// The JSON of `stage_set_descriptions` (schema 2, plan stage-set-drafts): the description's
/// `summary` and `tags`, and the last `analysis` as the AI answered it (extras included, nothing
/// cut). Version [descriptionFormatVersion]; a row of another version reads as none.

/// The version of `description_json`.
const descriptionFormatVersion = 1;

/// [description] and [analysis] as `description_json` (the family's marks are a column of their
/// own).
String encodeStageSetDescription(
        StageSetDescription description, StageSetAnalysis? analysis) =>
    jsonEncode({
      'summary': description.summary,
      'tags': description.tags,
      'analysis': analysis == null ? null : _analysis(analysis),
    });

Map<String, Object?> _analysis(StageSetAnalysis a) => {
      'summary': a.summary,
      'tags': a.tags,
      'title': a.title,
      'setting': a.setting,
      'extras': a.extras,
      'model': a.model,
      'costUsd': a.costUsd,
      'language': a.language,
      'formatVersion': a.formatVersion,
    };

/// The description and analysis of `description_json`, with [familyEdited] (the column);
/// throws a [FormatException] for JSON this version can't read.
({StageSetDescription description, StageSetAnalysis? analysis})
    decodeStageSetDescription(String json, int version, String familyEdited) {
  if (version != descriptionFormatVersion) {
    throw FormatException('Unknown description version $version');
  }
  final map = _map(jsonDecode(json));
  final analysis = map['analysis'];
  return (
    description: StageSetDescription(
      summary: map['summary'] as String?,
      tags: _strings(map['tags']),
      familyEdited: decodeFamilyEdited(familyEdited),
    ),
    analysis: analysis == null ? null : _analysisOf(_map(analysis)),
  );
}

StageSetAnalysis _analysisOf(Map<String, Object?> map) => StageSetAnalysis(
      summary: map['summary'] as String?,
      tags: _strings(map['tags']),
      title: map['title'] as String?,
      setting: map['setting'] as String?,
      extras: _map(map['extras'] ?? const <String, Object?>{}),
      model: map['model'] as String? ?? '',
      costUsd: (map['costUsd'] as num?)?.toDouble(),
      language: map['language'] as String? ?? '',
      formatVersion: (map['formatVersion'] as num?)?.toInt() ?? 0,
    );

/// The `family_edited` column: field names, comma-separated, in [StageSetField] order.
String encodeFamilyEdited(Set<StageSetField> fields) => [
      for (final field in StageSetField.values)
        if (fields.contains(field)) field.name
    ].join(',');

/// The fields of a `family_edited` column; unknown names are left out.
Set<StageSetField> decodeFamilyEdited(String column) => {
      for (final name in column.split(','))
        for (final field in StageSetField.values)
          if (field.name == name.trim()) field
    };

/// [applied] as `applied_json`: per changed field its value before and after.
String encodeApplied(AppliedStageSetAnalysis applied) => jsonEncode({
      for (final MapEntry(:key, :value) in applied.changes.entries)
        key.name: {'before': value.before, 'after': value.after},
    });

/// The changes of `applied_json`; unknown fields are left out. Throws a [FormatException] for
/// JSON this version can't read.
AppliedStageSetAnalysis decodeApplied(String json) {
  final map = _map(jsonDecode(json));
  Object? value(StageSetField field, Object? v) =>
      field == StageSetField.tags ? (v == null ? null : _strings(v)) : v;
  return AppliedStageSetAnalysis({
    for (final field in StageSetField.values)
      if (map[field.name] case final Map<String, Object?> change)
        field: StageSetChange(
            value(field, change['before']), value(field, change['after'])),
  });
}

Map<String, Object?> _map(Object? value) {
  if (value is Map<String, Object?>) return value;
  throw const FormatException('Expected a JSON object');
}

List<String> _strings(Object? value) {
  if (value is List) return [for (final v in value) '$v'];
  throw const FormatException('Expected a JSON list');
}
