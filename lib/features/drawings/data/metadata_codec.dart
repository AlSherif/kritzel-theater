// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/metadata.dart';
import 'drawings_database.dart';

// The JSON sections of the metadata tables (ADR-0014), like the story storage format: every key
// is written, unknown or missing keys are rejected (a [FormatException]), each section has a
// version (`measured`: the `measured_version` column, which is [measuredVersion] of the rules
// that measured it; `description`: its `version` key), and older versions are migrated here.
// Stored names are fixed strings, not Dart enum names.

/// The version of the description sections' JSON. Raise it with a migration in
/// [decodeFigureDescription] / [decodeDrawingDescription] when M3 adds fields.
const descriptionVersion = 1;

const _words = {
  ColourWord.red: 'red',
  ColourWord.orange: 'orange',
  ColourWord.yellow: 'yellow',
  ColourWord.green: 'green',
  ColourWord.blue: 'blue',
  ColourWord.purple: 'purple',
  ColourWord.pink: 'pink',
  ColourWord.brown: 'brown',
  ColourWord.black: 'black',
  ColourWord.grey: 'grey',
  ColourWord.white: 'white',
};

const _sources = {
  DescriptionSource.ai: 'ai',
  DescriptionSource.family: 'family',
};

T _named<T>(Map<T, String> names, Object? stored, String what) {
  for (final MapEntry(:key, :value) in names.entries) {
    if (value == stored) return key;
  }
  throw FormatException('Unknown $what: $stored');
}

Map<String, Object?> _object(Object? json, Set<String> keys, String what) {
  if (json is! Map<String, Object?>) {
    throw FormatException('$what: not an object');
  }
  final unknown = json.keys.where((k) => !keys.contains(k));
  if (unknown.isNotEmpty) {
    throw FormatException('$what: unknown keys ${unknown.join(', ')}');
  }
  final missing = keys.where((k) => !json.containsKey(k));
  if (missing.isNotEmpty) {
    throw FormatException('$what: missing keys ${missing.join(', ')}');
  }
  return json;
}

double _number(Object? value, String what) {
  if (value is! num) throw FormatException('$what: not a number');
  return value.toDouble();
}

int _int(Object? value, String what) {
  if (value is! int) throw FormatException('$what: not an integer');
  return value;
}

String? _text(Object? value, String what) {
  if (value != null && value is! String) {
    throw FormatException('$what: not a string');
  }
  return value as String?;
}

List<T> _list<T>(Object? value, T Function(Object?) item, String what) {
  if (value is! List) throw FormatException('$what: not a list');
  return [for (final v in value) item(v)];
}

/// Builds a domain value, turning its [ArgumentError] (a value out of range) into a
/// [FormatException].
T _checked<T>(T Function() build) {
  try {
    return build();
  } on ArgumentError catch (error) {
    throw FormatException(error.toString());
  }
}

Map<String, Object?> _colourToJson(ColourShare c) =>
    {'argb': c.argb, 'share': c.share, 'word': _words[c.word]};

ColourShare _colourFromJson(Object? json) {
  final o = _object(json, const {'argb', 'share', 'word'}, 'colour');
  return _checked(() => ColourShare(
        argb: _int(o['argb'], 'argb'),
        share: _number(o['share'], 'share'),
        word: _named(_words, o['word'], 'colour word'),
      ));
}

void _checkMeasuredVersion(int version) {
  if (version != measuredVersion) {
    // There is no older version yet; an older one is measured again rather than migrated.
    throw FormatException('Measured version $version is not $measuredVersion');
  }
}

String encodeMeasuredLook(MeasuredLook look) => jsonEncode({
      'colours': [for (final c in look.colours) _colourToJson(c)],
      'brightness': look.brightness,
      'areaShare': look.areaShare,
      'heightShare': look.heightShare,
    });

/// The measured look stored as [json] by the rules of [version].
MeasuredLook decodeMeasuredLook(String json, int version) {
  _checkMeasuredVersion(version);
  final o = _object(jsonDecode(json),
      const {'colours', 'brightness', 'areaShare', 'heightShare'}, 'look');
  return _checked(() => MeasuredLook(
        colours: _list(o['colours'], _colourFromJson, 'colours'),
        brightness: _number(o['brightness'], 'brightness'),
        areaShare: _number(o['areaShare'], 'areaShare'),
        heightShare: _number(o['heightShare'], 'heightShare'),
      ));
}

String encodeMeasuredDrawing(MeasuredDrawing drawing) => jsonEncode({
      'colours': [for (final c in drawing.colours) _colourToJson(c)],
      'brightness': drawing.brightness,
      'paperArgb': drawing.paperArgb,
      'inkShare': drawing.inkShare,
    });

/// The drawing measurement stored as [json] by the rules of [version].
MeasuredDrawing decodeMeasuredDrawing(String json, int version) {
  _checkMeasuredVersion(version);
  final o = _object(jsonDecode(json),
      const {'colours', 'brightness', 'paperArgb', 'inkShare'}, 'drawing');
  return _checked(() => MeasuredDrawing(
        colours: _list(o['colours'], _colourFromJson, 'colours'),
        brightness: _number(o['brightness'], 'brightness'),
        paperArgb: _int(o['paperArgb'], 'paperArgb'),
        inkShare: _number(o['inkShare'], 'inkShare'),
      ));
}

String _stringItem(Object? v) =>
    _text(v, 'item') ?? (throw const FormatException('item: null'));

int _descriptionVersionOf(Map<String, Object?> json) {
  final version = json['version'];
  if (version is! int || version < 1) {
    throw FormatException('Description version $version');
  }
  if (version > descriptionVersion) {
    throw FormatException(
        'Description version $version is newer than $descriptionVersion');
  }
  return version;
}

/// A figure description as stored: (JSON, source).
(String, String) encodeFigureDescription(FigureDescription d) => (
      jsonEncode({
        'version': descriptionVersion,
        'what': d.what,
        'category': d.category,
        'attributes': d.attributes,
        'colours': [for (final w in d.colours) _words[w]],
        'editedByFamily': d.editedByFamily,
      }),
      _sources[d.source]!,
    );

FigureDescription decodeFigureDescription(String json, String source) {
  final raw = jsonDecode(json);
  if (raw is! Map<String, Object?>) {
    throw const FormatException('description: not an object');
  }
  _descriptionVersionOf(raw);
  final o = _object(
      raw,
      const {
        'version',
        'what',
        'category',
        'attributes',
        'colours',
        'editedByFamily'
      },
      'figure description');
  final edited = o['editedByFamily'];
  if (edited is! bool) throw const FormatException('editedByFamily');
  return FigureDescription(
    what: _text(o['what'], 'what'),
    category: _text(o['category'], 'category'),
    attributes: _list(o['attributes'], _stringItem, 'attributes'),
    colours:
        _list(o['colours'], (v) => _named(_words, v, 'colour word'), 'colours'),
    source: _named(_sources, source, 'description source'),
    editedByFamily: edited,
  );
}

/// A drawing description as stored: (JSON, source).
(String, String) encodeDrawingDescription(DrawingDescription d) => (
      jsonEncode({
        'version': descriptionVersion,
        'title': d.title,
        'themes': d.themes,
        'style': d.style,
        'mood': d.mood,
        'editedByFamily': d.editedByFamily,
      }),
      _sources[d.source]!,
    );

DrawingDescription decodeDrawingDescription(String json, String source) {
  final raw = jsonDecode(json);
  if (raw is! Map<String, Object?>) {
    throw const FormatException('description: not an object');
  }
  _descriptionVersionOf(raw);
  final o = _object(
      raw,
      const {'version', 'title', 'themes', 'style', 'mood', 'editedByFamily'},
      'drawing description');
  final edited = o['editedByFamily'];
  if (edited is! bool) throw const FormatException('editedByFamily');
  return DrawingDescription(
    title: _text(o['title'], 'title'),
    themes: _list(o['themes'], _stringItem, 'themes'),
    style: _text(o['style'], 'style'),
    mood: _text(o['mood'], 'mood'),
    source: _named(_sources, source, 'description source'),
    editedByFamily: edited,
  );
}

/// [decode], or null if the section is absent or can't be read (a newer version, an unknown
/// key): such a section reads as absent and stays stored as it is.
T? _orNull<T>(T Function() decode) {
  try {
    return decode();
  } on FormatException {
    return null;
  }
}

/// Whether a stored measurement is of the current rules (else it is measured again; a newer
/// one, from a newer app, is left alone).
bool needsMeasuring(String? measuredJson, int? version) =>
    measuredJson == null || version == null || version < measuredVersion;

FigureMetadata figureMetadataFromRow(FigureMetadataRow row) => FigureMetadata(
      measured: row.measuredJson == null || row.measuredVersion == null
          ? null
          : _orNull(() =>
              decodeMeasuredLook(row.measuredJson!, row.measuredVersion!)),
      description: row.descriptionJson == null || row.descriptionSource == null
          ? null
          : _orNull(() => decodeFigureDescription(
              row.descriptionJson!, row.descriptionSource!)),
    );

DrawingMetadata drawingMetadataFromRow(DrawingMetadataRow row) =>
    DrawingMetadata(
      measured: row.measuredJson == null || row.measuredVersion == null
          ? null
          : _orNull(() =>
              decodeMeasuredDrawing(row.measuredJson!, row.measuredVersion!)),
      description: row.descriptionJson == null || row.descriptionSource == null
          ? null
          : _orNull(() => decodeDrawingDescription(
              row.descriptionJson!, row.descriptionSource!)),
    );
