// SPDX-License-Identifier: AGPL-3.0-or-later

/// The versioned storage format of a [Story] (ADR-0006): the JSON of saved stories and of the
/// story inside a `.story` bundle. Schema of version 1: `schema/story.v1.schema.json`.
///
/// Rules: every key is written and required on read (nullable ones as `null`), unknown keys are
/// rejected, no model defaults are filled in. Decoding checks shape and types only; script rules
/// belong to `validateScript`, at save and at play.
library;

import 'dart:convert';

import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../domain/story.dart';

/// Value of the envelope's `format` key.
const storyFormatId = 'kritzel-theater.story';

/// The version [encodeStory] writes and the newest one [decodeStory] reads.
const storyFormatVersion = 1;

/// Why [decodeStory] rejected a document.
enum StoryFormatProblem {
  /// Not a story document at all (not an object, or another `format`).
  notAStory,

  /// A story from a newer app version; the app needs an update to read it.
  newerVersion,

  /// A story document with a wrong shape or type.
  invalid,
}

/// Thrown by [decodeStory] at the first problem found.
final class StoryFormatException implements Exception {
  const StoryFormatException(this.problem, this.path, this.message);

  final StoryFormatProblem problem;

  /// JSON path of the offending value, e.g. `$.story.content.script.scenes[0].timeline[2].durationMs`.
  final String path;

  /// English, for logs and tests. Never contains story text.
  final String message;

  @override
  String toString() => 'StoryFormatException(${problem.name}, $path): $message';
}

/// Encodes [story] in the current storage format as a JSON value tree (for `jsonEncode`).
///
/// Throws [ArgumentError] naming the path for a value JSON or the format can't hold: a non-finite
/// number or a color outside 32-bit ARGB.
Map<String, Object?> encodeStory(Story story) => {
      'format': storyFormatId,
      'version': storyFormatVersion,
      'story': _Encoder().story(story, r'$.story'),
    };

/// Decodes a storage document as returned by `jsonDecode`, migrating older versions.
///
/// Throws [StoryFormatException] at the first problem found.
Story decodeStory(Object? json) {
  if (json is! Map<String, Object?>) {
    throw const StoryFormatException(
        StoryFormatProblem.notAStory, r'$', 'expected a JSON object');
  }
  if (json['format'] != storyFormatId) {
    throw const StoryFormatException(StoryFormatProblem.notAStory, r'$.format',
        'not a $storyFormatId document');
  }
  final version = _asInt(json['version']);
  if (version == null) {
    throw const StoryFormatException(
        StoryFormatProblem.invalid, r'$.version', 'expected an integer');
  }
  if (version > storyFormatVersion) {
    throw const StoryFormatException(StoryFormatProblem.newerVersion,
        r'$.version', 'written by a newer app version');
  }
  if (version < 1) {
    throw const StoryFormatException(
        StoryFormatProblem.invalid, r'$.version', 'expected a version >= 1');
  }
  return _Decoder().document(_migrate(json, version));
}

/// Upgrades a document of an older [version] to [storyFormatVersion], one step per version.
/// Version 2 adds its `v1 → v2` step here; the version 1 decoder then becomes the version 2 one.
Map<String, Object?> _migrate(Map<String, Object?> document, int version) =>
    document;

/// [value] as an int if it is a JSON integer or a number without fractional part, else null.
int? _asInt(Object? value) => switch (value) {
      int() => value,
      double() when value.isFinite && value == value.truncateToDouble() =>
        value.toInt(),
      _ => null,
    };

final _colorPattern = RegExp(r'^#[0-9A-Fa-f]{8}$');
final _datePattern =
    RegExp(r'^[+-]?\d{4,6}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?Z$');
final _identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

String _child(String path, String key) =>
    _identifier.hasMatch(key) ? '$path.$key' : '$path[${jsonEncode(key)}]';

// ---------------------------------------------------------------------------------------------
// Encoder

class _Encoder {
  Map<String, Object?> story(Story story, String path) => {
        'id': story.id.value,
        'title': story.title,
        'language': story.language,
        'createdAt': story.createdAt.toUtc().toIso8601String(),
        'updatedAt': story.updatedAt.toUtc().toIso8601String(),
        'tags': [...story.tags],
        'content': content(story.content, '$path.content'),
      };

  Map<String, Object?> content(StoryContent content, String path) =>
      switch (content) {
        ScriptedStory(:final script) => {
            'type': 'scripted',
            'script': this.script(script, '$path.script'),
          },
      };

  Map<String, Object?> script(StoryScript script, String path) => {
        'cast': [
          for (final (i, member) in script.cast.indexed)
            castMember(member, '$path.cast[$i]'),
        ],
        'scenes': [
          for (final (i, scene) in script.scenes.indexed)
            this.scene(scene, '$path.scenes[$i]'),
        ],
      };

  Map<String, Object?> castMember(CastMember member, String path) => {
        'id': member.id.value,
        'name': member.name,
        'figure': member.figure.id,
        'voice': {
          'pitch': number(member.voice.pitch, '$path.voice.pitch'),
          'speed': number(member.voice.speed, '$path.voice.speed'),
        },
      };

  Map<String, Object?> scene(Scene scene, String path) {
    final travel = scene.travel;
    return {
      'id': scene.id,
      'transition': transition(scene.transition),
      'backdrop': backdrop(scene.backdrop, '$path.backdrop'),
      'onStage': [
        for (final (i, placement) in scene.onStage.indexed)
          {
            'role': placement.role.value,
            'at': point(placement.at, '$path.onStage[$i].at'),
            'facing': placement.facing.name,
          },
      ],
      'travel': travel == null ? null : this.travel(travel, '$path.travel'),
      'timeline': steps(scene.timeline, '$path.timeline'),
    };
  }

  Map<String, Object?> transition(SceneTransition transition) =>
      switch (transition) {
        Cut() => {'type': 'cut'},
        Fade(:final duration) => {
            'type': 'fade',
            'durationMs': duration.inMilliseconds,
          },
        Curtain(:final duration) => {
            'type': 'curtain',
            'durationMs': duration.inMilliseconds,
          },
        Pan(:final toward, :final duration) => {
            'type': 'pan',
            'toward': toward.name,
            'durationMs': duration.inMilliseconds,
          },
      };

  Map<String, Object?> backdrop(Backdrop backdrop, String path) =>
      switch (backdrop) {
        ImageBackdrop(:final drawing) => {
            'type': 'image',
            'drawing': drawing.id,
          },
        CanvasBackdrop(:final fill, :final items) => {
            'type': 'canvas',
            'fill': this.fill(fill, '$path.fill'),
            'items': [
              for (final (i, item) in items.indexed)
                {
                  'figure': item.figure.id,
                  'at': point(item.at, '$path.items[$i].at'),
                  'scale': number(item.scale, '$path.items[$i].scale'),
                  'facing': item.facing.name,
                },
            ],
          },
      };

  Map<String, Object?> fill(Fill fill, String path) => switch (fill) {
        SolidFill(:final argb) => {
            'type': 'solid',
            'color': color(argb, '$path.color'),
          },
        GradientFill(:final topArgb, :final bottomArgb) => {
            'type': 'gradient',
            'top': color(topArgb, '$path.top'),
            'bottom': color(bottomArgb, '$path.bottom'),
          },
      };

  Map<String, Object?> travel(Travel travel, String path) => {
        'tile': backdrop(travel.tile, '$path.tile'),
        'screens': travel.screens,
        'toward': travel.toward.name,
        'durationMs': travel.duration.inMilliseconds,
        'during': steps(travel.during, '$path.during'),
      };

  List<Object?> steps(List<TimelineStep> steps, String path) => [
        for (final (i, s) in steps.indexed) step(s, '$path[$i]'),
      ];

  Map<String, Object?> step(TimelineStep step, String path) => switch (step) {
        SayStep(:final speaker, :final text, :final recording) => {
            'type': 'say',
            'speaker': switch (speaker) {
              Narrator() => {'type': 'narrator'},
              RoleSpeaker(:final role) => {'type': 'role', 'role': role.value},
            },
            'text': text,
            'recording': recording?.id,
          },
        EnterStep(:final role, :final to, :final from, :final duration) => {
            'type': 'enter',
            'role': role.value,
            'to': point(to, '$path.to'),
            'from': from.name,
            'durationMs': duration.inMilliseconds,
          },
        ExitStep(:final role, :final toward, :final duration) => {
            'type': 'exit',
            'role': role.value,
            'toward': toward.name,
            'durationMs': duration.inMilliseconds,
          },
        MoveStep(:final role, :final to, :final duration) => {
            'type': 'move',
            'role': role.value,
            'to': point(to, '$path.to'),
            'durationMs': duration.inMilliseconds,
          },
        WaitStep(:final duration) => {
            'type': 'wait',
            'durationMs': duration.inMilliseconds,
          },
        BounceStep(:final role, :final times, :final duration) => {
            'type': 'bounce',
            'role': role.value,
            'times': times,
            'durationMs': duration.inMilliseconds,
          },
        WiggleStep(:final role, :final duration) => {
            'type': 'wiggle',
            'role': role.value,
            'durationMs': duration.inMilliseconds,
          },
        SpinStep(:final role, :final turns, :final duration) => {
            'type': 'spin',
            'role': role.value,
            'turns': turns,
            'durationMs': duration.inMilliseconds,
          },
        FlipStep(:final role, :final duration) => {
            'type': 'flip',
            'role': role.value,
            'durationMs': duration.inMilliseconds,
          },
        ScaleStep(:final role, :final factor, :final duration) => {
            'type': 'scale',
            'role': role.value,
            'factor': number(factor, '$path.factor'),
            'durationMs': duration.inMilliseconds,
          },
        TogetherStep(:final steps) => {
            'type': 'together',
            'steps': this.steps(steps, '$path.steps'),
          },
      };

  Map<String, Object?> point(StagePoint point, String path) => {
        'x': number(point.x, '$path.x'),
        'y': number(point.y, '$path.y'),
      };

  double number(double value, String path) {
    if (!value.isFinite) {
      throw ArgumentError.value(
          value, path, 'JSON cannot hold a non-finite number');
    }
    return value;
  }

  String color(int argb, String path) {
    if (argb < 0 || argb > 0xFFFFFFFF) {
      throw ArgumentError.value(argb, path, 'not a 32-bit ARGB color');
    }
    return '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';
  }
}

// ---------------------------------------------------------------------------------------------
// Decoder (version 1)

Never _invalid(String path, String message) =>
    throw StoryFormatException(StoryFormatProblem.invalid, path, message);

/// A JSON object whose keys have been checked against the expected ones.
extension type const _Object._(({Map<String, Object?> map, String path}) _) {
  Object? operator [](String key) => _.map[key];

  String at(String key) => '${_.path}.$key';
}

class _Decoder {
  Story document(Map<String, Object?> json) {
    final doc = object(json, r'$', const ['format', 'version', 'story']);
    return story(doc['story'], doc.at('story'));
  }

  Story story(Object? json, String path) {
    final o = object(json, path, const [
      'id',
      'title',
      'language',
      'createdAt',
      'updatedAt',
      'tags',
      'content',
    ]);
    return Story(
      id: StoryId(string(o['id'], o.at('id'))),
      title: string(o['title'], o.at('title')),
      language: string(o['language'], o.at('language')),
      createdAt: date(o['createdAt'], o.at('createdAt')),
      updatedAt: date(o['updatedAt'], o.at('updatedAt')),
      tags: list(o['tags'], o.at('tags'), string),
      content: content(o['content'], o.at('content')),
    );
  }

  StoryContent content(Object? json, String path) {
    // One variant today; a new StoryContent kind adds its own.
    final (_, o) = variant(json, path, const {
      'scripted': ['script'],
    });
    return ScriptedStory(script(o['script'], o.at('script')));
  }

  StoryScript script(Object? json, String path) {
    final o = object(json, path, const ['cast', 'scenes']);
    return StoryScript(
      cast: list(o['cast'], o.at('cast'), castMember),
      scenes: list(o['scenes'], o.at('scenes'), scene),
    );
  }

  CastMember castMember(Object? json, String path) {
    final o = object(json, path, const ['id', 'name', 'figure', 'voice']);
    final voice = object(o['voice'], o.at('voice'), const ['pitch', 'speed']);
    return CastMember(
      id: RoleId(string(o['id'], o.at('id'))),
      name: string(o['name'], o.at('name')),
      figure: FigureRef(string(o['figure'], o.at('figure'))),
      voice: Voice(
        pitch: number(voice['pitch'], voice.at('pitch')),
        speed: number(voice['speed'], voice.at('speed')),
      ),
    );
  }

  Scene scene(Object? json, String path) {
    final o = object(json, path, const [
      'id',
      'transition',
      'backdrop',
      'onStage',
      'travel',
      'timeline',
    ]);
    final travel = o['travel'];
    return Scene(
      id: string(o['id'], o.at('id')),
      transition: transition(o['transition'], o.at('transition')),
      backdrop: backdrop(o['backdrop'], o.at('backdrop')),
      onStage: list(o['onStage'], o.at('onStage'), placement),
      travel: travel == null ? null : this.travel(travel, o.at('travel')),
      timeline: list(o['timeline'], o.at('timeline'), step),
    );
  }

  SceneTransition transition(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'cut': [],
      'fade': ['durationMs'],
      'curtain': ['durationMs'],
      'pan': ['toward', 'durationMs'],
    });
    return switch (type) {
      'cut' => const Cut(),
      'fade' => Fade(duration: duration(o['durationMs'], o.at('durationMs'))),
      'curtain' =>
        Curtain(duration: duration(o['durationMs'], o.at('durationMs'))),
      _ => Pan(
          toward: side(o['toward'], o.at('toward')),
          duration: duration(o['durationMs'], o.at('durationMs')),
        ),
    };
  }

  Backdrop backdrop(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'image': ['drawing'],
      'canvas': ['fill', 'items'],
    });
    return switch (type) {
      'image' =>
        ImageBackdrop(DrawingRef(string(o['drawing'], o.at('drawing')))),
      _ => CanvasBackdrop(
          fill: fill(o['fill'], o.at('fill')),
          items: list(o['items'], o.at('items'), backdropItem),
        ),
    };
  }

  Fill fill(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'solid': ['color'],
      'gradient': ['top', 'bottom'],
    });
    return switch (type) {
      'solid' => SolidFill(color(o['color'], o.at('color'))),
      _ => GradientFill(
          topArgb: color(o['top'], o.at('top')),
          bottomArgb: color(o['bottom'], o.at('bottom')),
        ),
    };
  }

  BackdropItem backdropItem(Object? json, String path) {
    final o = object(json, path, const ['figure', 'at', 'scale', 'facing']);
    return BackdropItem(
      figure: FigureRef(string(o['figure'], o.at('figure'))),
      at: point(o['at'], o.at('at')),
      scale: number(o['scale'], o.at('scale')),
      facing: facing(o['facing'], o.at('facing')),
    );
  }

  Placement placement(Object? json, String path) {
    final o = object(json, path, const ['role', 'at', 'facing']);
    return Placement(
      role: RoleId(string(o['role'], o.at('role'))),
      at: point(o['at'], o.at('at')),
      facing: facing(o['facing'], o.at('facing')),
    );
  }

  Travel travel(Object? json, String path) {
    final o = object(json, path,
        const ['tile', 'screens', 'toward', 'durationMs', 'during']);
    return Travel(
      tile: backdrop(o['tile'], o.at('tile')),
      screens: integer(o['screens'], o.at('screens')),
      toward: side(o['toward'], o.at('toward')),
      duration: duration(o['durationMs'], o.at('durationMs')),
      during: list(o['during'], o.at('during'), step),
    );
  }

  TimelineStep step(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'say': ['speaker', 'text', 'recording'],
      'enter': ['role', 'to', 'from', 'durationMs'],
      'exit': ['role', 'toward', 'durationMs'],
      'move': ['role', 'to', 'durationMs'],
      'wait': ['durationMs'],
      'bounce': ['role', 'times', 'durationMs'],
      'wiggle': ['role', 'durationMs'],
      'spin': ['role', 'turns', 'durationMs'],
      'flip': ['role', 'durationMs'],
      'scale': ['role', 'factor', 'durationMs'],
      'together': ['steps'],
    });
    RoleId role() => RoleId(string(o['role'], o.at('role')));
    Duration ms() => duration(o['durationMs'], o.at('durationMs'));
    switch (type) {
      case 'say':
        final speaker = this.speaker(o['speaker'], o.at('speaker'));
        final text = string(o['text'], o.at('text'));
        final recording = o['recording'];
        return SayStep(speaker, text,
            recording: recording == null
                ? null
                : MediaRef(string(recording, o.at('recording'))));
      case 'enter':
        final r = role();
        final to = point(o['to'], o.at('to'));
        return EnterStep(r, to,
            from: side(o['from'], o.at('from')), duration: ms());
      case 'exit':
        final r = role();
        return ExitStep(r,
            toward: side(o['toward'], o.at('toward')), duration: ms());
      case 'move':
        final r = role();
        return MoveStep(r, point(o['to'], o.at('to')), duration: ms());
      case 'wait':
        return WaitStep(ms());
      case 'bounce':
        final r = role();
        return BounceStep(r,
            times: integer(o['times'], o.at('times')), duration: ms());
      case 'wiggle':
        return WiggleStep(role(), duration: ms());
      case 'spin':
        final r = role();
        return SpinStep(r,
            turns: integer(o['turns'], o.at('turns')), duration: ms());
      case 'flip':
        return FlipStep(role(), duration: ms());
      case 'scale':
        final r = role();
        return ScaleStep(r, number(o['factor'], o.at('factor')),
            duration: ms());
      default:
        return TogetherStep(list(o['steps'], o.at('steps'), step));
    }
  }

  Speaker speaker(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'narrator': [],
      'role': ['role'],
    });
    return switch (type) {
      'narrator' => const Narrator(),
      _ => RoleSpeaker(RoleId(string(o['role'], o.at('role')))),
    };
  }

  StagePoint point(Object? json, String path) {
    final o = object(json, path, const ['x', 'y']);
    return StagePoint(number(o['x'], o.at('x')), number(o['y'], o.at('y')));
  }

  // --- Shapes and scalars ---

  /// [json] as an object with exactly [keys]: a missing key fails at its path, then an unknown
  /// key at its path.
  _Object object(Object? json, String path, List<String> keys) {
    if (json is! Map<String, Object?>) _invalid(path, 'expected an object');
    for (final key in keys) {
      if (!json.containsKey(key)) _invalid('$path.$key', 'missing key');
    }
    for (final key in json.keys) {
      if (!keys.contains(key)) _invalid(_child(path, key), 'unknown key');
    }
    return _Object._((map: json, path: path));
  }

  /// [json] as an object with a `"type"` discriminator naming one of [variants], each with its
  /// other keys. Returns the type and the checked object.
  (String, _Object) variant(
      Object? json, String path, Map<String, List<String>> variants) {
    if (json is! Map<String, Object?>) _invalid(path, 'expected an object');
    if (!json.containsKey('type')) _invalid('$path.type', 'missing key');
    final type = json['type'];
    if (type is! String) _invalid('$path.type', 'expected a string');
    final keys = variants[type];
    if (keys == null) _invalid('$path.type', 'unknown type');
    return (type, object(json, path, ['type', ...keys]));
  }

  List<T> list<T>(
      Object? json, String path, T Function(Object? json, String path) item) {
    if (json is! List<Object?>) _invalid(path, 'expected an array');
    return [for (final (i, e) in json.indexed) item(e, '$path[$i]')];
  }

  String string(Object? json, String path) =>
      json is String ? json : _invalid(path, 'expected a string');

  double number(Object? json, String path) =>
      json is num ? json.toDouble() : _invalid(path, 'expected a number');

  int integer(Object? json, String path) =>
      _asInt(json) ?? _invalid(path, 'expected an integer');

  Duration duration(Object? json, String path) =>
      Duration(milliseconds: integer(json, path));

  int color(Object? json, String path) {
    if (json is! String || !_colorPattern.hasMatch(json)) {
      _invalid(path, 'expected a color #AARRGGBB');
    }
    return int.parse(json.substring(1), radix: 16);
  }

  DateTime date(Object? json, String path) {
    final parsed = json is String && _datePattern.hasMatch(json)
        ? DateTime.tryParse(json)
        : null;
    if (parsed == null || !parsed.isUtc) {
      _invalid(path, 'expected an ISO 8601 UTC date ending in Z');
    }
    return parsed;
  }

  Facing facing(Object? json, String path) => switch (json) {
        'left' => Facing.left,
        'right' => Facing.right,
        _ => _invalid(path, 'expected "left" or "right"'),
      };

  StageSide side(Object? json, String path) => switch (json) {
        'left' => StageSide.left,
        'right' => StageSide.right,
        _ => _invalid(path, 'expected "left" or "right"'),
      };
}
