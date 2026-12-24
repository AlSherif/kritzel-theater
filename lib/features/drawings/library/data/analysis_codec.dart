// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

import '../domain/description_vocabulary.dart';
import '../domain/drawing_analysis.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import '../domain/metadata.dart';
import '../domain/stored_analysis.dart';
import 'drawings_database.dart';
import 'metadata_codec.dart';

// The JSON of the scan record (`drawing_analyses`, schema v9; ADR-0017 as amended by plan
// ai-scan) and the pieces of an analysis the description sections share (tags, size class,
// parts). Like the metadata codec: stored names are fixed strings, not Dart enum names; a value
// that can't be read is a [FormatException] and the record then reads as absent. Texts are
// stored as the AI wrote them: nothing is cut or dropped (owner, 2026-12-15). Never image data,
// never the prompt.
//
// Robustness (ADR-0026, rule 2; plan glow-tags): a key this version doesn't know is kept beside
// the typed record, on the object it belongs to (`unknown` of the analysis, the drawing's
// findings, each figure finding, the applied record and each applied figure, and a figure's
// unknown field changes), and written back unchanged; an unknown word of a closed list in a
// finding (role, size class, colour, view) reads as unknown and is kept, as stored, in the
// finding's `unknown`, which is written back over the empty field;
// a record of a newer version is read as far as it is understood and never rewritten
// ([isNewerAnalysisRecord]); only a broken value (a wrong type, a box outside 0..1) is rejected.
// Value objects (a box, a point, an orientation, a before/after pair) are closed: a new key there
// changes their meaning and needs a version bump.

/// The version of the record's JSON (`result_json`, `applied_json`). Raise it with a migration
/// in [decodeAnalysis] / [decodeApplied]. Version 2 (plan exploration-fixes): `applied_json`
/// has `rejected`, the findings the family put back into the background; a version 1 record
/// reads with none. Version 3 (plan glow-tags): findings may hold `light` and `glow` words in
/// their tags (the tag form is unchanged), unknown keys are kept and newer records read; a
/// version 2 record reads as one without light words (the migration only raises the version
/// when the record is written again).
const analysisRecordVersion = 3;

const _sizes = {
  SizeClass.tiny: 'tiny',
  SizeClass.small: 'small',
  SizeClass.medium: 'medium',
  SizeClass.large: 'large',
  SizeClass.huge: 'huge',
};

const _links = {
  PartLink.joint: 'joint',
  PartLink.held: 'held',
  PartLink.worn: 'worn',
  PartLink.fixed: 'fixed',
};

const _colours = {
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

const _roles = {
  DefaultRole.fixed: 'fixed',
  DefaultRole.movable: 'movable',
  DefaultRole.actor: 'actor',
};

const _views = {
  FigureView.side: 'side',
  FigureView.top: 'top',
  FigureView.front: 'front',
  FigureView.none: 'none',
};

const _figureFields = {
  FigureField.name: 'name',
  FigureField.defaultRole: 'defaultRole',
  FigureField.makesSounds: 'makesSounds',
  FigureField.orientation: 'orientation',
};

T _named<T>(Map<T, String> names, Object? stored, String what) {
  for (final MapEntry(:key, :value) in names.entries) {
    if (value == stored) return key;
  }
  throw FormatException('Unknown $what: $stored');
}

T? _namedOrNull<T>(Map<T, String> names, Object? stored, String what) =>
    stored == null ? null : _named(names, stored, what);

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

String? _text(Object? value, String what) {
  if (value != null && value is! String) {
    throw FormatException('$what: not a string');
  }
  return value as String?;
}

String _string(Object? value, String what) =>
    _text(value, what) ?? (throw FormatException('$what: missing'));

int? _intOrNull(Object? value, String what) {
  if (value != null && value is! int) {
    throw FormatException('$what: not an integer');
  }
  return value as int?;
}

bool? _boolOrNull(Object? value, String what) {
  if (value != null && value is! bool) {
    throw FormatException('$what: not a boolean');
  }
  return value as bool?;
}

double? _numberOrNull(Object? value, String what) {
  if (value != null && value is! num) {
    throw FormatException('$what: not a number');
  }
  return (value as num?)?.toDouble();
}

/// Builds a domain value, turning its [ArgumentError] into a [FormatException].
T _checked<T>(T Function() build) {
  try {
    return build();
  } on ArgumentError catch (error) {
    throw FormatException(error.toString());
  }
}

// Pieces shared with the description sections.

/// [tags] as `{category id: [words]}`: the known categories first, then the unknown ones by
/// their id (`''`: words without a category).
Map<String, List<String>> tagsToJson(TagSet tags) => {
      for (final MapEntry(:key, :value) in tags.words.entries) key.name: value,
      ...tags.extra,
    };

TagSet tagsFromJson(Object? json) {
  final words = <TagCategory, List<String>>{};
  final extra = <String, List<String>>{};
  for (final MapEntry(:key, :value) in _map(json, 'tags').entries) {
    final list = [
      for (final word in _list(value, 'tag words')) _string(word, 'tag word'),
    ];
    switch (TagCategory.byId(key)) {
      case final category?:
        (words[category] ??= [])
            .addAll(list); // `light` and `lightsource` add up
      case null:
        extra[key] = list;
    }
  }
  return TagSet(words, extra: extra);
}

String? sizeClassToJson(SizeClass? size) => size == null ? null : _sizes[size];

SizeClass? sizeClassFromJson(Object? json) =>
    _namedOrNull(_sizes, json, 'size class');

List<String> coloursToJson(List<ColourWord> colours) =>
    [for (final c in colours) _colours[c]!];

List<ColourWord> coloursFromJson(Object? json) => [
      for (final c in _list(json, 'colours'))
        _named(_colours, c, 'colour word'),
    ];

/// [box] as stored: `[x0, y0, x1, y1]`, or null.
List<double>? rectToJson(NormRect? box) => box?.toList();

/// The box stored as [json] (null stays null); a value that isn't a box in 0..1 is a
/// [FormatException].
NormRect? rectFromJson(Object? json) {
  if (json == null) return null;
  final v = [
    for (final n in _list(json, 'box')) _numberOrNull(n, 'box') ?? double.nan
  ];
  if (v.length != 4) throw const FormatException('box: not four numbers');
  return _checked(() => NormRect(v[0], v[1], v[2], v[3]));
}

List<double>? _pointToJson(NormPoint? point) => point?.toList();

NormPoint? _pointFromJson(Object? json) {
  if (json == null) return null;
  final v = [
    for (final n in _list(json, 'point'))
      _numberOrNull(n, 'point') ?? double.nan
  ];
  if (v.length != 2) throw const FormatException('point: not two numbers');
  return _checked(() => NormPoint(v[0], v[1]));
}

AnswerExtras _extrasFromJson(Object? json) =>
    json == null ? const {} : _map(json, 'extras');

Map<String, Object?> partToJson(PartFinding part) => {
      'label': part.label,
      'summary': part.summary,
      'box': rectToJson(part.box),
      'attach': _pointToJson(part.attach),
      'attachedTo': part.attachedTo,
      'link': part.link == null ? null : _links[part.link],
      'extras': part.extras,
    };

const _partKeys = {
  'label',
  'summary',
  'box',
  'attach',
  'attachedTo',
  'link',
  'extras'
};

/// The part stored as [json]. A key this version doesn't know (a newer app's) is kept in the
/// part's extras, which hold what couldn't be mapped (ADR-0026).
PartFinding partFromJson(Object? json) {
  final o = _map(json, 'part');
  final unknown = {
    for (final MapEntry(:key, :value) in o.entries)
      if (!_partKeys.contains(key)) key: value,
  };
  // A link word a newer version added is left out and kept in the extras (ADR-0026): the
  // rest of the part, and of the description or record holding it, still reads.
  final link = o['link'];
  final known = link is String && !_links.containsValue(link) ? null : link;
  if (link != known) unknown['link'] = link;
  return PartFinding(
    label: _text(o['label'], 'label'),
    summary: _text(o['summary'], 'summary'),
    box: rectFromJson(o['box']),
    attach: _pointFromJson(o['attach']),
    attachedTo: _intOrNull(o['attachedTo'], 'attachedTo'),
    link: _namedOrNull(_links, known, 'part link'),
    extras: {..._extrasFromJson(o['extras']), ...unknown},
  );
}

Map<String, Object?>? _orientationToJson(FigureOrientation? o) =>
    o == null ? null : {'view': _views[o.view], 'headingDeg': o.headingDeg};

FigureOrientation? _orientationFromJson(Object? json) {
  if (json == null) return null;
  final o = _map(json, 'orientation');
  return _checked(() => FigureOrientation.of(_named(_views, o['view'], 'view'),
      _intOrNull(o['headingDeg'], 'headingDeg')));
}

// The analysis.

/// [f] as stored (every field, extras included, and the keys this version doesn't know). The
/// unknown entries go last: a closed list's word this version doesn't know (a newer app's role,
/// size class, view or colour) is kept there under its own key and written back over the
/// field's empty value.
Map<String, Object?> findingToJson(FigureFinding f) => {
      'box': rectToJson(f.box),
      'name': f.name,
      'role': f.role == null ? null : _roles[f.role],
      'makesSounds': f.makesSounds,
      'orientation': _orientationToJson(f.orientation),
      'sizeClass': sizeClassToJson(f.sizeClass),
      'what': f.what,
      'summary': f.summary,
      'tags': tagsToJson(f.tags),
      'colours': coloursToJson(f.colours),
      'sameAs': f.sameAs,
      'extras': f.extras,
      ...f.unknown,
    };

/// The keys [findingToJson] writes.
const findingKeys = {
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

/// The finding stored as [json]. With [keepUnknown] (the scan record, ADR-0026), a key it
/// doesn't know is kept in the finding's `unknown`, and an unknown word of a closed list (a
/// newer app's role, size class, colour or view) reads as unknown and is kept there too, under
/// its key, with the value as stored (the colours: the whole list);
/// without (the assessment record, whose finding shares its object with the record's own keys),
/// keys it doesn't know are left to the caller and an unknown word is a [FormatException].
FigureFinding findingFromJson(Object? json, {bool keepUnknown = false}) {
  final o = _map(json, 'figure finding');
  final kept = <String, Object?>{};
  T? lenient<T>(String key, T? Function(Object?) read) {
    if (!keepUnknown) return read(o[key]);
    try {
      return read(o[key]);
    } on FormatException {
      // A wrong type stays broken; only an unknown word (a string) is a newer app's value. It is
      // kept under its own key and written back there (code review).
      if (!_isWord(o[key])) rethrow;
      kept[key] = o[key];
      return null;
    }
  }

  List<ColourWord> colours() {
    final list = _list(o['colours'], 'colours');
    if (!keepUnknown) return coloursFromJson(list);
    final known = [
      for (final c in list)
        if (_colours.containsValue(c)) c
    ];
    if (known.length != list.length) {
      if (!list.every((c) => c is String)) {
        throw const FormatException('colours: not words');
      }
      kept['colours'] = list;
    }
    return coloursFromJson(known);
  }

  final finding = (
    role: lenient('role', (v) => _namedOrNull(_roles, v, 'role')),
    orientation: lenient('orientation', _orientationFromJson),
    sizeClass: lenient('sizeClass', sizeClassFromJson),
    colours: colours(),
  );
  return FigureFinding(
    box: rectFromJson(o['box']),
    name: _text(o['name'], 'name'),
    role: finding.role,
    makesSounds: _boolOrNull(o['makesSounds'], 'makesSounds'),
    orientation: finding.orientation,
    sizeClass: finding.sizeClass,
    what: _text(o['what'], 'what'),
    summary: _text(o['summary'], 'summary'),
    tags: tagsFromJson(o['tags']),
    colours: finding.colours,
    sameAs: _intOrNull(o['sameAs'], 'sameAs'),
    extras: _extrasFromJson(o['extras']),
    unknown: keepUnknown ? {..._unknown(o, findingKeys), ...kept} : const {},
  );
}

/// Whether [value] is a word a newer version could have added: a string, or an orientation
/// object whose view is one.
bool _isWord(Object? value) =>
    value is String || (value is Map && value['view'] is String);

UnknownFields _unknown(Map<String, Object?> o, Set<String> known) => {
      for (final MapEntry(:key, :value) in o.entries)
        if (!known.contains(key)) key: value,
    };

/// [analysis] as the record's `result_json`: everything the parser kept, extras included.
String encodeAnalysis(DrawingAnalysis analysis) => jsonEncode({
      ...analysis.unknown,
      'version': analysisRecordVersion,
      'formatVersion': analysis.formatVersion,
      'model': analysis.model,
      'costUsd': analysis.costUsd,
      'language': analysis.language,
      'drawing': {
        ...analysis.drawing.unknown,
        'title': analysis.drawing.title,
        'summary': analysis.drawing.summary,
        'tags': tagsToJson(analysis.drawing.tags),
        'stageSetTitle': analysis.drawing.stageSetTitle,
        'setting': analysis.drawing.setting,
        'extras': analysis.drawing.extras,
      },
      'figures': [for (final f in analysis.figures) findingToJson(f)],
      'extras': analysis.extras,
    });

const _analysisKeys = {
  'version',
  'formatVersion',
  'model',
  'costUsd',
  'language',
  'drawing',
  'figures',
  'extras',
};

const _drawingKeys = {
  'title',
  'summary',
  'tags',
  'stageSetTitle',
  'setting',
  'extras',
};

/// The analysis stored as [json] (`result_json`), of any version from 1 on: a newer one reads
/// as far as it is understood (ADR-0026).
DrawingAnalysis decodeAnalysis(String json) {
  final o = _map(jsonDecode(json), 'analysis');
  _checkVersion(o);
  final d = _map(o['drawing'], 'drawing');
  return DrawingAnalysis(
    formatVersion: _intOrNull(o['formatVersion'], 'formatVersion') ??
        (throw const FormatException('formatVersion: missing')),
    model: _string(o['model'], 'model'),
    costUsd: _numberOrNull(o['costUsd'], 'costUsd'),
    language: _string(o['language'], 'language'),
    drawing: DrawingFindings(
      title: _text(d['title'], 'title'),
      summary: _text(d['summary'], 'summary'),
      tags: tagsFromJson(d['tags']),
      stageSetTitle: _text(d['stageSetTitle'], 'stageSetTitle'),
      setting: _text(d['setting'], 'setting'),
      extras: _extrasFromJson(d['extras']),
      unknown: _unknown(d, _drawingKeys),
    ),
    figures: [
      for (final f in _list(o['figures'], 'figures'))
        findingFromJson(f, keepUnknown: true)
    ],
    extras: _extrasFromJson(o['extras']),
    unknown: _unknown(o, _analysisKeys),
  );
}

/// The record's version; a newer one is read as far as it is understood (ADR-0026, plan
/// glow-tags; before, it read as none: architecture review A8).
void _checkVersion(Map<String, Object?> o) {
  final version = o['version'];
  if (version is! int || version < 1) {
    throw FormatException('Record version $version');
  }
}

// What the apply changed.

Map<String, Object?> _changeToJson<T>(
        Change<T> change, Object? Function(T) encode) =>
    {'before': encode(change.before), 'after': encode(change.after)};

Change<T> _changeFromJson<T>(Object? json, T Function(Object?) decode) {
  final o = _map(json, 'change');
  return Change(decode(o['before']), decode(o['after']));
}

Object? _figureValueToJson(FigureField field, Object? value) => switch (field) {
      FigureField.name => value,
      FigureField.defaultRole => _roles[value],
      FigureField.makesSounds => value,
      FigureField.orientation => _orientationToJson(value as FigureOrientation),
    };

Object? _figureValueFromJson(FigureField field, Object? json) =>
    switch (field) {
      FigureField.name => _text(json, 'name'),
      FigureField.defaultRole => _named(_roles, json, 'role'),
      FigureField.makesSounds => _boolOrNull(json, 'makesSounds') ??
          (throw const FormatException('makesSounds: missing')),
      FigureField.orientation => _orientationFromJson(json) ??
          (throw const FormatException('orientation: missing')),
    };

/// [applied], the findings left unmatched and the rejected ones as the record's `applied_json`. Descriptions are
/// stored with the description section's own codec (version included).
String encodeApplied(AppliedAnalysis applied,
        {required (String, String)? Function(DrawingDescription?) drawing,
        required (String, String)? Function(FigureDescription?) figure}) =>
    jsonEncode({
      ...applied.unknown,
      'version': analysisRecordVersion,
      'drawing': applied.drawing == null
          ? null
          : _changeToJson(applied.drawing!, (d) => _description(drawing(d))),
      'figures': [
        for (final f in applied.figures)
          appliedFigureToJson(f, description: figure),
      ],
      'unmatched': applied.unmatched,
      'rejected': applied.rejected,
    });

/// What an apply changed on one figure ([f]) as stored; [description] encodes a description
/// with the description section's own codec (version included).
Map<String, Object?> appliedFigureToJson(AppliedFigure f,
        {required (String, String)? Function(FigureDescription?)
            description}) =>
    {
      ...f.unknown,
      'figure': f.figure.value,
      'finding': f.finding,
      'fields': {
        ...f.unknownFields,
        for (final MapEntry(:key, :value) in f.fields.entries)
          _figureFields[key]!: {
            'before': _figureValueToJson(key, value.before),
            'after': _figureValueToJson(key, value.after),
          },
      },
      'description': f.description == null
          ? null
          : _changeToJson(f.description!, (d) => _description(description(d))),
    };

/// The keys [appliedFigureToJson] writes.
const appliedFigureKeys = {'figure', 'finding', 'fields', 'description'};

/// What an apply changed on one figure, stored as [json] by [appliedFigureToJson]. A change of a
/// field this version doesn't know is kept ([AppliedFigure.unknownFields]); with [keepUnknown]
/// (the scan record), a key it doesn't know is kept too ([AppliedFigure.unknown]); without (the
/// assessment record, whose entry shares its object with the record's keys) it is left to the
/// caller.
AppliedFigure appliedFigureFromJson(Object? json,
    {required FigureDescription Function(String json, String source)
        description,
    bool keepUnknown = false}) {
  final f = _map(json, 'figure');
  final fields = _map(f['fields'], 'fields');
  final known = _figureFields.values.toSet();
  FigureDescription? described(Object? json) {
    if (json == null) return null;
    final d = _map(json, 'description');
    return description(
        _string(d['json'], 'json'), _string(d['source'], 'source'));
  }

  return AppliedFigure(
    figure: FigureId(_string(f['figure'], 'figure')),
    finding: _intOrNull(f['finding'], 'finding') ??
        (throw const FormatException('finding: missing')),
    fields: {
      for (final MapEntry(:key, :value) in fields.entries)
        if (known.contains(key))
          _named(_figureFields, key, 'figure field'): _changeFromJson(
              value,
              (v) => _figureValueFromJson(
                  _named(_figureFields, key, 'figure field'), v)),
    },
    description: f['description'] == null
        ? null
        : _changeFromJson(f['description'], described),
    unknown: keepUnknown ? _unknown(f, appliedFigureKeys) : const {},
    unknownFields: _unknown(fields, known),
  );
}

const _appliedKeys = {'version', 'drawing', 'figures', 'unmatched', 'rejected'};

Map<String, Object?>? _description((String, String)? encoded) =>
    encoded == null ? null : {'json': encoded.$1, 'source': encoded.$2};

AppliedAnalysis decodeApplied(String json,
    {required DrawingDescription Function(String json, String source) drawing,
    required FigureDescription Function(String json, String source) figure}) {
  final o = _map(jsonDecode(json), 'applied');
  _checkVersion(o);
  T? described<T>(Object? json, T Function(String, String) decode) {
    if (json == null) return null;
    final d = _map(json, 'description');
    return decode(_string(d['json'], 'json'), _string(d['source'], 'source'));
  }

  return AppliedAnalysis(
    drawing: o['drawing'] == null
        ? null
        : _changeFromJson(o['drawing'], (d) => described(d, drawing)),
    figures: [
      for (final item in _list(o['figures'], 'figures'))
        appliedFigureFromJson(item, description: figure, keepUnknown: true),
    ],
    unmatched: [
      for (final i in _list(o['unmatched'], 'unmatched'))
        _intOrNull(i, 'unmatched') ??
            (throw const FormatException('unmatched: null')),
    ],
    // Version 1 records have none.
    rejected: [
      for (final i in o['rejected'] == null
          ? const <Object?>[]
          : _list(o['rejected'], 'rejected'))
        _intOrNull(i, 'rejected') ??
            (throw const FormatException('rejected: null')),
    ],
    unknown: _unknown(o, _appliedKeys),
  );
}

// Rows.

DrawingAnalysesCompanion storedAnalysisToRow(
        DrawingId drawing, StoredAnalysis stored) =>
    DrawingAnalysesCompanion.insert(
      drawingId: drawing.value,
      analysedAt: stored.analysedAt,
      model: stored.analysis.model,
      formatVersion: stored.analysis.formatVersion,
      language: stored.analysis.language,
      resultJson: encodeAnalysis(stored.analysis),
      appliedJson: encodeApplied(stored.applied,
          drawing: (d) => d == null ? null : encodeDrawingDescription(d),
          figure: (d) => d == null ? null : encodeFigureDescription(d)),
    );

/// The record of [row], or null if it can't be read (a broken value): such a record reads as
/// none and stays stored as it is until the drawing is analysed again. A record of a newer
/// version reads as far as it is understood ([isNewerAnalysisRecord] keeps it from being
/// rewritten; ADR-0026, plan glow-tags).
StoredAnalysis? storedAnalysisFromRow(DrawingAnalysisRow row) {
  try {
    return StoredAnalysis(
      analysis: decodeAnalysis(row.resultJson),
      analysedAt: row.analysedAt,
      applied: decodeApplied(row.appliedJson,
          drawing: decodeDrawingDescription, figure: decodeFigureDescription),
    );
  } on FormatException {
    return null;
  }
}

/// Whether [row] was written by a newer version of the app (a record version above
/// [analysisRecordVersion] in either JSON): such a record is never overwritten (architecture
/// review A8, ADR-0026). A broken value is not newer: analysing again replaces it.
bool isNewerAnalysisRecord(DrawingAnalysisRow row) =>
    isNewerRecordJson(row.resultJson, analysisRecordVersion) ||
    isNewerRecordJson(row.appliedJson, analysisRecordVersion);

/// Whether [json] is an object whose `version` is above [supported].
bool isNewerRecordJson(String json, int supported) {
  try {
    final o = jsonDecode(json);
    return o is Map<String, Object?> &&
        o['version'] is int &&
        (o['version']! as int) > supported;
  } on FormatException {
    return false;
  }
}
