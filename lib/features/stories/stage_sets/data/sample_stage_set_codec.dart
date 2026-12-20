// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/stage_set.dart';
import 'stage_set_codec.dart';

// A sample stage set in the app's sample pack (plan sample-stories, Decision 3):
// `<id>.stage_set.json` in the pack's `stories/` folder, the stage set's fields with its
// screens in the store's own `screens_json` format ([encodeScreens], version
// [screensFormatVersion]). Strict like the store: unknown or missing keys and a newer format are
// a [FormatException].

/// The version of a sample stage set's JSON this code writes and reads.
const sampleStageSetFormat = 1;

/// The file name of the sample stage set [id].
String sampleStageSetFile(String id) => '$id.stage_set.json';

/// [set] as the pack keeps it.
Map<String, Object?> encodeSampleStageSet(StageSet set) => {
      'format': sampleStageSetFormat,
      'id': set.id.value,
      'title': set.title,
      'setting': set.setting,
      'tags': set.tags,
      'createdAt': set.createdAt.toUtc().toIso8601String(),
      'screensVersion': screensFormatVersion,
      'screens': jsonDecode(encodeScreens(set.screens)),
    };

/// The sample stage set [id] in [json] (as `jsonDecode` returns it).
StageSet decodeSampleStageSet(Object? json, String id) {
  const keys = {
    'format',
    'id',
    'title',
    'setting',
    'tags',
    'createdAt',
    'screensVersion',
    'screens',
  };
  if (json is! Map<String, Object?> ||
      json.keys.toSet().length != keys.length ||
      !json.keys.every(keys.contains)) {
    throw const FormatException('stage set: not the sample format');
  }
  if (json['format'] != sampleStageSetFormat) {
    throw FormatException('format: ${json['format']}');
  }
  if (json['id'] != id) throw FormatException('id: ${json['id']} is not $id');
  final title = json['title'], setting = json['setting'], tags = json['tags'];
  final version = json['screensVersion'];
  final created = switch (json['createdAt']) {
    final String text => DateTime.tryParse(text)?.toUtc(),
    _ => null,
  };
  if ((title != null && title is! String) ||
      (setting != null && setting is! String) ||
      tags is! List<Object?> ||
      tags.any((t) => t is! String) ||
      version is! int ||
      created == null) {
    throw const FormatException('stage set: a field of the wrong type');
  }
  try {
    return StageSet(
      id: StageSetId(id),
      title: title as String?,
      setting: setting as String?,
      tags: tags.cast<String>(),
      screens: decodeScreens(jsonEncode(json['screens']), version),
      createdAt: created,
      updatedAt: created,
    );
  } on ArgumentError catch (e) {
    throw FormatException('${e.message}');
  }
}
