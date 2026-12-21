// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

import '../domain/description_vocabulary.dart' show SizeClass;
import '../domain/metadata.dart';
import 'analysis_codec.dart';
import 'drawings_database.dart';

// The JSON sections of the metadata tables (ADR-0014), like the story storage format: every key
// is written, each section has a version (`measured`: the `measured_version` column, which is
// [measuredVersion] of the rules that measured it; `description`: its `version` key), and older
// versions are migrated here. Stored names are fixed strings, not Dart enum names. The measured
// sections and descriptions up to version 2 are read strictly (unknown or missing keys are a
// [FormatException]); descriptions from version 3 on follow ADR-0026 (rule 2): an unknown key is
// kept beside the typed description (`unknown`) and written back unchanged, a missing key is
// empty, an unknown word in a closed list (a colour, a size, a field name) is left out, and a
// description of a newer version is read as far as it is understood. Only a broken value (a
// wrong type, a box outside 0..1) is rejected. A newer description is never rewritten
// ([isNewerDescription]; `MetadataAccess` refuses the write).

/// The version of the description sections' JSON. Raise it with a migration in
/// [decodeFigureDescription] / [decodeDrawingDescription]. Version 2 (plan ai-scan): the AI
/// scan's fields (summary, size class, categorized tags stored in English, parts, stage set
/// title, setting) and the family's marks per field. Version 3 (plan mouths): a figure's
/// `mouth`, unknown keys kept (ADR-0026); a version 2 section reads with no mouth.
const descriptionVersion = 3;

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
  return version;
}

/// Whether the description section [json] was written by a newer version of the app: it is
/// read as far as it is understood and never rewritten (ADR-0026).
bool isNewerDescription(String json) =>
    isNewerRecordJson(json, descriptionVersion);

/// The keys of [o] outside [known], kept as they were.
UnknownFields _unknownOf(Map<String, Object?> o, Set<String> known) => {
      for (final MapEntry(:key, :value) in o.entries)
        if (!known.contains(key)) key: value,
    };

/// The words of [value] (a list of strings) that [names] knows; unknown words are left out
/// (version 3 on); anything but a list of strings is a [FormatException].
List<T> _knownWords<T>(Object? value, Map<T, String> names, String what) => [
      for (final word in _list(value, _stringItem, what))
        for (final MapEntry(:key, value: name) in names.entries)
          if (name == word) key,
    ];

const _figureFields = {
  FigureDescriptionField.what: 'what',
  FigureDescriptionField.summary: 'summary',
  FigureDescriptionField.sizeClass: 'sizeClass',
  FigureDescriptionField.tags: 'tags',
  FigureDescriptionField.colours: 'colours',
  FigureDescriptionField.parts: 'parts',
};

const _drawingFields = {
  DrawingDescriptionField.title: 'title',
  DrawingDescriptionField.summary: 'summary',
  DrawingDescriptionField.tags: 'tags',
  DrawingDescriptionField.stageSetTitle: 'stageSetTitle',
  DrawingDescriptionField.setting: 'setting',
};

bool _bool(Object? value, String what) {
  if (value is! bool) throw FormatException('$what: not a boolean');
  return value;
}

/// The family's marks of a v2 section: a list of field names.
Set<F> _edited<F>(Object? json, Map<F, String> names) => {
      for (final name in _list(json, _stringItem, 'editedByFamily'))
        _named(names, name, 'field'),
    };

const _figureKeys = {
  'version',
  'what',
  'summary',
  'sizeClass',
  'tags',
  'colours',
  'parts',
  'mouth',
  'editedByFamily',
};

const _drawingKeys = {
  'version',
  'title',
  'summary',
  'tags',
  'stageSetTitle',
  'setting',
  'editedByFamily',
};

/// A figure description as stored: (JSON, source). Its unknown keys are written back as they
/// were.
(String, String) encodeFigureDescription(FigureDescription d) => (
      jsonEncode({
        ...d.unknown,
        'version': descriptionVersion,
        'what': d.what,
        'summary': d.summary,
        'sizeClass': sizeClassToJson(d.sizeClass),
        'tags': tagsToJson(d.tags),
        'colours': [for (final w in d.colours) _words[w]],
        'parts': [for (final p in d.parts) partToJson(p)],
        'mouth': rectToJson(d.mouth),
        'editedByFamily': [
          for (final f in FigureDescriptionField.values)
            if (d.editedByFamily.contains(f)) _figureFields[f],
        ],
      }),
      _sources[d.source]!,
    );

/// The figure description stored as [json] by [source]; a version 1 section (M2.5: `category`,
/// `attributes`, a single `editedByFamily` flag) is migrated: the category becomes the `kind`
/// tag, the attributes the `form` tags, the flag marks every field or none; a version 2 section
/// has no mouth; from version 3 on (a newer one included) it is read by ADR-0026's rules.
FigureDescription decodeFigureDescription(String json, String source) {
  final raw = jsonDecode(json);
  if (raw is! Map<String, Object?>) {
    throw const FormatException('description: not an object');
  }
  final sourceValue = _named(_sources, source, 'description source');
  List<ColourWord> colours(Object? v) =>
      _list(v, (w) => _named(_words, w, 'colour word'), 'colours');
  final version = _descriptionVersionOf(raw);
  if (version >= 3) return _figureFromV3(raw, sourceValue);
  if (version == 1) {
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
    final category = _text(o['category'], 'category');
    return FigureDescription(
      what: _text(o['what'], 'what'),
      tags: TagSet({
        TagCategory.kind: [if (category != null) category],
        TagCategory.form: _list(o['attributes'], _stringItem, 'attributes'),
      }),
      colours: colours(o['colours']),
      source: sourceValue,
      editedByFamily: _bool(o['editedByFamily'], 'editedByFamily')
          ? FigureDescriptionField.values.toSet()
          : const {},
    );
  }
  final o = _object(
      raw,
      const {
        'version',
        'what',
        'summary',
        'sizeClass',
        'tags',
        'colours',
        'parts',
        'editedByFamily'
      },
      'figure description');
  return FigureDescription(
    what: _text(o['what'], 'what'),
    summary: _text(o['summary'], 'summary'),
    sizeClass: sizeClassFromJson(o['sizeClass']),
    tags: tagsFromJson(o['tags']),
    colours: colours(o['colours']),
    parts: _list(o['parts'], partFromJson, 'parts'),
    source: sourceValue,
    editedByFamily: _edited(o['editedByFamily'], _figureFields),
  );
}

/// A size class word: an unknown word is no size (version 3 on); not a string is broken.
SizeClass? _knownSize(Object? value) {
  try {
    return sizeClassFromJson(value);
  } on FormatException {
    if (value is String) return null;
    rethrow;
  }
}

FigureDescription _figureFromV3(
        Map<String, Object?> o, DescriptionSource source) =>
    FigureDescription(
      what: _text(o['what'], 'what'),
      summary: _text(o['summary'], 'summary'),
      sizeClass: _knownSize(o['sizeClass']),
      tags: o['tags'] == null ? TagSet.empty : tagsFromJson(o['tags']),
      colours: o['colours'] == null
          ? const []
          : _knownWords(o['colours'], _words, 'colours'),
      parts: o['parts'] == null
          ? const []
          : _list(o['parts'], partFromJson, 'parts'),
      mouth: rectFromJson(o['mouth']),
      source: source,
      editedByFamily: o['editedByFamily'] == null
          ? const {}
          : _knownWords(o['editedByFamily'], _figureFields, 'editedByFamily')
              .toSet(),
      unknown: _unknownOf(o, _figureKeys),
    );

/// A drawing description as stored: (JSON, source). Its unknown keys are written back as they
/// were.
(String, String) encodeDrawingDescription(DrawingDescription d) => (
      jsonEncode({
        ...d.unknown,
        'version': descriptionVersion,
        'title': d.title,
        'summary': d.summary,
        'tags': tagsToJson(d.tags),
        'stageSetTitle': d.stageSetTitle,
        'setting': d.setting,
        'editedByFamily': [
          for (final f in DrawingDescriptionField.values)
            if (d.editedByFamily.contains(f)) _drawingFields[f],
        ],
      }),
      _sources[d.source]!,
    );

/// The drawing description stored as [json] by [source]; a version 1 section (`themes`,
/// `style`, `mood`, one flag) is migrated: the themes become `theme` tags, the style a `style`
/// tag, the mood a `mood` tag, the flag marks every field or none; a version 2 section is read
/// as it is; from version 3 on (a newer one included) it is read by ADR-0026's rules.
DrawingDescription decodeDrawingDescription(String json, String source) {
  final raw = jsonDecode(json);
  if (raw is! Map<String, Object?>) {
    throw const FormatException('description: not an object');
  }
  final sourceValue = _named(_sources, source, 'description source');
  final version = _descriptionVersionOf(raw);
  if (version >= 3) {
    return DrawingDescription(
      title: _text(raw['title'], 'title'),
      summary: _text(raw['summary'], 'summary'),
      tags: raw['tags'] == null ? TagSet.empty : tagsFromJson(raw['tags']),
      stageSetTitle: _text(raw['stageSetTitle'], 'stageSetTitle'),
      setting: _text(raw['setting'], 'setting'),
      source: sourceValue,
      editedByFamily: raw['editedByFamily'] == null
          ? const {}
          : _knownWords(raw['editedByFamily'], _drawingFields, 'editedByFamily')
              .toSet(),
      unknown: _unknownOf(raw, _drawingKeys),
    );
  }
  if (version == 1) {
    final o = _object(
        raw,
        const {'version', 'title', 'themes', 'style', 'mood', 'editedByFamily'},
        'drawing description');
    final style = _text(o['style'], 'style');
    final mood = _text(o['mood'], 'mood');
    return DrawingDescription(
      title: _text(o['title'], 'title'),
      tags: TagSet({
        TagCategory.theme: _list(o['themes'], _stringItem, 'themes'),
        TagCategory.style: [if (style != null) style],
        TagCategory.mood: [if (mood != null) mood],
      }),
      source: sourceValue,
      editedByFamily: _bool(o['editedByFamily'], 'editedByFamily')
          ? DrawingDescriptionField.values.toSet()
          : const {},
    );
  }
  final o = _object(
      raw,
      const {
        'version',
        'title',
        'summary',
        'tags',
        'stageSetTitle',
        'setting',
        'editedByFamily'
      },
      'drawing description');
  return DrawingDescription(
    title: _text(o['title'], 'title'),
    summary: _text(o['summary'], 'summary'),
    tags: tagsFromJson(o['tags']),
    stageSetTitle: _text(o['stageSetTitle'], 'stageSetTitle'),
    setting: _text(o['setting'], 'setting'),
    source: sourceValue,
    editedByFamily: _edited(o['editedByFamily'], _drawingFields),
  );
}

/// [decode], or null if the section is absent or can't be read (a broken value): such a section
/// reads as absent and stays stored as it is.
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
