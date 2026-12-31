// SPDX-License-Identifier: AGPL-3.0-or-later

/// The writer of the story storage format (ADR-0006, ADR-0026): a [Story] as the JSON value tree
/// of the current version. Every known key is written; unknown keys read from a document are
/// written back after them.
library;

import 'package:kritzel_theater/features/resources/resources.dart'
    show SystemMark;
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../domain/own_line.dart';
import '../domain/story.dart';
import 'story_format_json.dart';
import 'story_format_lighting_writer.dart';

class StoryFormatWriter {
  late final _lighting =
      LightingWriter(point: point, number: number, color: color);

  Map<String, Object?> story(Story story, String path) => withExtras({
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
        // New keys of format v5 come after v4's, so a v4 app writes the story back unchanged.
        'audience': story.audience.id,
      }, story.extras);

  Map<String, Object?> brief(StoryBrief brief) => withExtras({
        'prompt': brief.prompt,
        'ownLines': [for (final line in brief.ownLines) ownLine(line)],
        'tone': brief.tone,
        'genre': brief.genre,
        'seed': brief.seed,
        'stageSets': [for (final set in brief.stageSets) set.value],
        'figures': [for (final figure in brief.figures) figure.id],
        'everyonePlays': brief.everyonePlays,
        'leftOut': [for (final figure in brief.leftOut) figure.id],
      }, brief.extras);

  /// An own line with its speaker (format v8, ADR-0043): `figures` is written for every known
  /// kind (empty for the narrator and anyone), a figure's `ref` as null when it has none; a
  /// speaker of an unknown kind is written back as read.
  Map<String, Object?> ownLine(OwnLine line) => withExtras({
        'speaker': switch (line.speaker) {
          OtherSpeaker(:final kind, :final rest) =>
            withExtras({'kind': kind}, rest),
          final speaker => {
              'kind': speaker.kind,
              'figures': [
                for (final figure in speaker.figures)
                  withExtras({'name': figure.name, 'ref': figure.ref?.id},
                      figure.extras),
              ],
            },
        },
        'text': line.text,
      }, line.extras);

  Map<String, Object?> content(StoryContent content, String path) =>
      switch (content) {
        ScriptedStory(:final script, :final extras) => withExtras({
            'type': 'scripted',
            'script': this.script(script, '$path.script'),
          }, extras),
      };

  Map<String, Object?> script(StoryScript script, String path) => withExtras({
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
        'look': _lighting.storyLook(script.look),
        'opening': _lighting.change(script.opening, '$path.opening'),
        'closing': _lighting.change(script.closing, '$path.closing'),
      }, script.extras);

  Map<String, Object?> castMember(CastMember member, String path) =>
      withExtras({
        'id': member.id.value,
        'name': member.name,
        'figure': member.figure.id,
        'voice': withExtras({
          'pitch': number(member.voice.pitch, '$path.voice.pitch'),
          'speed': number(member.voice.speed, '$path.voice.speed'),
        }, member.voice.extras),
      }, member.extras);

  Map<String, Object?> scene(Scene scene, String path) {
    final travel = scene.travel;
    return withExtras({
      'id': scene.id,
      'transition': transition(scene.transition, '$path.transition'),
      'backdrop': backdrop(scene.backdrop, '$path.backdrop'),
      'onStage': [
        for (final (i, placement) in scene.onStage.indexed)
          withExtras({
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
      'look': _lighting.sceneLook(scene.look),
    }, scene.extras);
  }

  Map<String, Object?> transition(SceneTransition transition, String path) =>
      withExtras(_transition(transition, path), transition.extras);

  /// A change is written as a fade of its pace's length with its `change` object, so an app of
  /// format v4 plays it as a fade (Decision 11); format v5 never writes `curtain`.
  Map<String, Object?> _transition(SceneTransition transition, String path) =>
      switch (transition) {
        Cut() => {'type': 'cut'},
        Change(:final duration) => {
            'type': 'fade',
            'durationMs': duration.inMilliseconds,
            'change': _lighting.change(transition, '$path.change'),
          },
        Pan(:final toward, :final duration) => {
            'type': 'pan',
            'toward': toward.name,
            'durationMs': duration.inMilliseconds,
          },
      };

  Map<String, Object?> backdrop(Backdrop backdrop, String path) =>
      withExtras(_backdrop(backdrop, path), backdrop.extras);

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
                withExtras({
                  'figure': item.figure.id,
                  'at': point(item.at, '$path.items[$i].at'),
                  'scale': number(item.scale, '$path.items[$i].scale'),
                  'facing': item.facing.name,
                }, item.extras),
            ],
          },
      };

  Map<String, Object?> fill(Fill fill, String path) =>
      withExtras(_fill(fill, path), fill.extras);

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

  Map<String, Object?> travel(Travel travel, String path) => withExtras({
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
        _ => withExtras(
            _lighting.step(step, path) ?? _step(step, path), step.extras),
      };

  Map<String, Object?> _step(TimelineStep step, String path) => switch (step) {
        SayStep(:final speaker, :final text, :final recording) => {
            'type': 'say',
            'speaker': withExtras(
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
          :final duration,
          :final peek
        ) =>
          {
            'type': 'enter',
            'role': role.value,
            'to': point(to, '$path.to'),
            'from': from.name,
            'scale': number(scale, '$path.scale'),
            'durationMs': duration.inMilliseconds,
            'peek': peek,
          },
        ExitStep(:final role, :final toward, :final duration) => {
            'type': 'exit',
            'role': role.value,
            'toward': toward.name,
            'durationMs': duration.inMilliseconds,
          },
        MoveStep(
          :final role,
          :final to,
          :final duration,
          :final arc,
          :final roll
        ) =>
          {
            'type': 'move',
            'role': role.value,
            'to': point(to, '$path.to'),
            'durationMs': duration.inMilliseconds,
            'arc': number(arc, '$path.arc'),
            'roll': roll,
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
          :final effect,
          :final strength,
          :final direction,
          :final duration,
          :final settings
        ) =>
          {
            'type': 'figureEffect',
            'role': role.value,
            'effect': effect.id,
            'strength': number(strength, '$path.strength'),
            'direction': direction?.name,
            'durationMs': duration.inMilliseconds,
            'settings': this.settings(settings, '$path.settings'),
          },
        TransformStep(:final role, :final to, :final look, :final duration) => {
            'type': 'transform',
            'role': role.value,
            'to': to.id,
            'look': look.name,
            'durationMs': duration.inMilliseconds,
          },
        StageEffectStep(
          :final effect,
          :final target,
          :final strength,
          :final colour,
          :final at,
          :final direction,
          :final duration,
          :final source,
          :final settings
        ) =>
          {
            'type': 'stageEffect',
            'effect': effect.id,
            'target': target?.value,
            'strength': number(strength, '$path.strength'),
            'colour': colour == null ? null : color(colour, '$path.colour'),
            'at': at == null ? null : point(at, '$path.at'),
            'direction':
                direction == null ? null : number(direction, '$path.direction'),
            'durationMs': duration?.inMilliseconds,
            'variant': step.variant?.id,
            'source': _lighting.optionalTarget(source, '$path.source'),
            'settings': this.settings(settings, '$path.settings'),
          },
        StageEffectEnd(:final effect, :final category) => {
            'type': 'stageEffectEnd',
            'effect': effect?.id,
            'category': category,
          },
        TogetherStep(:final steps) => {
            'type': 'together',
            'steps': this.steps(steps, '$path.steps'),
          },
        OpaqueStep() ||
        LookStep() ||
        GlowStep() ||
        FocusStep() ||
        LightStep() ||
        ParticlesStep() ||
        WashStep() ||
        LightingEnd() =>
          throw StateError('written by step'),
      };

  /// An effect's settings: words as read, numbers as the format writes them.
  Map<String, Object?> settings(EffectSettings settings, String path) => {
        for (final MapEntry(:key, :value) in settings.values.entries)
          key: value is num
              ? number(value.toDouble(), childPath(path, key))
              : value,
      };

  Map<String, Object?> point(StagePoint point, String path) => withExtras({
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
