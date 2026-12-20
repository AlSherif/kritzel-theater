// SPDX-License-Identifier: AGPL-3.0-or-later

/// The versioned storage format of a [Story] (ADR-0006, ADR-0022, ADR-0026): the JSON of saved
/// stories and of the story inside a `.story` bundle. Schemas: `schema/story.v4.schema.json`
/// (written now), `schema/story.v3.schema.json`, `v2` and `v1` (read through the migrations
/// v1 → v2 → v3 → v4).
///
/// Rules: every known key is written and required on read (nullable ones as `null`), no model
/// defaults are filled in. From version 4 on (ADR-0026) an unknown key is kept in its object's
/// `extras` and written back unchanged, a step of an unknown type is kept as an [OpaqueStep],
/// system marks are open words, and an unknown mood or style plays as the default and is
/// written back as read; documents of versions 1 to 3 are read as strictly as before (an unknown
/// key or value is rejected). A document of a newer version is read as far as this version
/// understands it ([Story.newerFormatVersion]): a known step that doesn't read becomes an
/// [OpaqueStep], anything else that doesn't read rejects it as [StoryFormatProblem.newerVersion].
/// Decoding checks shape and types only; script rules belong to `validateScript`, at save and
/// at play.
library;

import 'dart:convert';

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../../stage_sets/stage_sets.dart' show StageSetId;
import '../domain/story.dart';

/// Value of the envelope's `format` key.
const storyFormatId = 'kritzel-theater.story';

/// The version [encodeStory] writes and the newest one [decodeStory] reads.
const storyFormatVersion = 4;

/// Why [decodeStory] rejected a document.
enum StoryFormatProblem {
  /// Not a story document at all (not an object, or another `format`).
  notAStory,

  /// A story from a newer app version whose known parts don't read here; the app needs an
  /// update to read it.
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
///
/// A story of a newer version ([Story.newerFormatVersion]) is written with that version, never
/// downgraded (ADR-0026).
Map<String, Object?> encodeStory(Story story) => _withExtras({
      'format': storyFormatId,
      'version': story.newerFormatVersion ?? storyFormatVersion,
      'story': _Encoder().story(story, r'$.story'),
    }, story.documentExtras);

/// [known] followed by the [extras] whose keys it doesn't hold.
Map<String, Object?> _withExtras(
        Map<String, Object?> known, JsonExtras extras) =>
    extras.isEmpty
        ? known
        : {
            ...known,
            for (final MapEntry(:key, :value) in extras.values.entries)
              if (!known.containsKey(key)) key: value,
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
  if (version < 1) {
    throw const StoryFormatException(
        StoryFormatProblem.invalid, r'$.version', 'expected a version >= 1');
  }
  if (version > storyFormatVersion) {
    // Read as far as this version understands it (ADR-0026, rule 2).
    try {
      return _Decoder(strict: false, newerVersion: version).document(json);
    } on StoryFormatException catch (e) {
      throw StoryFormatException(StoryFormatProblem.newerVersion, e.path,
          'written by a newer app version: ${e.message}');
    }
  }
  return _Decoder(strict: version < 4, newerVersion: null)
      .document(_migrate(json, version));
}

/// Upgrades a document of an older [version] to [storyFormatVersion], one step per version.
Map<String, Object?> _migrate(Map<String, Object?> document, int version) {
  var migrated = document;
  if (version < 2) migrated = _V1ToV2().document(migrated);
  if (version < 3) migrated = _V2ToV3().document(migrated);
  // v3 → v4 (ADR-0026) changes only the version: v4 adds no key, it keeps unknown ones.
  if (version < 4) migrated = {...migrated, 'version': 4};
  return migrated;
}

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
  Map<String, Object?> story(Story story, String path) => _withExtras({
        'id': story.id.value,
        'title': story.title,
        'language': story.language,
        'createdAt': story.createdAt.toUtc().toIso8601String(),
        'updatedAt': story.updatedAt.toUtc().toIso8601String(),
        'tags': [...story.tags],
        'marks': [for (final mark in SystemMark.sorted(story.marks)) mark.name],
        'sources': [for (final source in story.sources) source.id],
        'origin': story.origin.name,
        'basedOn': story.basedOn?.value,
        'brief': switch (story.brief) {
          null => null,
          final brief => this.brief(brief),
        },
        'content': content(story.content, '$path.content'),
      }, story.extras);

  Map<String, Object?> brief(StoryBrief brief) => _withExtras({
        'prompt': brief.prompt,
        'ownLines': [...brief.ownLines],
        'tone': brief.tone,
        'genre': brief.genre,
        'seed': brief.seed,
        'stageSets': [for (final set in brief.stageSets) set.value],
        'figures': [for (final figure in brief.figures) figure.id],
      }, brief.extras);

  Map<String, Object?> content(StoryContent content, String path) =>
      switch (content) {
        ScriptedStory(:final script, :final extras) => _withExtras({
            'type': 'scripted',
            'script': this.script(script, '$path.script'),
          }, extras),
      };

  Map<String, Object?> script(StoryScript script, String path) => _withExtras({
        // An unknown mood or style read from a v4 document plays as the default and is
        // written back as read (ADR-0026, rule 2a).
        'mood': switch (script.extras['mood']) {
          final String raw when script.mood == StoryMood.cheerful => raw,
          _ => script.mood.name,
        },
        'style': switch (script.extras['style']) {
          final String raw when script.style == StoryStyle.paper => raw,
          _ => script.style.name,
        },
        'cast': [
          for (final (i, member) in script.cast.indexed)
            castMember(member, '$path.cast[$i]'),
        ],
        'scenes': [
          for (final (i, scene) in script.scenes.indexed)
            this.scene(scene, '$path.scenes[$i]'),
        ],
      }, script.extras);

  Map<String, Object?> castMember(CastMember member, String path) =>
      _withExtras({
        'id': member.id.value,
        'name': member.name,
        'figure': member.figure.id,
        'voice': _withExtras({
          'pitch': number(member.voice.pitch, '$path.voice.pitch'),
          'speed': number(member.voice.speed, '$path.voice.speed'),
        }, member.voice.extras),
      }, member.extras);

  Map<String, Object?> scene(Scene scene, String path) {
    final travel = scene.travel;
    return _withExtras({
      'id': scene.id,
      'transition': transition(scene.transition),
      'backdrop': backdrop(scene.backdrop, '$path.backdrop'),
      'onStage': [
        for (final (i, placement) in scene.onStage.indexed)
          _withExtras({
            'role': placement.role.value,
            'at': point(placement.at, '$path.onStage[$i].at'),
            'facing': placement.facing.name,
            'scale': number(placement.scale, '$path.onStage[$i].scale'),
            'figure': placement.figure?.id,
          }, placement.extras),
      ],
      'travel': travel == null ? null : this.travel(travel, '$path.travel'),
      'timeline': steps(scene.timeline, '$path.timeline'),
      'stageWish': scene.stageWish,
    }, scene.extras);
  }

  Map<String, Object?> transition(SceneTransition transition) =>
      _withExtras(_transition(transition), transition.extras);

  Map<String, Object?> _transition(SceneTransition transition) =>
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
      _withExtras(_backdrop(backdrop, path), backdrop.extras);

  Map<String, Object?> _backdrop(Backdrop backdrop, String path) =>
      switch (backdrop) {
        ImageBackdrop(:final drawing) => {
            'type': 'image',
            'drawing': drawing.id,
          },
        ScreenBackdrop(:final screen) => {
            'type': 'screen',
            'screen': screen.id,
          },
        CanvasBackdrop(:final fill, :final items) => {
            'type': 'canvas',
            'fill': this.fill(fill, '$path.fill'),
            'items': [
              for (final (i, item) in items.indexed)
                _withExtras({
                  'figure': item.figure.id,
                  'at': point(item.at, '$path.items[$i].at'),
                  'scale': number(item.scale, '$path.items[$i].scale'),
                  'facing': item.facing.name,
                }, item.extras),
            ],
          },
      };

  Map<String, Object?> fill(Fill fill, String path) =>
      _withExtras(_fill(fill, path), fill.extras);

  Map<String, Object?> _fill(Fill fill, String path) => switch (fill) {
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

  Map<String, Object?> travel(Travel travel, String path) => _withExtras({
        'tile': backdrop(travel.tile, '$path.tile'),
        'screens': travel.screens,
        'toward': travel.toward.name,
        'durationMs': travel.duration.inMilliseconds,
        'travellers': [for (final role in travel.travellers) role.value],
        'during': steps(travel.during, '$path.during'),
      }, travel.extras);

  List<Object?> steps(List<TimelineStep> steps, String path) => [
        for (final (i, s) in steps.indexed) step(s, '$path[$i]'),
      ];

  Map<String, Object?> step(TimelineStep step, String path) => switch (step) {
        // Kept as read (ADR-0026, rule 3).
        OpaqueStep(:final json) => {...json.values},
        _ => _withExtras(_step(step, path), step.extras),
      };

  Map<String, Object?> _step(TimelineStep step, String path) => switch (step) {
        SayStep(:final speaker, :final text, :final recording) => {
            'type': 'say',
            'speaker': _withExtras(
                switch (speaker) {
                  Narrator() => {'type': 'narrator'},
                  RoleSpeaker(:final role) => {
                      'type': 'role',
                      'role': role.value
                    },
                },
                speaker.extras),
            'text': text,
            'recording': recording?.id,
          },
        EnterStep(
          :final role,
          :final to,
          :final from,
          :final scale,
          :final duration
        ) =>
          {
            'type': 'enter',
            'role': role.value,
            'to': point(to, '$path.to'),
            'from': from.name,
            'scale': number(scale, '$path.scale'),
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
        FigureEffectStep(
          :final role,
          :final kind,
          :final strength,
          :final direction,
          :final duration
        ) =>
          {
            'type': 'figureEffect',
            'role': role.value,
            'kind': kind.name,
            'strength': number(strength, '$path.strength'),
            'direction': direction?.name,
            'durationMs': duration.inMilliseconds,
          },
        TransformStep(:final role, :final to, :final look, :final duration) => {
            'type': 'transform',
            'role': role.value,
            'to': to.id,
            'look': look.name,
            'durationMs': duration.inMilliseconds,
          },
        StageEffectStep(
          :final kind,
          :final target,
          :final intensity,
          :final colour,
          :final at,
          :final direction,
          :final duration
        ) =>
          {
            'type': 'stageEffect',
            'kind': kind.name,
            'target': target?.value,
            'intensity': number(intensity, '$path.intensity'),
            'colour': colour == null ? null : color(colour, '$path.colour'),
            'at': at == null ? null : point(at, '$path.at'),
            'direction':
                direction == null ? null : number(direction, '$path.direction'),
            'durationMs': duration?.inMilliseconds,
          },
        StageEffectEnd(:final kind) => {
            'type': 'stageEffectEnd',
            'kind': kind?.name,
          },
        TogetherStep(:final steps) => {
            'type': 'together',
            'steps': this.steps(steps, '$path.steps'),
          },
        OpaqueStep() => throw StateError('written by step'),
      };

  Map<String, Object?> point(StagePoint point, String path) => _withExtras({
        'x': number(point.x, '$path.x'),
        'y': number(point.y, '$path.y'),
      }, point.extras);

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
// Decoder (version 3)

Never _invalid(String path, String message) =>
    throw StoryFormatException(StoryFormatProblem.invalid, path, message);

/// A JSON object whose keys have been checked against the expected ones.
extension type const _Object._(
    ({Map<String, Object?> map, String path, List<String> keys}) _) {
  Object? operator [](String key) => _.map[key];

  String at(String key) => '${_.path}.$key';

  /// The keys this version doesn't know, with their values (ADR-0026; empty in a strict read).
  JsonExtras get extras => JsonExtras({
        for (final MapEntry(:key, :value) in _.map.entries)
          if (!_.keys.contains(key)) key: value,
      });
}

/// The step types this version knows; any other is kept as an [OpaqueStep] (format v4).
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

class _Decoder {
  _Decoder({required this.strict, required this.newerVersion});

  /// Versions 1 to 3: unknown keys, steps, marks, moods and styles are rejected as before.
  final bool strict;

  /// The version of a document from a newer app, read as far as understood; null otherwise.
  final int? newerVersion;

  Story document(Map<String, Object?> json) {
    final doc = object(json, r'$', const ['format', 'version', 'story']);
    return story(doc['story'], doc.at('story'), doc.extras);
  }

  Story story(Object? json, String path, JsonExtras documentExtras) {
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
    return Story(
      id: StoryId(string(o['id'], o.at('id'))),
      title: string(o['title'], o.at('title')),
      language: string(o['language'], o.at('language')),
      createdAt: date(o['createdAt'], o.at('createdAt')),
      updatedAt: date(o['updatedAt'], o.at('updatedAt')),
      tags: list(o['tags'], o.at('tags'), string),
      marks: marks(o['marks'], o.at('marks')),
      sources: list(o['sources'], o.at('sources'),
          (json, path) => DrawingRef(string(json, path))),
      origin: enumValue(ResourceOrigin.values, o['origin'], o.at('origin')),
      basedOn: nullable(o['basedOn'], o.at('basedOn'),
          (json, path) => StoryId(string(json, path))),
      brief: nullable(o['brief'], o.at('brief'), brief),
      content: content(o['content'], o.at('content')),
      extras: o.extras,
      documentExtras: documentExtras,
      newerFormatVersion: newerVersion,
    );
  }

  /// The story's system marks, each once: from version 4 on any well-formed word, at most
  /// [SystemMark.maxCount] (ADR-0026); before only the known ones.
  List<SystemMark> marks(Object? json, String path) {
    final seen = <SystemMark>{};
    final marks = list(json, path, (json, path) {
      final name = string(json, path);
      final mark = SystemMark(name);
      if (strict ? !mark.isKnown : !SystemMark.isWellFormed(name)) {
        _invalid(path, strict ? 'unknown mark' : 'not a well-formed mark');
      }
      if (!seen.add(mark)) _invalid(path, 'duplicate mark');
      return mark;
    });
    if (marks.length > SystemMark.maxCount) {
      _invalid(path, 'more than ${SystemMark.maxCount} marks');
    }
    return marks;
  }

  StoryBrief brief(Object? json, String path) {
    final o = object(json, path, const [
      'prompt',
      'ownLines',
      'tone',
      'genre',
      'seed',
      'stageSets',
      'figures',
    ]);
    return StoryBrief(
      prompt: nullable(o['prompt'], o.at('prompt'), string),
      ownLines: list(o['ownLines'], o.at('ownLines'), string),
      tone: nullable(o['tone'], o.at('tone'), string),
      genre: nullable(o['genre'], o.at('genre'), string),
      seed: nullable(o['seed'], o.at('seed'), string),
      stageSets: list(o['stageSets'], o.at('stageSets'),
          (json, path) => StageSetId(string(json, path))),
      figures: list(o['figures'], o.at('figures'),
          (json, path) => FigureRef(string(json, path))),
      extras: o.extras,
    );
  }

  StoryContent content(Object? json, String path) {
    // One variant today; a new StoryContent kind adds its own.
    final (_, o) = variant(json, path, const {
      'scripted': ['script'],
    });
    return ScriptedStory(script(o['script'], o.at('script')), extras: o.extras);
  }

  StoryScript script(Object? json, String path) {
    final o = object(json, path, const ['mood', 'style', 'cast', 'scenes']);
    // An unknown mood or style plays as the default and is kept as read (ADR-0026, rule 2a).
    final raw = <String, Object?>{};
    T open<T extends Enum>(List<T> values, String key, T fallback) {
      final json = o[key];
      if (strict || values.any((v) => v.name == json)) {
        return enumValue(values, json, o.at(key));
      }
      raw[key] = string(json, o.at(key));
      return fallback;
    }

    return StoryScript(
      mood: open(StoryMood.values, 'mood', StoryMood.cheerful),
      style: open(StoryStyle.values, 'style', StoryStyle.paper),
      cast: list(o['cast'], o.at('cast'), castMember),
      scenes: list(o['scenes'], o.at('scenes'), scene),
      extras: JsonExtras({...o.extras.values, ...raw}),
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
        extras: voice.extras,
      ),
      extras: o.extras,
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
      'stageWish',
    ]);
    final travel = o['travel'];
    return Scene(
      id: string(o['id'], o.at('id')),
      transition: transition(o['transition'], o.at('transition')),
      backdrop: backdrop(o['backdrop'], o.at('backdrop')),
      onStage: list(o['onStage'], o.at('onStage'), placement),
      travel: travel == null ? null : this.travel(travel, o.at('travel')),
      timeline: list(o['timeline'], o.at('timeline'), step),
      stageWish: nullable(o['stageWish'], o.at('stageWish'), string),
      extras: o.extras,
    );
  }

  SceneTransition transition(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'cut': [],
      'fade': ['durationMs'],
      'curtain': ['durationMs'],
      'pan': ['toward', 'durationMs'],
    });
    final extras = o.extras;
    return switch (type) {
      'cut' => extras.isEmpty ? const Cut() : Cut(extras: extras),
      'fade' => Fade(
          duration: duration(o['durationMs'], o.at('durationMs')),
          extras: extras),
      'curtain' => Curtain(
          duration: duration(o['durationMs'], o.at('durationMs')),
          extras: extras),
      _ => Pan(
          toward: direction(o['toward'], o.at('toward')),
          duration: duration(o['durationMs'], o.at('durationMs')),
          extras: extras,
        ),
    };
  }

  Backdrop backdrop(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'image': ['drawing'],
      'screen': ['screen'],
      'canvas': ['fill', 'items'],
    });
    return switch (type) {
      'image' => ImageBackdrop(
          DrawingRef(string(o['drawing'], o.at('drawing'))),
          extras: o.extras),
      'screen' => ScreenBackdrop(ScreenRef(string(o['screen'], o.at('screen'))),
          extras: o.extras),
      _ => CanvasBackdrop(
          fill: fill(o['fill'], o.at('fill')),
          items: list(o['items'], o.at('items'), backdropItem),
          extras: o.extras,
        ),
    };
  }

  Fill fill(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'solid': ['color'],
      'gradient': ['top', 'bottom'],
    });
    return switch (type) {
      'solid' => SolidFill(color(o['color'], o.at('color')), extras: o.extras),
      _ => GradientFill(
          topArgb: color(o['top'], o.at('top')),
          bottomArgb: color(o['bottom'], o.at('bottom')),
          extras: o.extras,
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
      extras: o.extras,
    );
  }

  Placement placement(Object? json, String path) {
    final o =
        object(json, path, const ['role', 'at', 'facing', 'scale', 'figure']);
    return Placement(
      role: RoleId(string(o['role'], o.at('role'))),
      at: point(o['at'], o.at('at')),
      facing: facing(o['facing'], o.at('facing')),
      scale: number(o['scale'], o.at('scale')),
      figure: nullable(o['figure'], o.at('figure'),
          (json, path) => FigureRef(string(json, path))),
      extras: o.extras,
    );
  }

  Travel travel(Object? json, String path) {
    final o = object(json, path, const [
      'tile',
      'screens',
      'toward',
      'durationMs',
      'travellers',
      'during',
    ]);
    return Travel(
      tile: backdrop(o['tile'], o.at('tile')),
      screens: integer(o['screens'], o.at('screens')),
      toward: direction(o['toward'], o.at('toward')),
      duration: duration(o['durationMs'], o.at('durationMs')),
      travellers: list(o['travellers'], o.at('travellers'),
          (json, path) => RoleId(string(json, path))),
      during: list(o['during'], o.at('during'), step),
      extras: o.extras,
    );
  }

  /// A step of a type this version doesn't know is kept as an [OpaqueStep] (from version 4
  /// on); in a newer document so is a known step that doesn't read (ADR-0026, rule 3).
  TimelineStep step(Object? json, String path) {
    if (!strict && json is Map<String, Object?>) {
      final type = json['type'];
      if (type is String && !_stepTypes.containsKey(type)) {
        return OpaqueStep(JsonExtras(json));
      }
      if (newerVersion != null) {
        try {
          return _knownStep(json, path);
        } on StoryFormatException {
          return OpaqueStep(JsonExtras(json));
        }
      }
    }
    return _knownStep(json, path);
  }

  TimelineStep _knownStep(Object? json, String path) {
    final (type, o) = variant(json, path, _stepTypes);
    final extras = o.extras;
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
                : ClipRef(string(recording, o.at('recording'))),
            extras: extras);
      case 'enter':
        final r = role();
        final to = point(o['to'], o.at('to'));
        return EnterStep(r, to,
            from: direction(o['from'], o.at('from')),
            scale: number(o['scale'], o.at('scale')),
            duration: ms(),
            extras: extras);
      case 'exit':
        final r = role();
        return ExitStep(r,
            toward: direction(o['toward'], o.at('toward')),
            duration: ms(),
            extras: extras);
      case 'move':
        final r = role();
        return MoveStep(r, point(o['to'], o.at('to')),
            duration: ms(), extras: extras);
      case 'wait':
        return WaitStep(ms(), extras: extras);
      case 'bounce':
        final r = role();
        return BounceStep(r,
            times: integer(o['times'], o.at('times')),
            duration: ms(),
            extras: extras);
      case 'wiggle':
        return WiggleStep(role(), duration: ms(), extras: extras);
      case 'spin':
        final r = role();
        return SpinStep(r,
            turns: integer(o['turns'], o.at('turns')),
            duration: ms(),
            extras: extras);
      case 'flip':
        return FlipStep(role(), duration: ms(), extras: extras);
      case 'scale':
        final r = role();
        return ScaleStep(r, number(o['factor'], o.at('factor')),
            duration: ms(), extras: extras);
      case 'figureEffect':
        final r = role();
        return FigureEffectStep(
          r,
          enumValue(FigureEffectKind.values, o['kind'], o.at('kind')),
          strength: number(o['strength'], o.at('strength')),
          direction: nullable(o['direction'], o.at('direction'), side),
          duration: ms(),
          extras: extras,
        );
      case 'transform':
        final r = role();
        return TransformStep(
          r,
          FigureRef(string(o['to'], o.at('to'))),
          look: enumValue(TransformLook.values, o['look'], o.at('look')),
          duration: ms(),
          extras: extras,
        );
      case 'stageEffect':
        return StageEffectStep(
          enumValue(StageEffectKind.values, o['kind'], o.at('kind')),
          target: nullable(o['target'], o.at('target'),
              (json, path) => RoleId(string(json, path))),
          intensity: number(o['intensity'], o.at('intensity')),
          colour: nullable(o['colour'], o.at('colour'), color),
          at: nullable(o['at'], o.at('at'), point),
          direction: nullable(o['direction'], o.at('direction'), number),
          duration: nullable(o['durationMs'], o.at('durationMs'), duration),
          extras: extras,
        );
      case 'stageEffectEnd':
        return StageEffectEnd.kept(
            nullable(o['kind'], o.at('kind'),
                (json, path) => enumValue(StageEffectKind.values, json, path)),
            extras: extras);
      default:
        return TogetherStep(list(o['steps'], o.at('steps'), step),
            extras: extras);
    }
  }

  Speaker speaker(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'narrator': [],
      'role': ['role'],
    });
    return switch (type) {
      'narrator' =>
        o.extras.isEmpty ? const Narrator() : Narrator(extras: o.extras),
      _ =>
        RoleSpeaker(RoleId(string(o['role'], o.at('role'))), extras: o.extras),
    };
  }

  StagePoint point(Object? json, String path) {
    final o = object(json, path, const ['x', 'y']);
    return StagePoint(number(o['x'], o.at('x')), number(o['y'], o.at('y')),
        extras: o.extras);
  }

  // --- Shapes and scalars ---

  /// [json] as an object with [keys]: a missing key fails at its path; an unknown key fails
  /// at its path in a [strict] read and is kept in [_Object.extras] otherwise (ADR-0026).
  _Object object(Object? json, String path, List<String> keys) {
    if (json is! Map<String, Object?>) _invalid(path, 'expected an object');
    for (final key in keys) {
      if (!json.containsKey(key)) _invalid('$path.$key', 'missing key');
    }
    if (strict) {
      for (final key in json.keys) {
        if (!keys.contains(key)) _invalid(_child(path, key), 'unknown key');
      }
    }
    return _Object._((map: json, path: path, keys: keys));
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

  /// [json] if it is null, else [read] of it.
  T? nullable<T>(Object? json, String path,
          T Function(Object? json, String path) read) =>
      json == null ? null : read(json, path);

  /// The value of [values] whose name is [json].
  T enumValue<T extends Enum>(List<T> values, Object? json, String path) {
    for (final value in values) {
      if (value.name == json) return value;
    }
    _invalid(
        path, 'expected one of ${values.map((v) => '"${v.name}"').join(', ')}');
  }

  Facing facing(Object? json, String path) =>
      enumValue(Facing.values, json, path);

  StageDirection direction(Object? json, String path) =>
      enumValue(StageDirection.values, json, path);

  StageSide side(Object? json, String path) => switch (json) {
        'left' => StageSide.left,
        'right' => StageSide.right,
        _ => _invalid(path, 'expected "left" or "right"'),
      };
}

// ---------------------------------------------------------------------------------------------
// Migration v1 → v2

/// Turns a version 1 document into a version 2 one (ADR-0022), on a copy:
/// - the story gets `sources: []` and `origin: "madeHere"`, its script `mood: "cheerful"` and
///   `style: "paper"`;
/// - each scene gets `stageWish: null`, each placement `scale: 1.0` and `figure: null`;
/// - each travel gets `travellers`: the roles placed in its scene (version 1 kept every role at
///   its screen position during a travel, so all of them journey);
/// - directions, facings and every other value stay as they were.
///
/// What version 1 couldn't hold is rejected at its path as the version 1 decoder rejected it: a
/// key or a step, backdrop or direction value that only version 2 knows. Anything else that is
/// wrong is left as it is for the decoder to report.
final class _V1ToV2 {
  static const _v1Steps = {
    'say',
    'enter',
    'exit',
    'move',
    'wait',
    'bounce',
    'wiggle',
    'spin',
    'flip',
    'scale',
    'together',
  };

  Map<String, Object?> document(Map<String, Object?> json) {
    final doc = {...json, 'version': 2};
    final story = _copy(doc['story']);
    if (story == null) return doc;
    doc['story'] = story;
    _add(story, r'$.story', {'sources': <Object?>[], 'origin': 'madeHere'});
    final content = _copy(story['content']);
    if (content == null || content['type'] != 'scripted') return doc;
    story['content'] = content;
    const scriptPath = r'$.story.content.script';
    final script = _copy(content['script']);
    if (script == null) return doc;
    content['script'] = script;
    _add(script, scriptPath, {'mood': 'cheerful', 'style': 'paper'});
    _list(script, 'scenes', (scene, path) => _scene(scene, path),
        '$scriptPath.scenes');
    return doc;
  }

  void _scene(Map<String, Object?> scene, String path) {
    _add(scene, path, {'stageWish': null});
    final roles = <Object?>[];
    _list(scene, 'onStage', (placement, path) {
      _add(placement, path, {'scale': 1.0, 'figure': null});
      _side(placement['facing'], '$path.facing');
      roles.add(placement['role']);
    }, '$path.onStage');
    _transition(scene, path);
    _backdrop(scene, 'backdrop', '$path.backdrop');
    final travel = _copy(scene['travel']);
    if (travel != null) {
      scene['travel'] = travel;
      final at = '$path.travel';
      _add(travel, at,
          {'travellers': roles.whereType<String>().toSet().toList()});
      _side(travel['toward'], '$at.toward');
      _backdrop(travel, 'tile', '$at.tile');
      _steps(travel, 'during', '$at.during');
    }
    _steps(scene, 'timeline', '$path.timeline');
  }

  void _transition(Map<String, Object?> scene, String path) {
    final transition = scene['transition'];
    if (transition is Map<String, Object?> && transition['type'] == 'pan') {
      _side(transition['toward'], '$path.transition.toward');
    }
  }

  void _backdrop(Map<String, Object?> parent, String key, String path) {
    final backdrop = parent[key];
    if (backdrop is! Map<String, Object?>) return;
    if (backdrop['type'] == 'screen') _invalid('$path.type', 'unknown type');
    if (backdrop['type'] != 'canvas') return;
    final items = backdrop['items'];
    if (items is! List<Object?>) return;
    for (final (i, item) in items.indexed) {
      if (item is Map<String, Object?>) {
        _side(item['facing'], '$path.items[$i].facing');
      }
    }
  }

  void _steps(Map<String, Object?> parent, String key, String path) =>
      _list(parent, key, (step, path) {
        final type = step['type'];
        if (type is String && !_v1Steps.contains(type)) {
          _invalid('$path.type', 'unknown type');
        }
        if (type == 'together') _steps(step, 'steps', '$path.steps');
      }, path);
}

// ---------------------------------------------------------------------------------------------
// Migration v2 → v3

/// Turns a version 2 document into a version 3 one (ADR-0022, amendment "v3"), on a copy:
/// - the story gets `marks: []`, `basedOn: null` and `brief: null`;
/// - each enter step gets `scale`: the size the version 2 stage gave the role as it entered (its
///   scene's placement scale or its last scale step in the scene before, else 1.0), so the
///   story plays as before;
/// - enter and exit keep `"left"` and `"right"`, now as directions; every other value stays.
///
/// What version 2 couldn't hold is rejected at its path as the version 2 decoder rejected it: a
/// key only version 3 knows, or an enter or exit up or down. Anything else that is wrong is left
/// as it is for the decoder to report.
final class _V2ToV3 {
  Map<String, Object?> document(Map<String, Object?> json) {
    final doc = {...json, 'version': 3};
    final story = _copy(doc['story']);
    if (story == null) return doc;
    doc['story'] = story;
    _add(story, r'$.story',
        {'marks': <Object?>[], 'basedOn': null, 'brief': null});
    final content = _copy(story['content']);
    if (content == null || content['type'] != 'scripted') return doc;
    story['content'] = content;
    const scriptPath = r'$.story.content.script';
    final script = _copy(content['script']);
    if (script == null) return doc;
    content['script'] = script;
    _list(script, 'scenes', _scene, '$scriptPath.scenes');
    return doc;
  }

  void _scene(Map<String, Object?> scene, String path) {
    // The size of each role as the version 2 stage kept it through the scene.
    final sizes = <Object?, Object?>{};
    final onStage = scene['onStage'];
    if (onStage is List<Object?>) {
      for (final placement in onStage) {
        if (placement is Map<String, Object?> && placement['scale'] is num) {
          sizes[placement['role']] = placement['scale'];
        }
      }
    }
    final travel = _copy(scene['travel']);
    if (travel != null) {
      scene['travel'] = travel;
      _steps(travel, 'during', '$path.travel.during', sizes);
    }
    _steps(scene, 'timeline', '$path.timeline', sizes);
  }

  void _steps(Map<String, Object?> parent, String key, String path,
          Map<Object?, Object?> sizes) =>
      _list(parent, key, (step, path) {
        switch (step['type']) {
          case 'enter':
            _add(step, path, {'scale': sizes[step['role']] ?? 1.0});
            _side(step['from'], '$path.from');
          case 'exit':
            _side(step['toward'], '$path.toward');
          case 'scale' when step['factor'] is num:
            sizes[step['role']] = step['factor'];
          case 'together':
            _steps(step, 'steps', '$path.steps', sizes);
        }
      }, path);
}

// ---------------------------------------------------------------------------------------------
// Migration helpers

/// Copies the objects of the list [parent][key] in place and calls [each] on each copy.
void _list(
  Map<String, Object?> parent,
  String key,
  void Function(Map<String, Object?> item, String path) each,
  String path,
) {
  final items = parent[key];
  if (items is! List<Object?>) return;
  final copied = [
    for (final item in items) _copy(item) ?? item,
  ];
  parent[key] = copied;
  for (final (i, item) in copied.indexed) {
    if (item is Map<String, Object?>) each(item, '$path[$i]');
  }
}

/// Adds the [keys] the next version needs; an older document that has one already had an
/// unknown key there.
void _add(Map<String, Object?> object, String path, Map<String, Object?> keys) {
  for (final key in keys.keys) {
    if (object.containsKey(key)) _invalid('$path.$key', 'unknown key');
  }
  object.addAll(keys);
}

/// A value a later version widened (a facing, a direction, a way in or out): the older version
/// held only left and right.
void _side(Object? value, String path) {
  if (value is String && value != 'left' && value != 'right') {
    _invalid(path, 'expected "left" or "right"');
  }
}

Map<String, Object?>? _copy(Object? json) =>
    json is Map<String, Object?> ? {...json} : null;
