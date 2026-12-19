// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

import '../domain/stage_set_analysis.dart';

/// The JSON of `stage_set_descriptions` (schema 2, plan stage-set-drafts): the description's
/// `summary` and `tags`, and the last `analysis` as the AI answered it (extras included, nothing
/// cut). Version [descriptionFormatVersion]; a row of a newer version reads as none.
///
/// Version 2 (architecture review A10, plan script-format-change): tags as a [TagSet]
/// (`{"words": {category: [word, …]}, "extra": {id: [word, …]}}`, known categories by their
/// name, the rest by their id, `""` for words without a category). Version 1 wrote them as
/// `category:word` strings; they are read with [TagSet.fromPrefixed] (the same tags) and written
/// as version 2 on the next store. `applied_json` holds tags in either form.

/// The version of `description_json`.
const descriptionFormatVersion = 2;

/// [description] and [analysis] as `description_json` (the family's marks are a column of their
/// own).
String encodeStageSetDescription(
        StageSetDescription description, StageSetAnalysis? analysis) =>
    jsonEncode({
      'summary': description.summary,
      'tags': _tagsJson(description.tags),
      'analysis': analysis == null ? null : _analysis(analysis),
    });

/// [tags] in the version 2 form.
Map<String, Object?> _tagsJson(TagSet tags) => {
      'words': {
        for (final MapEntry(:key, :value) in tags.words.entries)
          key.name: value,
      },
      'extra': tags.extra,
    };

/// Tags in either form: a list of `category:word` strings (version 1) or the version 2 map.
TagSet _tagsOf(Object? value) {
  if (value is List) return TagSet.fromPrefixed([for (final v in value) '$v']);
  final map = _map(value);
  final known = TagCategory.values.asNameMap();
  final words = <TagCategory, List<String>>{};
  final extra = <String, List<String>>{};
  for (final MapEntry(:key, :value) in _map(map['words']).entries) {
    // A category this version doesn't know is kept as an extra one.
    if (known[key] case final category?) {
      words[category] = _strings(value);
    } else {
      extra[key] = _strings(value);
    }
  }
  for (final MapEntry(:key, :value) in _map(map['extra']).entries) {
    extra[key] = [...?extra[key], ..._strings(value)];
  }
  return TagSet(words, extra: extra);
}

Map<String, Object?> _analysis(StageSetAnalysis a) => {
      'summary': a.summary,
      'tags': _tagsJson(a.tags),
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
  if (version < 1 || version > descriptionFormatVersion) {
    throw FormatException('Unknown description version $version');
  }
  final map = _map(jsonDecode(json));
  final analysis = map['analysis'];
  return (
    description: StageSetDescription(
      summary: map['summary'] as String?,
      tags: _tagsOf(map['tags']),
      familyEdited: decodeFamilyEdited(familyEdited),
    ),
    analysis: analysis == null ? null : _analysisOf(_map(analysis)),
  );
}

StageSetAnalysis _analysisOf(Map<String, Object?> map) => StageSetAnalysis(
      summary: map['summary'] as String?,
      tags: _tagsOf(map['tags']),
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

/// [applied] as `applied_json`: per changed field its value before and after (tags in the
/// version 2 form).
String encodeApplied(AppliedStageSetAnalysis applied) => jsonEncode({
      for (final MapEntry(:key, :value) in applied.changes.entries)
        key.name: {
          'before': _valueJson(value.before),
          'after': _valueJson(value.after),
        },
    });

Object? _valueJson(Object? value) => value is TagSet ? _tagsJson(value) : value;

/// The changes of `applied_json`; unknown fields are left out. Throws a [FormatException] for
/// JSON this version can't read.
AppliedStageSetAnalysis decodeApplied(String json) {
  final map = _map(jsonDecode(json));
  Object? value(StageSetField field, Object? v) =>
      field == StageSetField.tags ? (v == null ? null : _tagsOf(v)) : v;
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
