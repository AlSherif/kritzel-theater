// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../effects/effects_model.dart';
import 'effect_definitions.dart' show checkEffectDefinition;
import 'look_definition.dart';

// The typed values of a definition (plan scene-looks, Decision 2), read from its JSON object
// into the effects' parameter types. A value of the wrong type, or a grade, sky, time, weather
// or style value outside the range of `looks.v1.schema.json`, throws a [FormatException]: the
// codec then skips the definition (the rest load). The variants' and the toolkit's own types
// hold their ranges themselves (`clamped()`, the looks spike's rule). Pure Dart.

/// What a time of day does ([TimeLook]) and the sky bodies it asks for (keys of
/// [SkyBodiesLook]; merged with the variants' by [skyBodiesOf]).
typedef TimeValues = ({
  SceneTime? time,
  TimeLook look,
  Map<String, Object?> bodies,
});

/// A season's or a mood look's [LookStyle], its effects' motion (the lighting spike's
/// [EffectMood]), the sky bodies it asks for and the story tones it is the default of.
typedef StyleValues = ({
  LookStyle style,
  EffectMood motion,
  Map<String, Object?> bodies,
  List<String> tones,
});

/// A scene weather at day or night.
typedef WeatherValues = ({
  bool neutral,
  LookGrade grade,
  double fog,
  double shimmer,
  double glow,
  double sunGlow,
  double stars,
  String streams,
  bool clouds,
  bool thunder,
  Map<String, String> variants,
});

/// Reads every typed value of [d] once, so a broken definition throws (the codec's check).
void checkDefinition(LookDefinition d) {
  switch (d.axis) {
    case DefinitionAxis.time:
      timeValues(d);
    case DefinitionAxis.season || DefinitionAxis.mood:
      styleValues(d);
    case DefinitionAxis.weather:
      weatherValues(d, night: false);
      weatherValues(d, night: true);
    case DefinitionAxis.variant:
      variantValue(d);
    case DefinitionAxis.toolkit:
      final wash = _map(d.json['wash']), particles = _map(d.json['particles']);
      if (wash.isEmpty && particles.isEmpty) {
        throw const FormatException(
            'a toolkit preset without wash or particles');
      }
      if (wash.isNotEmpty) washFrom(wash);
      if (particles.isNotEmpty) particlesFrom(particles);
    case DefinitionAxis.effect:
      checkEffectDefinition(d);
  }
}

/// The time of day [d] (null: the axis's built-in neutral day).
TimeValues timeValues(LookDefinition? d) {
  final j = d?.json ?? const <String, Object?>{};
  final light = _map(j['light']);
  final glows = _map(j['glows']);
  // `corner` (the corner sky's sun and moon, gone since plan lights-quick-wins) is accepted and
  // unused (ADR-0026): the stage adds no sky bodies. So is `light.spreadDeg` (the time's beam,
  // gone with the same plan: the time's light is a pool on the scene's `lightOn` role).
  return (
    time: SceneTime.values.where((t) => t.name == d?.id).firstOrNull,
    look: TimeLook(
      grade: gradeFrom(j['grade']),
      sky: _sky(j['sky']),
      night: _num(j['night'], 0, 0, 1),
      nightColour: _colourOrNull(j['nightColour']),
      sun: _num(glows['sun'], 1, 0, 4),
      moon: _num(glows['moon'], 1, 0, 4),
      stars: _num(glows['stars'], 1, 0, 4),
      lamps: _num(glows['lamps'], 1, 0, 4),
      light: TimeLight(
        colour: _colour(light['colour'], 0xFFFFC46B),
        strength: _num(light['strength'], 0, 0, 1),
        side: _enum(TimeLightSide.values, light['side'], TimeLightSide.none),
        height: _num(light['height'], 0.35, 0, 1),
        pool: _num(light['pool'], 0.6, 0, 1),
      ),
    ),
    bodies: _bodies(j['bodies']),
  );
}

/// The season or mood look [d] (null: no look).
StyleValues styleValues(LookDefinition? d) {
  final j = d?.json ?? const <String, Object?>{};
  final g = _map(j['glow']);
  return (
    style: LookStyle(
      grade: gradeFrom(j['grade']),
      glow: GlowScale(
        strength: _num(g['strength'], 1, 0, 4),
        reach: _num(g['reach'], 1, 0.05, 3),
        core: _num(g['core'], 0, 0, 1),
        colour: _num(g['colour'], 1, 0, 2),
        rays: _num(g['rays'], 1, 0, 4),
        twinkle: _num(g['twinkle'], 1, 0, 3),
      ),
      particles: _num(j['particles'], 1, 0, 2),
      pace: j['pace'] == null
          ? null
          : _enum(TransitionPace.values, j['pace'], TransitionPace.normal),
      variants: _picks(j['variants']),
      nightDarken: _num(j['nightDarken'], 0, 0, 0.3),
    ),
    motion: _enum(EffectMood.values, j['motion'], EffectMood.cheerful),
    bodies: _bodies(j['bodies']),
    tones: [
      for (final t in _list(j['tones']))
        if (t is String) t else throw FormatException('not a tone: $t'),
    ],
  );
}

/// The weather [d] at day or [night] (a `night…` key wins at night; null: no weather).
WeatherValues weatherValues(LookDefinition? d, {required bool night}) {
  final j = d?.json ?? const <String, Object?>{};
  Object? at(String key) {
    final nightKey = 'night${key[0].toUpperCase()}${key.substring(1)}';
    return night && j.containsKey(nightKey) ? j[nightKey] : j[key];
  }

  final raw = j['streams'] ?? 'none';
  if (raw is! String) throw FormatException('not a stream: $raw');
  // A stream this version doesn't draw plays none (ADR-0026 rule 5).
  final streams = const {'rain', 'snow'}.contains(raw) ? raw : 'none';
  return (
    neutral: _bool(j['neutral'], false),
    grade: gradeFrom(at('grade')),
    fog: _num(at('fog'), 0, 0, 1),
    shimmer: _num(at('shimmer'), 0, 0, 1),
    glow: _num(at('glow'), 1, 0, 4),
    sunGlow: _num(j['sunGlow'], 1, 0, 4),
    stars: _num(j['stars'], 1, 0, 4),
    streams: streams,
    clouds: _bool(j['clouds'], false),
    thunder: _bool(j['thunder'], false),
    variants: _picks(j['variants']),
  );
}

/// The typed value of the variant [d] (throws for an unknown renderer).
Object variantValue(LookDefinition d) => switch (d.renderer) {
      'lightning' => lightningOf(d),
      'clouds' => cloudsOf(d),
      'rain' || 'snow' => streamOf(d),
      'stars' || 'sun' || 'moon' => skyBodiesOf([bodiesOf(d)]),
      'rainbow' => rainbowOf(d),
      'glow' => glowOf(d),
      _ => throw FormatException('unknown renderer ${d.renderer}'),
    };

/// The lightning of [d] (null or empty: the default diagonal bolt).
LightningLook lightningOf(LookDefinition? d) {
  final j = _map(d?.json['lightning']);
  if (j.isEmpty) return const LightningLook(shape: BoltShape.diagonal);
  return LightningLook(
    shape: _enum(BoltShape.values, j['shape'], BoltShape.diagonal),
    flashes: _num(j['flashes'], 2).round(),
    flash: _num(j['flash'], 0.6),
    sharp: _bool(j['sharp'], false),
    darkSky: _num(j['darkSky'], 0),
    boltWidth: _num(j['boltWidth'], 16),
    branches: _num(j['branches'], 0).round(),
    angleDeg: _num(j['angleDeg'], 0),
    length: _num(j['length'], 0.3),
    shake: _num(j['shake'], 1),
    boltColour: _colour(j['boltColour'], 0xFFFFE45C),
    edgeColour: _colour(j['edgeColour'], 0xFFE0A21A),
  ).clamped();
}

/// The clouds of [d].
CloudLook cloudsOf(LookDefinition? d) {
  final j = _map(d?.json['clouds']);
  final size = _list(j['size'] ?? const [220, 380]);
  if (size.length != 2) throw FormatException('not a size range: $size');
  return CloudLook(
    count: _num(j['count'], 7).round(),
    size: (_num(size[0], 220), _num(size[1], 380)),
    speed: _num(j['speed'], 26),
    alpha: _num(j['alpha'], 0.92),
    colours: _colours(j['colours']),
    band: _num(j['band'], 0.3),
    shade: _num(j['shade'], 0.12),
    wobble: _num(j['wobble'], 0),
  ).clamped();
}

/// The rain or snow of [d] (by its renderer).
StreamLook streamOf(LookDefinition? d) {
  final j = _map(d?.json[d.renderer ?? 'rain']);
  return StreamLook(
    count: _num(j['count'], 140).round(),
    speed: _num(j['speed'], 1),
    size: _num(j['size'], 1),
    slantDeg: _num(j['slantDeg'], 8),
    sway: _num(j['sway'], 1),
    alpha: _num(j['alpha'], 0.85),
    tint: _num(j['tint'], 0.2),
  ).clamped();
}

/// The rainbow of [d].
RainbowLook rainbowOf(LookDefinition? d) {
  final j = _map(d?.json['rainbow']);
  return RainbowLook(
    alpha: _num(j['alpha'], 0.82),
    glow: _num(j['glow'], 0.5),
    bandWidth: _num(j['bandWidth'], 1),
    twoArcs: _bool(j['twoArcs'], false),
    pale: _num(j['pale'], 0),
  ).clamped();
}

/// The magic glow of [d].
MagicGlowLook glowOf(LookDefinition? d) {
  final j = _map(d?.json['glow']);
  return MagicGlowLook(
    colours: _colours(j['colours']),
    cycleHz: _num(j['cycleHz'], 0),
    strength: _num(j['strength'], 0.7),
    reach: _num(j['reach'], 0.5),
    pulseHz: _num(j['pulseHz'], 0.5),
    sparkles: _num(j['sparkles'], 0),
  ).clamped();
}

/// The sky-body keys of [d] (empty when it has none).
Map<String, Object?> bodiesOf(LookDefinition? d) => _bodies(d?.json['bodies']);

/// The sky bodies of [layers] merged in order (a later layer's keys win).
SkyBodiesLook skyBodiesOf(List<Map<String, Object?>> layers) {
  final j = <String, Object?>{for (final l in layers) ...l};
  return SkyBodiesLook(
    sunScale: _num(j['sunScale'], 1),
    moonScale: _num(j['moonScale'], 1),
    rays: _num(j['rays'], 12).round(),
    moonFull: _bool(j['moonFull'], false),
    starCount: _num(j['starCount'], 1),
    starSize: _num(j['starSize'], 1),
    twinkle: _num(j['twinkle'], 1),
    glow: _num(j['glow'], 1),
    sunGlow: _num(j['sunGlow'], 1),
    moonGlow: _num(j['moonGlow'], 1),
    droop: _num(j['droop'], 0),
  ).clamped();
}

/// A colour wash from its parameters (a preset's, or the writer's own).
ColourWashSpec washFrom(Map<String, Object?> j) => ColourWashSpec(
      colours: _colours(j['colours']),
      region: _enum(WashRegion.values, j['region'], WashRegion.stage),
      motion: _enum(WashMotion.values, j['motion'], WashMotion.still),
      blend: _enum(WashBlend.values, j['blend'], WashBlend.tint),
      strength: _num(j['strength'], 0.35),
      speed: _num(j['speed'], 3),
      angleDeg: _num(j['angleDeg'], 0),
      radius: _num(j['radius'], 0.3),
    ).clamped();

/// Custom particles from their parameters (a preset's, or the writer's own).
ParticleSpec particlesFrom(Map<String, Object?> j) => ParticleSpec(
      shape: _enum(ToolkitShape.values, j['shape'], ToolkitShape.star),
      colours: _colours(j['colours']),
      source: _enum(ParticleSource.values, j['source'], ParticleSource.point),
      speed: _num(j['speed'], 160),
      directionDeg: _numOrNull(j['directionDeg']),
      rate: _num(j['rate'], 20),
      reach: _num(j['reach'], 400),
      lifetime: _numOrNull(j['lifetime']),
      spread: _num(j['spread'], 30),
      gravity: _num(j['gravity'], 0),
      size: _num(j['size'], 36),
      spin: _num(j['spin'], 1),
      burst: _bool(j['burst'], false),
      duration: _numOrNull(j['duration']),
    ).clamped();

/// A grade from its parameters (empty: [LookGrade.neutral]).
LookGrade gradeFrom(Object? raw) {
  final j = _map(raw);
  if (j.isEmpty) return LookGrade.neutral;
  return LookGrade(
    saturation: _num(j['saturation'], 1, 0.3, 1.8),
    contrast: _num(j['contrast'], 1, 0.6, 1.5),
    level: _num(j['level'], 1, 0.4, 1.3),
    tint: _colour(j['tint'], 0xFFFFFFFF),
    tintAmount: _num(j['tintAmount'], 0, 0, 0.45),
    warm: _num(j['warm'], 1, 0.3, 1.8),
    green: _num(j['green'], 1, 0.3, 1.8),
    cool: _num(j['cool'], 1, 0.3, 1.8),
    shadows: _colour(j['shadows'], 0xFF808080),
    highlights: _colour(j['highlights'], 0xFF808080),
    split: _num(j['split'], 0, 0, 0.4),
    vignette: _num(j['vignette'], 0, 0, 0.65),
    vignetteColour: _colour(j['vignetteColour'], 0xFF000000),
  );
}

SkyGrade _sky(Object? raw) {
  final j = _map(raw);
  if (j.isEmpty) return SkyGrade.none;
  return SkyGrade(
    colour: _colour(j['colour'], 0xFFFFFFFF),
    amount: _num(j['amount'], 0, 0, 0.7),
    height: _num(j['height'], 0.45, 0, 1),
    softness: _num(j['softness'], 0.6, 0, 1),
    keep: _num(j['keep'], 0.6, 0, 1),
  );
}

Map<String, Object?> _bodies(Object? raw) {
  final j = _map(raw);
  for (final MapEntry(:key, :value) in j.entries) {
    if (value is! num && value is! bool) {
      throw FormatException('not a sky-body value: $key = $value');
    }
  }
  return j;
}

Map<String, String> _picks(Object? raw) => {
      for (final MapEntry(:key, :value) in _map(raw).entries)
        key: value is String
            ? value
            : throw FormatException('not an id: $value'),
    };

Map<String, Object?> _map(Object? raw) => switch (raw) {
      null => const {},
      final Map<String, Object?> m => m,
      _ => throw FormatException('not an object: $raw'),
    };

List<Object?> _list(Object? raw) => switch (raw) {
      null => const [],
      final List<Object?> l => l,
      _ => throw FormatException('not a list: $raw'),
    };

bool _bool(Object? raw, bool fallback) => switch (raw) {
      null => fallback,
      final bool b => b,
      _ => throw FormatException('not a boolean: $raw'),
    };

/// A closed value: an unknown name (a newer file's) takes [fallback] (ADR-0026 rule 5).
T _enum<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw == null) return fallback;
  if (raw is! String) throw FormatException('not a name: $raw');
  return values.where((v) => v.name == raw).firstOrNull ?? fallback;
}

double _num(Object? raw, double fallback,
    [double min = double.negativeInfinity, double max = double.infinity]) {
  final value = switch (raw) {
    null => fallback,
    final num n => n.toDouble(),
    _ => throw FormatException('not a number: $raw'),
  };
  if (value < min || value > max) {
    throw FormatException('out of range $min..$max: $value');
  }
  return value;
}

double? _numOrNull(Object? raw) => raw == null ? null : _num(raw, 0);

int _colour(Object? raw, int fallback) => _colourOrNull(raw) ?? fallback;

final _colourPattern = RegExp(r'^#[0-9A-Fa-f]{6}$');

int? _colourOrNull(Object? raw) {
  if (raw == null) return null;
  if (raw is! String || !_colourPattern.hasMatch(raw)) {
    throw FormatException('not a colour: $raw');
  }
  return 0xFF000000 | int.parse(raw.substring(1), radix: 16);
}

List<int> _colours(Object? raw) =>
    [for (final c in _list(raw)) _colour(c, 0xFFFFFFFF)];
