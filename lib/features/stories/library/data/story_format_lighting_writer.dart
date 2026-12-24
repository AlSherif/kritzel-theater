// SPDX-License-Identifier: AGPL-3.0-or-later

/// The writer of the story format's looks and lights (format v5; plan script-format-v5,
/// Decision 10): the story's and the scenes' looks, the changes, the lighting steps with their
/// targets and the toolkit's specs. A closed value read as its fallback is written back as read
/// (its raw value kept in the object's extras, ADR-0026, rule 2a).
library;

import 'package:kritzel_theater/features/stories/script/script.dart';

import 'story_format_json.dart';

/// Writes the lighting objects of a format v5 document; [point], [number] and [color] are the
/// story writer's, so both write values alike.
class LightingWriter {
  LightingWriter(
      {required this.point, required this.number, required this.color});

  final Map<String, Object?> Function(StagePoint point, String path) point;
  final double Function(double value, String path) number;
  final String Function(int argb, String path) color;

  /// [value]'s name, or the raw value [extras] keep under [key] when [value] is the [fallback]
  /// a value this version doesn't know was read as.
  static String _open<T extends Enum>(
          T value, T fallback, JsonExtras extras, String key) =>
      switch (extras[key]) {
        final String raw when value == fallback => raw,
        _ => value.name,
      };

  Map<String, Object?> storyLook(StoryLook look) => withExtras({
        'mood': look.mood.id,
        'season': look.season.id,
      }, look.extras);

  Map<String, Object?> sceneLook(SceneLook look) => withExtras({
        'weather': look.weather.id,
        'time': look.time.id,
        'nightStrength': _open(look.nightStrength, TimeStrength.normal,
            look.extras, 'nightStrength'),
        'lightOn': look.lightOn?.value,
        'lightSources': _open(
            look.lightSources, LightSources.auto, look.extras, 'lightSources'),
        'skyBodies':
            _open(look.skyBodies, SkyBodies.auto, look.extras, 'skyBodies'),
        'variants': {
          for (final MapEntry(:key, :value) in look.variants.entries)
            key: value.id,
        },
        'mood': look.mood?.id,
        'season': look.season?.id,
      }, look.extras);

  /// A change's own object (a transition's `change`, the story's `opening` and `closing`).
  Map<String, Object?> change(Change change, String path) {
    final extras = change.changeExtras;
    return withExtras({
      'kind': _open(change.kind, ChangeKind.fade, extras, 'kind'),
      'pace': _open(change.pace, ChangePace.normal, extras, 'pace'),
      'colour': _open(change.colour, ChangeColour.paper, extras, 'colour'),
      'edge': _open(change.edge, ChangeEdge.soft, extras, 'edge'),
      'at': switch (change.at) {
        null => null,
        final at => point(at, '$path.at'),
      },
      'toward': change.toward?.name,
    }, extras);
  }

  Map<String, Object?> target(LightTarget target, String path) => withExtras(
      switch (target) {
        RoleTarget(:final role) => {'type': 'role', 'role': role.value},
        PointTarget(:final at) => {
            'type': 'point',
            'at': point(at, '$path.at')
          },
        LightSourceTarget(:final kind, :final index) => {
            'type': 'lightSource',
            'kind': kind.id,
            'index': index,
          },
        FigureTarget(:final figure) => {'type': 'figure', 'figure': figure.id},
        AmbientSource(:final id) => {'type': 'ambient', 'id': id.id},
      },
      target.extras);

  Map<String, Object?>? optionalTarget(LightTarget? target, String path) =>
      target == null ? null : this.target(target, path);

  /// A lighting step's known keys (its extras are added by the story writer); null when [step]
  /// isn't one.
  Map<String, Object?>? step(TimelineStep step, String path) => switch (step) {
        LookStep() => {
            'type': 'look',
            'weather': step.weather?.id,
            'time': step.time?.id,
            'nightStrength': step.nightStrength?.name,
            'season': step.season?.id,
            'mood': step.mood?.id,
            'lightSources': step.lightSources?.name,
            'skyBodies': step.skyBodies?.name,
            'pace': step.pace.name,
          },
        GlowStep(:final target, :final strength, :final colour) => {
            'type': 'glow',
            'target': this.target(target, '$path.target'),
            'strength': strength.name,
            'colour': colour?.id,
          },
        FocusStep(:final target, :final hint, :final strength) => {
            'type': 'focus',
            'target': this.target(target, '$path.target'),
            'hint': hint.name,
            'strength': strength.name,
          },
        LightStep(
          :final from,
          :final to,
          :final colour,
          :final strength,
          :final flicker,
          :final edge
        ) =>
          {
            'type': 'light',
            'from': target(from, '$path.from'),
            'to': target(to, '$path.to'),
            'colour': colour.id,
            'strength': strength.name,
            'flicker': flicker?.id,
            'edge': edge?.id,
          },
        ParticlesStep(
          :final kind,
          :final from,
          :final to,
          :final directionDeg,
          :final strength,
          :final spec,
        ) =>
          {
            'type': 'particles',
            'kind': kind.name,
            'from': optionalTarget(from, '$path.from'),
            'to': optionalTarget(to, '$path.to'),
            'directionDeg': directionDeg == null
                ? null
                : number(directionDeg, '$path.directionDeg'),
            'strength': strength.name,
            'spec': spec == null ? null : particleSpec(spec, '$path.spec'),
          },
        WashStep(:final spec, :final strength) => {
            'type': 'wash',
            'spec': washSpec(spec, '$path.spec'),
            'strength': number(strength, '$path.strength'),
          },
        LightingEnd(:final kind, :final target) => {
            'type': 'lightingEnd',
            'kind': kind?.name,
            'target': optionalTarget(target, '$path.target'),
          },
        _ => null,
      };

  Map<String, Object?> washSpec(WashSpec spec, String path) => withExtras({
        'preset': spec.preset?.id,
        'colours': [
          for (final (i, c) in spec.colours.indexed)
            color(c, '$path.colours[$i]'),
        ],
        'region': spec.region.name,
        'target': optionalTarget(spec.target, '$path.target'),
        'motion': spec.motion.name,
        'blend': spec.blend.name,
        'speed': number(spec.speed, '$path.speed'),
        'angleDeg': number(spec.angleDeg, '$path.angleDeg'),
      }, spec.extras);

  Map<String, Object?> particleSpec(ParticleSpec spec, String path) {
    double? maybe(double? value, String key) =>
        value == null ? null : number(value, '$path.$key');
    return withExtras({
      'preset': spec.preset?.id,
      'shape': _open(spec.shape, ParticleShape.dot, spec.extras, 'shape'),
      'sprite': spec.sprite?.id,
      'colours': [
        for (final (i, c) in spec.colours.indexed)
          color(c, '$path.colours[$i]'),
      ],
      'source': spec.source.name,
      'speed': number(spec.speed, '$path.speed'),
      'directionDeg': maybe(spec.directionDeg, 'directionDeg'),
      'rate': number(spec.rate, '$path.rate'),
      'reach': number(spec.reach, '$path.reach'),
      'lifetime': maybe(spec.lifetime, 'lifetime'),
      'spread': number(spec.spread, '$path.spread'),
      'gravity': number(spec.gravity, '$path.gravity'),
      'size': number(spec.size, '$path.size'),
      'spin': number(spec.spin, '$path.spin'),
      'burst': spec.burst,
      'durationMs': spec.duration?.inMilliseconds,
    }, spec.extras);
  }
}
