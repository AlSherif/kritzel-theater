// SPDX-License-Identifier: AGPL-3.0-or-later

/// The reader of the story format's looks and lights (format v5; plan script-format-v5,
/// Decision 10): the story's and the scenes' looks, the changes (transitions, opening, closing),
/// the lighting steps with their targets and the toolkit's specs. A closed value of an object
/// that isn't a step plays as its documented fallback and is written back as read (ADR-0026,
/// rule 2a); inside a step an unknown value is invalid here (a newer document's reader turns the
/// step opaque). Look ids are read as strings; their form is the script's rule.
library;

import 'package:kritzel_theater/features/stories/script/script.dart';

import 'story_format_json.dart';

/// Reads the lighting objects of a format v5 document.
class LightingReader extends JsonReading {
  LightingReader({required super.strict});

  /// The keys of each lighting step type (beside `type`).
  static const stepTypes = {
    'look': [
      'weather',
      'time',
      'nightStrength',
      'season',
      'mood',
      'lightSources',
      'skyBodies',
      'pace',
    ],
    'glow': ['target', 'strength', 'colour'],
    'focus': ['target', 'hint', 'strength'],
    'light': ['from', 'to', 'colour', 'strength', 'flicker', 'edge'],
    'particles': ['kind', 'from', 'to', 'directionDeg', 'strength', 'spec'],
    'wash': ['spec', 'strength'],
    'lightingEnd': ['kind', 'target'],
  };

  LookId lookId(Object? json, String path) => LookId(string(json, path));

  StoryLook storyLook(Object? json, String path) {
    final o = object(json, path, const ['mood', 'season']);
    return StoryLook(
      mood: lookId(o['mood'], o.at('mood')),
      season: lookId(o['season'], o.at('season')),
      extras: o.extras,
    );
  }

  SceneLook sceneLook(Object? json, String path) {
    final o = object(json, path, const [
      'weather',
      'time',
      'nightStrength',
      'lightOn',
      'lightSources',
      'skyBodies',
      'variants',
      'mood',
      'season',
    ]);
    final raw = <String, Object?>{};
    final variants = o['variants'];
    if (variants is! Map<String, Object?>) {
      invalidAt(o.at('variants'), 'expected an object');
    }
    return SceneLook(
      weather: lookId(o['weather'], o.at('weather')),
      time: lookId(o['time'], o.at('time')),
      nightStrength: open(
          o, 'nightStrength', TimeStrength.values, TimeStrength.normal, raw),
      lightOn: nullable(o['lightOn'], o.at('lightOn'),
          (json, path) => RoleId(string(json, path))),
      lightSources:
          open(o, 'lightSources', LightSources.values, LightSources.auto, raw),
      skyBodies: open(o, 'skyBodies', SkyBodies.values, SkyBodies.auto, raw),
      variants: {
        for (final MapEntry(:key, :value) in variants.entries)
          key: lookId(value, childPath(o.at('variants'), key)),
      },
      mood: nullable(o['mood'], o.at('mood'), lookId),
      season: nullable(o['season'], o.at('season'), lookId),
      extras: JsonExtras({...o.extras.values, ...raw}),
    );
  }

  /// A change's own object (a transition's `change`, the story's `opening` and `closing`);
  /// [extras] are the unknown keys of the transition around it.
  Change change(Object? json, String path,
      {JsonExtras extras = JsonExtras.empty}) {
    final o = object(
        json, path, const ['kind', 'pace', 'colour', 'edge', 'at', 'toward']);
    final raw = <String, Object?>{};
    return Change(
      kind: open(o, 'kind', ChangeKind.values, ChangeKind.fade, raw),
      pace: open(o, 'pace', ChangePace.values, ChangePace.normal, raw),
      colour: open(o, 'colour', ChangeColour.values, ChangeColour.paper, raw),
      edge: open(o, 'edge', ChangeEdge.values, ChangeEdge.soft, raw),
      at: nullable(o['at'], o.at('at'), point),
      toward: nullable(o['toward'], o.at('toward'), direction),
      changeExtras: JsonExtras({...o.extras.values, ...raw}),
      extras: extras,
    );
  }

  LightTarget target(Object? json, String path) {
    final (type, o) = variant(json, path, const {
      'role': ['role'],
      'point': ['at'],
      'lightSource': ['kind', 'index'],
      'figure': ['figure'],
      'ambient': ['id'],
    });
    return switch (type) {
      'ambient' => AmbientSource(lookId(o['id'], o.at('id')), extras: o.extras),
      'role' =>
        RoleTarget(RoleId(string(o['role'], o.at('role'))), extras: o.extras),
      'point' => PointTarget(point(o['at'], o.at('at')), extras: o.extras),
      'lightSource' => LightSourceTarget(lookId(o['kind'], o.at('kind')),
          index: integer(o['index'], o.at('index')), extras: o.extras),
      _ => FigureTarget(FigureRef(string(o['figure'], o.at('figure'))),
          extras: o.extras),
    };
  }

  LightTarget? optionalTarget(Object? json, String path) =>
      nullable(json, path, target);

  /// A lighting step of [type] (one of [stepTypes]) from its checked object.
  TimelineStep step(String type, JsonObject o) {
    final extras = o.extras;
    LookStrength strength() =>
        enumValue(LookStrength.values, o['strength'], o.at('strength'));
    switch (type) {
      case 'look':
        return LookStep(
          weather: nullable(o['weather'], o.at('weather'), lookId),
          time: nullable(o['time'], o.at('time'), lookId),
          nightStrength: nullable(o['nightStrength'], o.at('nightStrength'),
              (json, path) => enumValue(TimeStrength.values, json, path)),
          season: nullable(o['season'], o.at('season'), lookId),
          mood: nullable(o['mood'], o.at('mood'), lookId),
          lightSources: nullable(o['lightSources'], o.at('lightSources'),
              (json, path) => enumValue(LightSources.values, json, path)),
          skyBodies: nullable(o['skyBodies'], o.at('skyBodies'),
              (json, path) => enumValue(SkyBodies.values, json, path)),
          pace: enumValue(ChangePace.values, o['pace'], o.at('pace')),
          extras: extras,
        );
      case 'glow':
        return GlowStep(target(o['target'], o.at('target')),
            strength: strength(),
            colour: nullable(o['colour'], o.at('colour'), lookId),
            extras: extras);
      case 'focus':
        return FocusStep(target(o['target'], o.at('target')),
            hint: enumValue(FocusKind.values, o['hint'], o.at('hint')),
            strength: strength(),
            extras: extras);
      case 'light':
        return LightStep(
            target(o['from'], o.at('from')), target(o['to'], o.at('to')),
            colour: lookId(o['colour'], o.at('colour')),
            strength: strength(),
            flicker: nullable(o['flicker'], o.at('flicker'), lookId),
            edge: nullable(o['edge'], o.at('edge'), lookId),
            extras: extras);
      case 'particles':
        return ParticlesStep(
          enumValue(ParticlesKind.values, o['kind'], o.at('kind')),
          from: optionalTarget(o['from'], o.at('from')),
          to: optionalTarget(o['to'], o.at('to')),
          directionDeg:
              nullable(o['directionDeg'], o.at('directionDeg'), number),
          strength: strength(),
          spec: nullable(o['spec'], o.at('spec'), particleSpec),
          extras: extras,
        );
      case 'wash':
        return WashStep(washSpec(o['spec'], o.at('spec')),
            strength: number(o['strength'], o.at('strength')), extras: extras);
      default:
        return LightingEnd(
          kind: nullable(o['kind'], o.at('kind'),
              (json, path) => enumValue(LightingKind.values, json, path)),
          target: optionalTarget(o['target'], o.at('target')),
          extras: extras,
        );
    }
  }

  WashSpec washSpec(Object? json, String path) {
    final o = object(json, path, const [
      'preset',
      'colours',
      'region',
      'target',
      'motion',
      'blend',
      'speed',
      'angleDeg',
    ]);
    return WashSpec(
      preset: nullable(o['preset'], o.at('preset'), lookId),
      colours: list(o['colours'], o.at('colours'), color),
      region: enumValue(WashRegion.values, o['region'], o.at('region')),
      target: optionalTarget(o['target'], o.at('target')),
      motion: enumValue(WashMotion.values, o['motion'], o.at('motion')),
      blend: enumValue(WashBlend.values, o['blend'], o.at('blend')),
      speed: number(o['speed'], o.at('speed')),
      angleDeg: number(o['angleDeg'], o.at('angleDeg')),
      extras: o.extras,
    );
  }

  ParticleSpec particleSpec(Object? json, String path) {
    final o = object(json, path, const [
      'preset',
      'shape',
      'sprite',
      'colours',
      'source',
      'speed',
      'directionDeg',
      'rate',
      'reach',
      'lifetime',
      'spread',
      'gravity',
      'size',
      'spin',
      'burst',
      'durationMs',
    ]);
    final raw = <String, Object?>{};
    final burst = o['burst'];
    if (burst is! bool) invalidAt(o.at('burst'), 'expected true or false');
    return ParticleSpec(
      preset: nullable(o['preset'], o.at('preset'), lookId),
      // A shape this version doesn't know is drawn as a dot (Decision 2).
      shape: open(o, 'shape', ParticleShape.values, ParticleShape.dot, raw),
      sprite: nullable(o['sprite'], o.at('sprite'),
          (json, path) => FigureRef(string(json, path))),
      colours: list(o['colours'], o.at('colours'), color),
      source: enumValue(ParticleSource.values, o['source'], o.at('source')),
      speed: number(o['speed'], o.at('speed')),
      directionDeg: nullable(o['directionDeg'], o.at('directionDeg'), number),
      rate: number(o['rate'], o.at('rate')),
      reach: number(o['reach'], o.at('reach')),
      lifetime: nullable(o['lifetime'], o.at('lifetime'), number),
      spread: number(o['spread'], o.at('spread')),
      gravity: number(o['gravity'], o.at('gravity')),
      size: number(o['size'], o.at('size')),
      spin: number(o['spin'], o.at('spin')),
      burst: burst,
      duration: nullable(o['durationMs'], o.at('durationMs'), duration),
      extras: JsonExtras({...o.extras.values, ...raw}),
    );
  }
}
