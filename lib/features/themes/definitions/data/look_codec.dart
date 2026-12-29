// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/look_definitions.dart';

/// The definition files' format (`assets/themes/*.json`; schema
/// `schema/themes.v1.schema.json`): `{"format": "kritzel-theater.themes", "version": 1,
/// "definitions": [...]}`.
const themesFormat = 'kritzel-theater.themes';

/// The version this reader writes and knows; a newer file is read as far as it goes, with a
/// problem noted (ADR-0026).
const themesVersion = 1;

/// The three files and what they hold.
const themesFileName = 'themes.json';
const mediaFileName = 'media.json';
const presetsFileName = 'presets.json';

/// The definitions read from one file, and what was skipped.
final class DecodedDefinitions<T> {
  const DecodedDefinitions(this.definitions, this.problems);

  final List<T> definitions;
  final List<DefinitionProblem> problems;
}

/// Reads the presets of [text] (the file [name]).
DecodedDefinitions<LookPreset> decodePresets(String name, String text) =>
    _decode(name, text, _preset);

/// Reads the themes of [text] (the file [name]).
DecodedDefinitions<ThemeDefinition> decodeThemes(String name, String text) =>
    _decode(name, text, _theme);

/// Reads the media of [text] (the file [name]).
DecodedDefinitions<MediumDefinition> decodeMedia(String name, String text) =>
    _decode(name, text, _medium);

/// A value that breaks a definition: the definition is skipped with [message].
final class _Broken implements Exception {
  const _Broken(this.message);
  final String message;
}

DecodedDefinitions<T> _decode<T>(
    String name, String text, T Function(Map<String, Object?>) read) {
  final problems = <DefinitionProblem>[];
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException catch (e) {
    return DecodedDefinitions(
        const [], [DefinitionProblem(name, 'not JSON (${e.message})')]);
  }
  if (json is! Map<String, Object?> || json['format'] != themesFormat) {
    return DecodedDefinitions(
        const [], [DefinitionProblem(name, 'not a "$themesFormat" file')]);
  }
  final version = json['version'];
  if (version is! int || version < 1) {
    return DecodedDefinitions(
        const [], [DefinitionProblem(name, 'no readable version ($version)')]);
  }
  if (version > themesVersion) {
    problems.add(DefinitionProblem(name,
        'version $version is newer than $themesVersion; read as far as it goes'));
  }
  final list = json['definitions'];
  if (list is! List) {
    return DecodedDefinitions(const [],
        [...problems, DefinitionProblem(name, 'no "definitions" list')]);
  }
  final out = <T>[];
  for (final (i, item) in list.indexed) {
    final id = item is Map ? item['id'] : null;
    if (item is! Map<String, Object?>) {
      problems.add(DefinitionProblem(
          name, 'definition ${i + 1} is not an object; skipped'));
      continue;
    }
    try {
      out.add(read(item));
    } on _Broken catch (e) {
      problems.add(DefinitionProblem(name, '${e.message}; skipped',
          id: id is String ? id : null));
    }
  }
  return DecodedDefinitions(out, problems);
}

const _presetKeys = {
  'id', 'names', 'theme', 'medium', 'shadedMedium', 'readingFont', //
  'readingFontFallbacks', 'readingFontSizeFactor', 'penFont', 'iconForm',
  'logo', 'ground', 'ink',
  'palette',
  'penWidth', 'iconPace', 'twoPasses', 'dark',
};

LookPreset _preset(Map<String, Object?> m) {
  final palette = _list(m, 'palette', required: true).map(_colourOf).toList();
  if (palette.isEmpty) throw const _Broken('"palette" is empty');
  return LookPreset(
    id: PresetId(_id(m)),
    names: _names(m),
    theme: _string(m, 'theme'),
    medium: _string(m, 'medium'),
    shadedMedium: _optionalString(m, 'shadedMedium'),
    readingFont: _string(m, 'readingFont'),
    readingFontFallbacks: [
      for (final f in _list(m, 'readingFontFallbacks'))
        f is String && f.isNotEmpty
            ? f
            : throw const _Broken(
                '"readingFontFallbacks" holds a value that is no name'),
    ],
    readingFontSizeFactor: m.containsKey('readingFontSizeFactor')
        ? _positive(m, 'readingFontSizeFactor')
        : 1,
    penFont: _string(m, 'penFont'),
    iconForm: _string(m, 'iconForm'),
    logo: _string(m, 'logo'),
    ground: _colour(m, 'ground'),
    ink: _colour(m, 'ink'),
    palette: palette,
    penWidth: _positive(m, 'penWidth'),
    iconPace: _positive(m, 'iconPace'),
    twoPasses: _bool(m, 'twoPasses'),
    dark: _bool(m, 'dark'),
    extras: _extras(m, _presetKeys),
  );
}

const _themeKeys = {
  'id', 'names', 'shapes', 'ground', 'figureEdge', 'screenChange',
  'settings', //
};

ThemeDefinition _theme(Map<String, Object?> m) {
  final shapes = _string(m, 'shapes');
  return ThemeDefinition(
    id: _id(m),
    names: _names(m),
    shapes: ThemeShapes.values.where((s) => s.name == shapes).firstOrNull ??
        (throw _Broken('unknown shape language "$shapes"')),
    ground: _string(m, 'ground'),
    figureEdge: _string(m, 'figureEdge'),
    screenChange: _string(m, 'screenChange'),
    settings: _numbers(m),
    extras: _extras(m, _themeKeys),
  );
}

const _mediumKeys = {'id', 'names', 'renderer', 'grain', 'settings'};

MediumDefinition _medium(Map<String, Object?> m) {
  final renderer = _string(m, 'renderer');
  return MediumDefinition(
    id: _id(m),
    names: _names(m),
    renderer:
        MediumRenderer.values.where((r) => r.name == renderer).firstOrNull ??
            (throw _Broken('unknown renderer "$renderer"')),
    grain: _optionalString(m, 'grain'),
    settings: _numbers(m),
    extras: _extras(m, _mediumKeys),
  );
}

String _id(Map<String, Object?> m) => _string(m, 'id');

String _string(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v is String && v.isNotEmpty) return v;
  throw _Broken(v == null ? '"$key" is missing' : '"$key" is not a name ($v)');
}

String? _optionalString(Map<String, Object?> m, String key) =>
    m[key] == null ? null : _string(m, key);

List<Object?> _list(Map<String, Object?> m, String key,
    {bool required = false}) {
  final v = m[key];
  if (v == null && !required) return const [];
  if (v is List) return v;
  throw _Broken(v == null ? '"$key" is missing' : '"$key" is not a list');
}

Map<String, String> _names(Map<String, Object?> m) {
  final v = m['names'];
  if (v is! Map || v.isEmpty) {
    throw const _Broken('"names" is missing or empty');
  }
  final names = <String, String>{};
  for (final MapEntry(:key, :value) in v.entries) {
    if (key is! String || value is! String || value.isEmpty) {
      throw _Broken('"names" holds a value that is no name ($key)');
    }
    names[key] = value;
  }
  return names;
}

final _hex = RegExp(r'^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$');

/// `#RRGGBB` (opaque) or `#AARRGGBB` as a 32-bit ARGB integer.
int _colourOf(Object? v) {
  if (v is! String || !_hex.hasMatch(v)) throw _Broken('"$v" is not a colour');
  final digits = v.substring(1);
  return int.parse(digits.length == 6 ? 'FF$digits' : digits, radix: 16);
}

int _colour(Map<String, Object?> m, String key) {
  if (m[key] == null) throw _Broken('"$key" is missing');
  return _colourOf(m[key]);
}

double _positive(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v is num && v > 0 && v.isFinite) return v.toDouble();
  throw _Broken(
      v == null ? '"$key" is missing' : '"$key" is not a positive number ($v)');
}

bool _bool(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v == null) return false;
  if (v is bool) return v;
  throw _Broken('"$key" is not true or false ($v)');
}

Map<String, double> _numbers(Map<String, Object?> m) {
  final v = m['settings'];
  if (v == null) return const {};
  if (v is! Map) throw const _Broken('"settings" is not an object');
  final numbers = <String, double>{};
  for (final MapEntry(:key, :value) in v.entries) {
    if (key is! String || value is! num || !value.isFinite) {
      throw _Broken('setting "$key" is not a number ($value)');
    }
    numbers[key] = value.toDouble();
  }
  return numbers;
}

Map<String, Object?> _extras(Map<String, Object?> m, Set<String> known) => {
      for (final MapEntry(:key, :value) in m.entries)
        if (!known.contains(key)) key: value,
    };
