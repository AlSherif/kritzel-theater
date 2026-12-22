// SPDX-License-Identifier: AGPL-3.0-or-later

/// The reader of the story storage format (ADR-0006, ADR-0026): a document of the current
/// version (after the migrations) or of a newer one, as a [Story]. Checks shape and types only.
library;

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../../stage_sets/stage_sets.dart' show StageSetId;
import '../domain/story.dart';
import 'story_format_json.dart';

/// The step types this version knows; any other is kept as an [OpaqueStep] (format v4).
const storyStepTypes = {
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

class StoryFormatReader {
  StoryFormatReader({required this.strict, required this.newerVersion});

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
        invalidAt(path, strict ? 'unknown mark' : 'not a well-formed mark');
      }
      if (!seen.add(mark)) invalidAt(path, 'duplicate mark');
      return mark;
    });
    if (marks.length > SystemMark.maxCount) {
      invalidAt(path, 'more than ${SystemMark.maxCount} marks');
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
      if (type is String && !storyStepTypes.containsKey(type)) {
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
    final (type, o) = variant(json, path, storyStepTypes);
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
  /// at its path in a [strict] read and is kept in [JsonObject.extras] otherwise (ADR-0026).
  JsonObject object(Object? json, String path, List<String> keys) {
    if (json is! Map<String, Object?>) invalidAt(path, 'expected an object');
    for (final key in keys) {
      if (!json.containsKey(key)) invalidAt('$path.$key', 'missing key');
    }
    if (strict) {
      for (final key in json.keys) {
        if (!keys.contains(key)) invalidAt(childPath(path, key), 'unknown key');
      }
    }
    return JsonObject((map: json, path: path, keys: keys));
  }

  /// [json] as an object with a `"type"` discriminator naming one of [variants], each with its
  /// other keys. Returns the type and the checked object.
  (String, JsonObject) variant(
      Object? json, String path, Map<String, List<String>> variants) {
    if (json is! Map<String, Object?>) invalidAt(path, 'expected an object');
    if (!json.containsKey('type')) invalidAt('$path.type', 'missing key');
    final type = json['type'];
    if (type is! String) invalidAt('$path.type', 'expected a string');
    final keys = variants[type];
    if (keys == null) invalidAt('$path.type', 'unknown type');
    return (type, object(json, path, ['type', ...keys]));
  }

  List<T> list<T>(
      Object? json, String path, T Function(Object? json, String path) item) {
    if (json is! List<Object?>) invalidAt(path, 'expected an array');
    return [for (final (i, e) in json.indexed) item(e, '$path[$i]')];
  }

  String string(Object? json, String path) =>
      json is String ? json : invalidAt(path, 'expected a string');

  double number(Object? json, String path) =>
      json is num ? json.toDouble() : invalidAt(path, 'expected a number');

  int integer(Object? json, String path) =>
      asInt(json) ?? invalidAt(path, 'expected an integer');

  Duration duration(Object? json, String path) =>
      Duration(milliseconds: integer(json, path));

  int color(Object? json, String path) {
    if (json is! String || !colorPattern.hasMatch(json)) {
      invalidAt(path, 'expected a color #AARRGGBB');
    }
    return int.parse(json.substring(1), radix: 16);
  }

  DateTime date(Object? json, String path) {
    final parsed = json is String && datePattern.hasMatch(json)
        ? DateTime.tryParse(json)
        : null;
    if (parsed == null || !parsed.isUtc) {
      invalidAt(path, 'expected an ISO 8601 UTC date ending in Z');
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
    invalidAt(
        path, 'expected one of ${values.map((v) => '"${v.name}"').join(', ')}');
  }

  Facing facing(Object? json, String path) =>
      enumValue(Facing.values, json, path);

  StageDirection direction(Object? json, String path) =>
      enumValue(StageDirection.values, json, path);

  StageSide side(Object? json, String path) => switch (json) {
        'left' => StageSide.left,
        'right' => StageSide.right,
        _ => invalidAt(path, 'expected "left" or "right"'),
      };
}
