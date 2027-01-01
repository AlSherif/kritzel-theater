// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show EffectId;

import '../domain/effect_definitions.dart';
import '../domain/effect_materials.dart';
import '../domain/look_definition.dart';
import '../domain/look_source.dart';
import '../domain/look_values.dart';

// The look definition files' codec (plan scene-looks, Decision 2; ADR-0026, ADR-0028): the
// envelope `{"format": "kritzel-theater.looks", "version": 2, "definitions": [...]}`, described
// by `schema/looks.v2.schema.json` (version 2, plan light-rig: times and weathers are light-rig
// definitions). A version 1 file still loads: its times and weathers are read through the
// version 1 mapping (`rigFromVersion1`, `weatherFromVersion1`; a note says so). Reading follows ADR-0026: an unknown key is kept with its
// definition and ignored (a note); a file of a newer version is read as far as it is
// understood (a note); a broken definition (a missing id, axis, label or hint, a wrong type, a
// value out of range, an unknown renderer) is skipped and the rest load (a note). An effects
// file (plan effects-round-2, T7) adds `categories` beside `definitions`; a broken category is
// skipped (a note).

/// The envelope's format name.
const lookFormat = 'kritzel-theater.looks';

/// The version this reader understands and the bundled files declare (2 since plan light-rig).
const lookVersion = 2;

/// The bundled files, one per axis (`assets/theater/looks/`).
const lookFileNames = [
  'times.json',
  'seasons.json',
  'weathers.json',
  'moods.json',
  'variants.json',
  'toolkit.json',
  'effects.json',
];

/// Reads the definition file [name] with the contents [text]; null when it is no look file at
/// all (not JSON, another format, no version), with the reason in [notes].
LookFile? decodeLookFile(String name, String text, {List<String>? notes}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (e) {
    notes?.add('$name: not JSON, skipped ($e)');
    return null;
  }
  if (decoded is! Map<String, Object?> || decoded['format'] != lookFormat) {
    notes?.add('$name: not a look file, skipped');
    return null;
  }
  final version = decoded['version'];
  if (version is! int) {
    notes?.add('$name: no version, skipped');
    return null;
  }
  final fileNotes = <String>[];
  if (version > lookVersion) {
    fileNotes.add(
        '$name: version $version is newer than $lookVersion; read as far as understood');
  }
  final definitions = <LookDefinition>[];
  final ids = <(DefinitionAxis, String)>{};
  final raw = decoded['definitions'];
  for (final (i, entry) in (raw is List ? raw : const []).indexed) {
    final d = _definition(entry, version);
    if (d == null) {
      fileNotes.add('$name: definition $i is broken, skipped');
      continue;
    }
    try {
      checkDefinition(d);
    } on Object catch (e) {
      fileNotes.add('$name: ${d.id} is broken, skipped ($e)');
      continue;
    }
    if (!ids.add((d.axis, d.id))) {
      fileNotes.add('$name: ${d.id} defined twice, the first one kept');
      continue;
    }
    if (version < 2 &&
        (d.axis == DefinitionAxis.time || d.axis == DefinitionAxis.weather)) {
      fileNotes.add(
          '$name: ${d.id} is looks version $version, read through the version 1 mapping');
    }
    if (d.unknownKeys.isNotEmpty) {
      fileNotes.add('$name: ${d.id} keeps unknown keys ${d.unknownKeys}');
    }
    definitions.add(d);
  }
  final categories = <EffectCategoryDefinition>[];
  final rawCategories = decoded['categories'];
  for (final (i, entry)
      in (rawCategories is List ? rawCategories : const []).indexed) {
    final c = effectCategoryFrom(entry);
    if (c == null) {
      fileNotes.add('$name: category $i is broken, skipped');
    } else if (categories.any((k) => k.id == c.id)) {
      fileNotes.add('$name: category ${c.id} declared twice, the first kept');
    } else {
      categories.add(c);
    }
  }
  final forms = _declared(decoded['forms'], EffectFormDefinition.from,
      (f) => f.id, '$name: form', fileNotes);
  final materials = _declared(decoded['materials'],
      EffectMaterialDefinition.from, (m) => m.id, '$name: material', fileNotes);
  // The light sources and the indoor words (toolkit.json; plan light-sources-and-shapes): a
  // broken source is left out with a note (the built-in one plays).
  final sources = <String, Map<String, Object?>>{};
  final rawSources = decoded['sources'];
  if (rawSources is Map<String, Object?>) {
    for (final MapEntry(:key, :value) in rawSources.entries) {
      try {
        lightSourceFrom(value);
        sources[key] = value! as Map<String, Object?>;
      } on Object catch (e) {
        fileNotes.add('$name: source $key is broken, skipped ($e)');
      }
    }
  } else if (rawSources != null) {
    fileNotes.add('$name: sources is no object, skipped');
  }
  final rawIndoor = decoded['indoorWords'];
  final indoorWords = [
    for (final w in rawIndoor is List ? rawIndoor : const [])
      if (w is String && w.trim().isNotEmpty) w.trim().toLowerCase(),
  ];
  return LookFile(
      name: name,
      version: version,
      definitions: definitions,
      notes: fileNotes,
      categories: categories,
      sources: sources,
      indoorWords: indoorWords,
      forms: forms,
      materials: materials);
}

/// The entries of the list [raw] that [read] understands; a broken or second one is left out
/// with a note ([what] names the list).
List<T> _declared<T extends Object>(Object? raw, T? Function(Object?) read,
    String Function(T) idOf, String what, List<String> notes) {
  final out = <String, T>{};
  for (final (i, entry) in (raw is List ? raw : const []).indexed) {
    final d = read(entry);
    if (d == null) {
      notes.add('$what $i is broken, skipped');
    } else if (out.containsKey(idOf(d))) {
      notes.add('$what ${idOf(d)} declared twice, the first kept');
    } else {
      out[idOf(d)] = d;
    }
  }
  return [...out.values];
}

/// A look file of [definitions] as JSON (the envelope of this version; the definitions' own
/// objects as read, unknown keys included).
String encodeLookFile(List<LookDefinition> definitions) =>
    const JsonEncoder.withIndent('  ').convert({
      'format': lookFormat,
      'version': lookVersion,
      'definitions': [for (final d in definitions) d.json],
    });

final _idPattern = RegExp(r'^[a-z][A-Za-z0-9]*(\.[a-z][A-Za-z0-9]*)?$');

LookDefinition? _definition(Object? raw, int version) {
  if (raw is! Map<String, Object?>) return null;
  final id = raw['id'], axisName = raw['axis'], labels = raw['labels'];
  final hint = raw['writerHint'];
  if (axisName is! String || hint is! String || hint.isEmpty) return null;
  if (id is! String ||
      !(axisName == DefinitionAxis.effect.name
          ? EffectId(id).wellFormed
          : _idPattern.hasMatch(id) && id.length <= 48)) {
    return null;
  }
  if (labels is! Map<String, Object?>) return null;
  final de = labels['de'], en = labels['en'];
  if (de is! String || en is! String || de.isEmpty || en.isEmpty) return null;
  final axis =
      DefinitionAxis.values.where((a) => a.name == axisName).firstOrNull;
  if (axis == null) return null;
  if (axis == DefinitionAxis.variant &&
      !variantRenderers.contains(raw['renderer'])) {
    return null;
  }
  final known = {...commonKeys, ...axisKeys[axis]!};
  return LookDefinition(
    id: id,
    axis: axis,
    labels: {'de': de, 'en': en},
    writerHint: hint,
    json: raw,
    unknownKeys: [
      for (final k in raw.keys)
        if (!known.contains(k)) k
    ],
    version: version,
  );
}
