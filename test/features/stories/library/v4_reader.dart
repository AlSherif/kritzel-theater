// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show StoryFormatException, StoryFormatProblem;

/// How an app of story format v4 reads a document of a newer version and writes it back: the
/// v4 decoder and encoder of `story_storage_codec.dart` as of `7cdfa04` (the last v4 commit),
/// frozen at the JSON level for the test of Decision 11 of plan script-format-v5 (a v4 app opens
/// a v5 story). Its key lists, step types and enum values are v4's and must not follow later
/// versions. It reads like the v4 decoder (every v4 key required, unknown keys kept, an unknown
/// step or a known step that doesn't read kept opaque, version > 4 read as far as understood)
/// and returns what the v4 encoder writes: v4's keys in v4's order, then the unknown keys as
/// read.
V4Read readAsV4(Object? json) {
  if (json is! Map<String, Object?> ||
      json['format'] != 'kritzel-theater.story') {
    throw const StoryFormatException(
        StoryFormatProblem.notAStory, r'$', 'not a story');
  }
  final version = json['version'];
  if (version is! int || version <= 4) {
    throw ArgumentError.value(version, 'version', 'not newer than 4');
  }
  final reader = _V4Reader();
  try {
    final doc = reader.object(json, r'$', const ['format', 'version', 'story']);
    return V4Read(
      {
        'format': json['format'],
        'version': version,
        'story': reader.story(doc.map['story'], r'$.story'),
        ...doc.extras,
      },
      reader.transitions,
      reader.opaque,
    );
  } on StoryFormatException catch (e) {
    throw StoryFormatException(StoryFormatProblem.newerVersion, e.path,
        'written by a newer app version: ${e.message}');
  }
}

/// What a v4 app made of a newer document.
class V4Read {
  V4Read(this.written, this.transitions, this.opaque);

  /// The document as the v4 app writes it back (never downgraded).
  final Map<String, Object?> written;

  /// Each scene's transition as the v4 app plays it: its type and length in ms (null for a cut).
  final List<(String, int?)> transitions;

  /// The steps it keeps opaque (skipped when it plays), as read.
  final List<Map<String, Object?>> opaque;
}

// --- v4's tables (frozen) ---

const _stepTypes = {
  'say': ['speaker', 'text', 'recording'],
  'enter': ['role', 'to', 'from', 'scale', 'durationMs'],
  'exit': ['role', 'toward', 'durationMs'],
  'move': ['role', 'to', 'durationMs'],
  'wait': ['durationMs'],
  'bounce': ['role', 'times', 'durationMs'],
  'wiggle': ['role', 'durationMs'],
  'spin': ['role', 'turns', 'durationMs'],
  'flip': ['role', 'durationMs'],
  'scale': ['role', 'factor', 'durationMs'],
  'figureEffect': ['role', 'kind', 'strength', 'direction', 'durationMs'],
  'transform': ['role', 'to', 'look', 'durationMs'],
  'stageEffect': [
    'kind',
    'target',
    'intensity',
    'colour',
    'at',
    'direction',
    'durationMs',
  ],
  'stageEffectEnd': ['kind'],
  'together': ['steps'],
};

const _origins = ['madeHere', 'imported', 'demo'];
const _facings = ['left', 'right', 'asDrawn'];
const _directions = ['left', 'right', 'up', 'down'];
const _sides = ['left', 'right'];
const _figureEffects = [
  'bow',
  'stretch',
  'squash',
  'tilt',
  'shake',
  'wobble',
  'hop',
  'fallOver',
  'grow',
  'shrink',
  'rest',
];
const _transformLooks = ['sparkle', 'spin', 'none'];
const _stageEffects = [
  'sparkle',
  'night',
  'day',
  'light',
  'rain',
  'wind',
  'clouds',
  'snow',
];
final _colorPattern = RegExp(r'^#[0-9A-Fa-f]{8}$');
final _datePattern =
    RegExp(r'^[+-]?\d{4,6}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?Z$');
final _markPattern = RegExp(r'^[a-z][a-z0-9]*(-[a-z0-9]+)*$');

Never _invalid(String path, String message) =>
    throw StoryFormatException(StoryFormatProblem.invalid, path, message);

typedef _Read = Object? Function(Object? json, String path);

/// An object with its v4 keys checked.
class _Checked {
  _Checked(this.map, this.keys);

  final Map<String, Object?> map;
  final List<String> keys;

  Map<String, Object?> get extras => {
        for (final MapEntry(:key, :value) in map.entries)
          if (!keys.contains(key)) key: value,
      };
}

class _V4Reader {
  final transitions = <(String, int?)>[];
  final opaque = <Map<String, Object?>>[];

  _Checked object(Object? json, String path, List<String> keys) {
    if (json is! Map<String, Object?>) _invalid(path, 'expected an object');
    for (final key in keys) {
      if (!json.containsKey(key)) _invalid('$path.$key', 'missing key');
    }
    return _Checked(json, keys);
  }

  (String, _Checked) variant(
      Object? json, String path, Map<String, List<String>> variants) {
    if (json is! Map<String, Object?>) _invalid(path, 'expected an object');
    final type = json['type'];
    if (type is! String) _invalid('$path.type', 'expected a string');
    final keys = variants[type];
    if (keys == null) _invalid('$path.type', 'unknown type');
    return (type, object(json, path, ['type', ...keys]));
  }

  /// The v4 encoding of [o]: its keys read by [read] in v4's order, then its unknown keys.
  Map<String, Object?> write(
          _Checked o, String path, Map<String, _Read> read) =>
      {
        for (final key in o.keys)
          key: (read[key] ?? _same)(o.map[key], '$path.$key'),
        ...o.extras,
      };

  static Object? _same(Object? json, String path) => json;

  Map<String, Object?> story(Object? json, String path) {
    final o = object(json, path, const [
      'id',
      'title',
      'language',
      'createdAt',
      'updatedAt',
      'tags',
      'marks',
      'sources',
      'origin',
      'basedOn',
      'brief',
      'content',
    ]);
    return write(o, path, {
      'id': string,
      'title': string,
      'language': string,
      'createdAt': date,
      'updatedAt': date,
      'tags': list(string),
      'marks': marks,
      'sources': list(string),
      'origin': enumOf(_origins),
      'basedOn': nullable(string),
      'brief': nullable(brief),
      'content': content,
    });
  }

  Object? marks(Object? json, String path) {
    final seen = <String>{};
    final marks = list((json, path) {
      final name = string(json, path) as String;
      if (name.length > 32 || !_markPattern.hasMatch(name)) {
        _invalid(path, 'not a well-formed mark');
      }
      if (!seen.add(name)) _invalid(path, 'duplicate mark');
      return name;
    })(json, path) as List<Object?>;
    if (marks.length > 16) _invalid(path, 'more than 16 marks');
    // Written sorted by name.
    return [...marks]..sort((a, b) => (a as String).compareTo(b as String));
  }

  Object? brief(Object? json, String path) {
    final o = object(json, path, const [
      'prompt',
      'ownLines',
      'tone',
      'genre',
      'seed',
      'stageSets',
      'figures',
    ]);
    return write(o, path, {
      'prompt': nullable(string),
      'ownLines': list(string),
      'tone': nullable(string),
      'genre': nullable(string),
      'seed': nullable(string),
      'stageSets': list(string),
      'figures': list(string),
    });
  }

  Object? content(Object? json, String path) {
    final (_, o) = variant(json, path, const {
      'scripted': ['script'],
    });
    return write(o, path, {'script': script});
  }

  Object? script(Object? json, String path) {
    final o = object(json, path, const ['mood', 'style', 'cast', 'scenes']);
    // An unknown mood or style plays as the default and is written back as read.
    return write(o, path, {
      'mood': string,
      'style': string,
      'cast': list(castMember),
      'scenes': list(scene),
    });
  }

  Object? castMember(Object? json, String path) {
    final o = object(json, path, const ['id', 'name', 'figure', 'voice']);
    return write(o, path, {
      'id': string,
      'name': string,
      'figure': string,
      'voice': (json, path) => write(
          object(json, path, const ['pitch', 'speed']),
          path,
          {'pitch': number, 'speed': number}),
    });
  }

  Object? scene(Object? json, String path) {
    final o = object(json, path, const [
      'id',
      'transition',
      'backdrop',
      'onStage',
      'travel',
      'timeline',
      'stageWish',
    ]);
    return write(o, path, {
      'id': string,
      'transition': transition,
      'backdrop': backdrop,
      'onStage': list(placement),
      'travel': nullable(travel),
      'timeline': list(step),
      'stageWish': nullable(string),
    });
  }

  Object? transition(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'cut': [],
      'fade': ['durationMs'],
      'curtain': ['durationMs'],
      'pan': ['toward', 'durationMs'],
    });
    final written = write(o, path, {
      'durationMs': integer,
      'toward': enumOf(_directions),
    });
    transitions.add((type, written['durationMs'] as int?));
    return written;
  }

  Object? backdrop(Object? json, String path) {
    final (_, o) = variant(json, path, const {
      'image': ['drawing'],
      'screen': ['screen'],
      'canvas': ['fill', 'items'],
    });
    return write(o, path, {
      'drawing': string,
      'screen': string,
      'fill': fill,
      'items': list((json, path) => write(
              object(json, path, const ['figure', 'at', 'scale', 'facing']),
              path, {
            'figure': string,
            'at': point,
            'scale': number,
            'facing': enumOf(_facings),
          })),
    });
  }

  Object? fill(Object? json, String path) {
    final (_, o) = variant(json, path, const {
      'solid': ['color'],
      'gradient': ['top', 'bottom'],
    });
    return write(o, path, {'color': color, 'top': color, 'bottom': color});
  }

  Object? placement(Object? json, String path) => write(
          object(json, path, const ['role', 'at', 'facing', 'scale', 'figure']),
          path, {
        'role': string,
        'at': point,
        'facing': enumOf(_facings),
        'scale': number,
        'figure': nullable(string),
      });

  Object? travel(Object? json, String path) => write(
          object(json, path, const [
            'tile',
            'screens',
            'toward',
            'durationMs',
            'travellers',
            'during',
          ]),
          path,
          {
            'tile': backdrop,
            'screens': integer,
            'toward': enumOf(_directions),
            'durationMs': integer,
            'travellers': list(string),
            'during': list(step),
          });

  /// An unknown step, or a known one that doesn't read (a newer document), is kept as read.
  Object? step(Object? json, String path) {
    if (json is Map<String, Object?>) {
      final type = json['type'];
      if (type is String && !_stepTypes.containsKey(type)) {
        opaque.add(json);
        return json;
      }
      final transitionsBefore = transitions.length;
      final opaqueBefore = opaque.length;
      try {
        return _knownStep(json, path);
      } on StoryFormatException {
        transitions.length = transitionsBefore;
        opaque.length = opaqueBefore;
        opaque.add(json);
        return json;
      }
    }
    return _knownStep(json, path);
  }

  Object? _knownStep(Object? json, String path) {
    final (type, o) = variant(json, path, _stepTypes);
    return write(o, path, {
      'speaker': speaker,
      'text': string,
      'recording': nullable(string),
      'role': string,
      'to': type == 'transform' ? string : point,
      'from': enumOf(_directions),
      'toward': enumOf(_directions),
      'scale': number,
      'durationMs': type == 'stageEffect' ? nullable(integer) : integer,
      'times': integer,
      'turns': integer,
      'factor': number,
      'kind': switch (type) {
        'figureEffect' => enumOf(_figureEffects),
        'stageEffectEnd' => nullable(enumOf(_stageEffects)),
        _ => enumOf(_stageEffects),
      },
      'strength': number,
      'direction':
          type == 'figureEffect' ? nullable(enumOf(_sides)) : nullable(number),
      'look': enumOf(_transformLooks),
      'target': nullable(string),
      'intensity': number,
      'colour': nullable(color),
      'at': nullable(point),
      'steps': list(step),
    });
  }

  Object? speaker(Object? json, String path) {
    final (_, o) = variant(json, path, const {
      'narrator': [],
      'role': ['role'],
    });
    return write(o, path, {'role': string});
  }

  Object? point(Object? json, String path) => write(
      object(json, path, const ['x', 'y']), path, {'x': number, 'y': number});

  // --- Scalars ---

  Object? string(Object? json, String path) =>
      json is String ? json : _invalid(path, 'expected a string');

  Object? number(Object? json, String path) =>
      json is num ? json : _invalid(path, 'expected a number');

  Object? integer(Object? json, String path) => switch (json) {
        int() => json,
        double() when json == json.roundToDouble() && json.isFinite =>
          json.toInt(),
        _ => _invalid(path, 'expected an integer'),
      };

  Object? color(Object? json, String path) {
    if (json is! String || !_colorPattern.hasMatch(json)) {
      _invalid(path, 'expected a color #AARRGGBB');
    }
    return json.toUpperCase();
  }

  Object? date(Object? json, String path) {
    final parsed = json is String && _datePattern.hasMatch(json)
        ? DateTime.tryParse(json)
        : null;
    if (parsed == null || !parsed.isUtc) {
      _invalid(path, 'expected an ISO 8601 UTC date ending in Z');
    }
    return parsed.toIso8601String();
  }

  _Read enumOf(List<String> values) => (json, path) => values.contains(json)
      ? json
      : _invalid(path, 'expected one of ${values.join(', ')}');

  _Read nullable(_Read read) =>
      (json, path) => json == null ? null : read(json, path);

  _Read list(_Read item) => (json, path) {
        if (json is! List<Object?>) _invalid(path, 'expected an array');
        return [for (final (i, e) in json.indexed) item(e, '$path[$i]')];
      };
}
