// SPDX-License-Identifier: AGPL-3.0-or-later

/// The reader of the story storage format (ADR-0006, ADR-0026): a document of the current
/// version (after the migrations) or of a newer one, as a [Story]. Checks shape and types only.
library;

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../../stage_sets/stage_sets_model.dart' show StageSetId;
import '../domain/own_line.dart';
import '../domain/story.dart';
import '../domain/story_audience.dart';
import 'story_format_json.dart';
import 'story_format_lighting_reader.dart';

/// The step types this version knows; any other is kept as an [OpaqueStep] (format v4). The
/// lighting steps of format v5 are [LightingReader.stepTypes].
const storyStepTypes = {
  'say': ['speaker', 'text', 'recording'],
  'enter': ['role', 'to', 'from', 'scale', 'durationMs', 'peek'],
  'exit': ['role', 'toward', 'durationMs'],
  'move': ['role', 'to', 'durationMs', 'arc', 'roll'],
  'wait': ['durationMs'],
  'bounce': ['role', 'times', 'durationMs'],
  'wiggle': ['role', 'durationMs'],
  'spin': ['role', 'turns', 'durationMs'],
  'flip': ['role', 'durationMs'],
  'scale': ['role', 'factor', 'durationMs'],
  'figureEffect': [
    'role',
    'effect',
    'strength',
    'direction',
    'durationMs',
    'settings'
  ],
  'transform': ['role', 'to', 'look', 'durationMs'],
  'stageEffect': [
    'effect',
    'target',
    'strength',
    'colour',
    'at',
    'direction',
    'durationMs',
    'variant',
    'source',
    'settings',
  ],
  'stageEffectEnd': ['effect', 'category'],
  'together': ['steps'],
  ...LightingReader.stepTypes,
};

class StoryFormatReader extends JsonReading {
  StoryFormatReader({required this.newerVersion});

  /// The version of a document from a newer app, read as far as understood; null otherwise.
  final int? newerVersion;

  late final _lighting = LightingReader();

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
      'audience',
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
      audience: audience(o['audience'], o.at('audience')),
      extras: o.extras,
      documentExtras: documentExtras,
      newerFormatVersion: newerVersion,
    );
  }

  /// The story's system marks, each once: any well-formed word, at most
  /// [SystemMark.maxCount] (ADR-0026).
  List<SystemMark> marks(Object? json, String path) {
    final seen = <SystemMark>{};
    final marks = list(json, path, (json, path) {
      final name = string(json, path);
      final mark = SystemMark(name);
      if (!SystemMark.isWellFormed(name)) {
        invalidAt(path, 'not a well-formed mark');
      }
      if (!seen.add(mark)) invalidAt(path, 'duplicate mark');
      return mark;
    });
    if (marks.length > SystemMark.maxCount) {
      invalidAt(path, 'more than ${SystemMark.maxCount} marks');
    }
    return marks;
  }

  /// The story's audience (format v5): an open id, rejected when it isn't well-formed.
  StoryAudience audience(Object? json, String path) {
    final id = string(json, path);
    if (!StoryAudience.isWellFormed(id)) {
      invalidAt(path, 'not a well-formed audience');
    }
    return StoryAudience(id);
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
      'everyonePlays',
      'leftOut',
    ]);
    return StoryBrief(
      prompt: nullable(o['prompt'], o.at('prompt'), string),
      ownLines: list(o['ownLines'], o.at('ownLines'), ownLine),
      tone: nullable(o['tone'], o.at('tone'), string),
      genre: nullable(o['genre'], o.at('genre'), string),
      seed: nullable(o['seed'], o.at('seed'), string),
      stageSets: list(o['stageSets'], o.at('stageSets'),
          (json, path) => StageSetId(string(json, path))),
      figures: list(o['figures'], o.at('figures'),
          (json, path) => FigureRef(string(json, path))),
      everyonePlays: boolean(o['everyonePlays'], o.at('everyonePlays')),
      leftOut: list(o['leftOut'], o.at('leftOut'),
          (json, path) => FigureRef(string(json, path))),
      extras: o.extras,
    );
  }

  /// One of the family's own lines with its speaker (format v8, ADR-0044).
  OwnLine ownLine(Object? json, String path) {
    final o = object(json, path, const ['speaker', 'text']);
    return OwnLine(
      lineSpeaker(o['speaker'], o.at('speaker')),
      string(o['text'], o.at('text')),
      extras: o.extras,
    );
  }

  /// A line's speaker: one of the known kinds with its figures (one for `figure`, two or more
  /// for `oneOf`, none for `narrator` and `anyone`); a well-formed kind this version doesn't
  /// know is kept whole as an [OtherSpeaker] (ADR-0026).
  LineSpeaker lineSpeaker(Object? json, String path) {
    if (json is! Map<String, Object?>) invalidAt(path, 'expected an object');
    if (!json.containsKey('kind')) invalidAt('$path.kind', 'missing key');
    final kind = string(json['kind'], '$path.kind');
    const known = {'narrator', 'figure', 'oneOf', 'anyone'};
    if (!known.contains(kind)) {
      if (!OtherSpeaker.isWellFormed(kind)) {
        invalidAt('$path.kind', 'not a well-formed speaker kind');
      }
      return OtherSpeaker(kind,
          rest: JsonExtras({
            for (final MapEntry(:key, :value) in json.entries)
              if (key != 'kind') key: value,
          }));
    }
    final o = object(json, path, const ['kind', 'figures']);
    final figures = list(o['figures'], o.at('figures'), (json, path) {
      final f = object(json, path, const ['name', 'ref']);
      final name = string(f['name'], f.at('name'));
      if (name.trim().isEmpty) invalidAt(f.at('name'), 'an empty name');
      return FigureSpeaks(name,
          ref: nullable(f['ref'], f.at('ref'),
              (json, path) => FigureRef(string(json, path))),
          extras: f.extras);
    });
    Never count(String expected) =>
        invalidAt(o.at('figures'), 'expected $expected for "$kind"');
    switch (kind) {
      case 'figure':
        if (figures.length != 1) count('one figure');
        return figures.single;
      case 'oneOf':
        if (figures.length < 2) count('two or more figures');
        return OneOfSpeaks(figures);
      case 'narrator':
        if (figures.isNotEmpty) count('no figure');
        return const NarratorSpeaks();
      default:
        if (figures.isNotEmpty) count('no figure');
        return const AnyoneSpeaks();
    }
  }

  StoryContent content(Object? json, String path) {
    // One variant today; a new StoryContent kind adds its own.
    final (_, o) = variant(json, path, const {
      'scripted': ['script'],
    });
    return ScriptedStory(script(o['script'], o.at('script')), extras: o.extras);
  }

  StoryScript script(Object? json, String path) {
    final o = object(json, path, const [
      'mood',
      'style',
      'cast',
      'scenes',
      'look',
      'opening',
      'closing',
    ]);
    // An unknown mood or style plays as the default and is kept as read (ADR-0026, rule 2a).
    final raw = <String, Object?>{};
    T open<T extends Enum>(List<T> values, String key, T fallback) {
      final json = o[key];
      if (values.any((v) => v.name == json)) {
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
      look: _lighting.storyLook(o['look'], o.at('look')),
      opening: _lighting.change(o['opening'], o.at('opening')),
      closing: _lighting.change(o['closing'], o.at('closing')),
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
      'look',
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
      look: _lighting.sceneLook(o['look'], o.at('look')),
      extras: o.extras,
    );
  }

  /// A scene's transition (format v5): a cut, a pan, or a change written as a fade with its
  /// `change` object, so that an app of format v4 plays it as a fade (Decision 11; `durationMs`
  /// is the pace's length, read and written again from the pace).
  SceneTransition transition(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'cut': [],
      'fade': ['durationMs', 'change'],
      'pan': ['toward', 'durationMs'],
    });
    final extras = o.extras;
    return switch (type) {
      'cut' => extras.isEmpty ? const Cut() : Cut(extras: extras),
      'fade' => () {
          duration(o['durationMs'], o.at('durationMs'));
          return _lighting.change(o['change'], o.at('change'), extras: extras);
        }(),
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

  /// A step of a type this version doesn't know is kept as an [OpaqueStep]; in a newer
  /// document so is a known step that doesn't read (ADR-0026, rule 3).
  TimelineStep step(Object? json, String path) {
    if (json is Map<String, Object?>) {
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
            peek: boolean(o['peek'], o.at('peek')),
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
            duration: ms(),
            arc: number(o['arc'], o.at('arc')),
            roll: boolean(o['roll'], o.at('roll')),
            extras: extras);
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
          effectId(o['effect'], o.at('effect')),
          strength: number(o['strength'], o.at('strength')),
          direction: nullable(o['direction'], o.at('direction'), side),
          duration: ms(),
          settings: settings(o['settings'], o.at('settings')),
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
          effectId(o['effect'], o.at('effect')),
          target: nullable(o['target'], o.at('target'),
              (json, path) => RoleId(string(json, path))),
          strength: number(o['strength'], o.at('strength')),
          colour: nullable(o['colour'], o.at('colour'), color),
          at: nullable(o['at'], o.at('at'), point),
          direction: nullable(o['direction'], o.at('direction'), number),
          duration: nullable(o['durationMs'], o.at('durationMs'), duration),
          variant: nullable(o['variant'], o.at('variant'),
              (json, path) => LookId(string(json, path))),
          source: _lighting.optionalTarget(o['source'], o.at('source')),
          settings: settings(o['settings'], o.at('settings')),
          extras: extras,
        );
      case 'stageEffectEnd':
        return StageEffectEnd(
            effect: nullable(o['effect'], o.at('effect'), effectId),
            category: nullable(o['category'], o.at('category'), category),
            extras: extras);
      case 'together':
        return TogetherStep(list(o['steps'], o.at('steps'), step),
            extras: extras);
      default:
        return _lighting.step(type, o);
    }
  }

  /// An effect id (format v6): one to five lower-case segments (ADR-0030); a malformed one is
  /// broken, not unknown.
  EffectId effectId(Object? json, String path) {
    final id = string(json, path);
    if (!EffectId.isWellFormed(id)) {
      invalidAt(
          path, 'expected an effect id (category:word, at most 5 segments)');
    }
    return EffectId(id);
  }

  /// An effect category (format v6): one segment of an effect id.
  String category(Object? json, String path) {
    final category = string(json, path);
    if (category.contains(':') || !EffectId.isWellFormed(category)) {
      invalidAt(path, 'expected an effect category');
    }
    return category;
  }

  /// An effect's settings (format v6): at most [EffectSettings.maxCount] names of the form, each
  /// a word or a finite number.
  EffectSettings settings(Object? json, String path) {
    if (json is! Map<String, Object?>) invalidAt(path, 'expected an object');
    if (json.length > EffectSettings.maxCount) {
      invalidAt(path, 'more than ${EffectSettings.maxCount} settings');
    }
    return EffectSettings({
      for (final MapEntry(:key, :value) in json.entries)
        key: switch (value) {
          _ when !EffectSettings.isWellFormedName(key) =>
            invalidAt(childPath(path, key), 'not a setting name'),
          final Object v when EffectSettings.isWellFormedValue(key, v) => v,
          _ => invalidAt(
              childPath(path, key), 'expected a word or a finite number'),
        },
    });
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
}
