// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../effects/effects_model.dart';
import 'effect_definitions.dart' show checkEffectDefinition;
import 'look_definition.dart';

// The typed values of a definition (plan scene-looks, Decision 2), read from its JSON object
// into the effects' parameter types. A value of the wrong type, or a grade, time, weather or
// style value outside the range of `looks.v2.schema.json`, throws a [FormatException]: the
// codec then skips the definition (the rest load). A time or weather of a looks version 1 file
// (`LookDefinition.version`) is read through [rigFromVersion1] and [weatherFromVersion1]
// (plan light-rig, Decision 4). The variants' and the toolkit's own types
// hold their ranges themselves (`clamped()`, the looks spike's rule). Pure Dart.

/// What a time of day does: its definition's id ([id]: the one whose values play, an alias
/// resolved), its light ([TimeLook]) and the sky bodies it asks for (keys of [SkyBodiesLook];
/// merged with the variants' by [skyBodiesOf]).
typedef TimeValues = ({
  String id,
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

/// A scene weather at day or night: whether it leaves the stage as drawn ([neutral]), what it
/// does to the light rig ([rig]), its factors on the drawn lights' glows ([glow], [sunGlow]) and
/// the night's stars ([stars]), its falling weather ([streams], [clouds], [thunder]), its
/// default effect variants and what it does to the drawn clouds ([cloudDark], [cloudDrift]; plan
/// drawn-clouds).
typedef WeatherValues = ({
  bool neutral,
  WeatherLook rig,
  double glow,
  double sunGlow,
  double stars,
  String streams,
  bool clouds,
  bool thunder,
  Map<String, String> variants,
  double? afterRain,
  double cloudDark,
  double cloudDrift,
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

/// The time of day [d] (null: the axis's built-in neutral time, the picture as drawn). A time
/// with `aliasOf` plays the time [find] gives for that id with its own `key` values over the
/// other's (`sunrise` plays `dawn` with a stronger, higher key); without [find] (the codec's
/// check) only its own values are read. A definition from a looks version 1 file is read through
/// [rigFromVersion1].
TimeValues timeValues(LookDefinition? d,
    {LookDefinition? Function(String id)? find}) {
  final j = d?.json ?? const <String, Object?>{};
  final aliasOf = j['aliasOf'];
  if (aliasOf != null) {
    if (aliasOf is! String) throw FormatException('not an id: $aliasOf');
    final target = find?.call(aliasOf);
    final own = _map(j['key']);
    if (target == null || target.json['aliasOf'] != null) {
      // Checked alone, or an alias of an alias or of nothing: its own key over the neutral.
      return (
        id: d!.id,
        look: TimeLook.neutral.withKey(_key(own, KeyLight.none)),
        bodies: _bodies(j['bodies']),
      );
    }
    final base = timeValues(target);
    return (
      id: base.id,
      look: base.look.withKey(_key(own, base.look.key)),
      bodies: {...base.bodies, ..._bodies(j['bodies'])},
    );
  }
  if (d == null) {
    return (
      id: neutralIds[DefinitionAxis.time]!,
      look: TimeLook.neutral,
      bodies: const {}
    );
  }
  final glows = _map(j['glows']);
  final factors = (
    sun: _num(glows['sun'], 1, 0, 4),
    moon: _num(glows['moon'], 1, 0, 4),
    stars: _num(glows['stars'], 1, 0, 4),
    lamps: _num(glows['lamps'], 1, 0, 4),
  );
  if (d.version < 2) {
    return (
      id: d.id,
      look: rigFromVersion1(j, id: d.id, glows: factors),
      bodies: _bodies(j['bodies']),
    );
  }
  final ambient = _map(j['ambient']);
  final glow = _map(j['glow']);
  _bool(j['offered'], true);
  return (
    id: d.id,
    look: TimeLook(
      sky: _colour(ambient['sky'], 0xFFFFFFFF),
      ground: _colour(ambient['ground'], 0xFFFFFFFF),
      key: _key(_map(j['key']), KeyLight.none),
      glow: glow.isEmpty ? null : _colour(glow['colour'], 0xFFFFFFFF),
      glowStrength: _num(glow['strength'], 0.2, 0, 1),
      glowReach: _num(glow['reach'], 0.5, 0.1, 1),
      isNight: _bool(j['night'], false),
      hasSky: _bool(j['sky'], true),
      order: _numOrNull(j['order']) == null ? null : _num(j['order'], 0, 0, 1),
      sun: factors.sun,
      moon: factors.moon,
      stars: factors.stars,
      lamps: factors.lamps,
      dark: _dark(j['dark']),
      drawnMoon: _drawnMoon(j['drawnMoon']),
    ),
    bodies: _bodies(j['bodies']),
  );
}

/// The `dark` block of a time (plan light-sources-and-shapes): null without one.
DarkLook? _dark(Object? raw) {
  if (raw == null) return null;
  final j = _map(raw);
  return DarkLook(
    reach: _num(j['reach'], 1, 0.1, 1),
    falloff: _num(j['falloff'], 0, 0, 16),
    contourGlow: _num(j['contourGlow'], 0, 0, 1),
    speakerGlow: _num(j['speakerGlow'], 0, 0, 1),
    glowColour: _colour(j['glowColour'], 0xFFAFC0E6),
    glowWidth: _num(j['glowWidth'], 0.012, 0.001, 0.1),
  );
}

/// The `drawnMoon` block of a time (the light a drawn moon gives it): null without one.
DrawnMoonLight? _drawnMoon(Object? raw) {
  if (raw == null) return null;
  final j = _map(raw);
  return DrawnMoonLight(
    colour: _colour(j['colour'], 0xFFC9D9FF),
    strength: _num(j['strength'], 0, 0, 1),
    halo: _num(j['halo'], 0, 0, 1),
    haloReach: _num(j['haloReach'], 0.25, 0.05, 1),
  );
}

/// A light source of `toolkit.json`'s `sources` (plan light-sources-and-shapes, T1): throws a
/// [FormatException] for a wrong type or a value out of range (the source is then left out and
/// the built-in one plays).
LightSourceLook lightSourceFrom(Object? raw) {
  final j = _map(raw);
  final kelvin = _numOrNull(j['kelvin']);
  if (kelvin != null && (kelvin < 1000 || kelvin > 40000)) {
    throw FormatException('out of range 1000..40000: $kelvin');
  }
  final colour = _colourOrNull(j['colour']) ??
      (kelvin != null
          ? kelvinColour(kelvin, toWhite: 0.4)
          : throw const FormatException('a source without colour or kelvin'));
  final flicker = j['flicker'];
  if (flicker != null && flicker is! String) {
    throw FormatException('not a flicker: $flicker');
  }
  final ry = _numOrNull(j['ry']);
  final max = _numOrNull(j['radiusMax']);
  return LightSourceLook(
    kelvin: kelvin,
    colour: colour,
    colours: _colours(j['colours']),
    radius: _num(j['radius'], 0.5, 0.01, 2),
    ry: ry == null ? null : _num(ry, 0.5, 0.01, 2),
    radiusMax: max == null ? null : _num(max, 0.5, 0.01, 2),
    inner: _num(j['inner'], 0.35, 0, 1),
    flicker: SourceFlicker.of(flicker),
    pool: _bool(j['pool'], false),
    strength: _num(j['strength'], 0.75, 0, 1),
  );
}

/// A key light from its parameters over [base] (a missing value keeps [base]'s): `kelvin` or
/// `colour` (the colour wins), `strength` (0..1), `arc` (degrees, −30..210) and `moon`.
KeyLight _key(Map<String, Object?> j, KeyLight base) {
  final colour = _colourOrNull(j['colour']);
  final kelvin = _numOrNull(j['kelvin']);
  if (kelvin != null && (kelvin < 1000 || kelvin > 40000)) {
    throw FormatException('out of range 1000..40000: $kelvin');
  }
  return KeyLight(
    colour: colour ?? (kelvin != null ? kelvinColour(kelvin) : base.colour),
    strength: _num(j['strength'], base.strength, 0, 1),
    arc: _num(j['arc'], base.arc, -30, 210),
    moon: _bool(j['moon'], base.moon),
  );
}

/// A time of day of looks version 1 read as a rig definition (plan light-rig, Decision 4): its
/// `night` share, `nightColour` and `grade` give the ambient pair, `light.side` and
/// `light.height` the key's arc. The pair goes from `noon`'s (times the grade's level, tinted by
/// its tint) toward the night's by 1.6 × the night share (the night's pair, or the night colour
/// at 1.35 × its luminance, at least [minAmbientLuminance]); a low sun's key is its light at its
/// side, the moon's at 40°; a day without a light gets noon's sun, a night none. Its order in the
/// day comes from its id (`day`, `sunrise`, `sunset`, `night`, `moonlitNight`), else from its
/// light's side. The six version 1 times land within 0.05 ambient luminance of their version 2
/// entries (`look_definitions_test.dart`).
TimeLook rigFromVersion1(Map<String, Object?> j,
    {required String id,
    ({
      double sun,
      double moon,
      double stars,
      double lamps
    }) glows = (sun: 1, moon: 1, stars: 1, lamps: 1)}) {
  final night = _num(j['night'], 0, 0, 1);
  final nightColour = _colourOrNull(j['nightColour']);
  final grade = gradeFrom(j['grade']);
  final light = _map(j['light']);
  final side = light['side'] ?? 'none';
  if (side is! String) throw FormatException('not a name: $side');
  final strength = _num(light['strength'], 0, 0, 1);
  final height = _num(light['height'], 0.35, 0, 1);
  final lightColour = _colour(light['colour'], 0xFFFFC46B);
  _num(light['pool'], 0.6, 0, 1);
  int day(int argb) {
    final levelled = _scaled(argb, grade.level);
    return grade.tintAmount <= 0
        ? levelled
        : _keepLuma(mixLinear(levelled, grade.tint, grade.tintAmount),
            lumaOf(levelled));
  }

  final (int, int) nightPair;
  if (nightColour == null) {
    nightPair = (_v1NightSky, _v1NightGround);
  } else {
    final c = _keepLuma(
        nightColour, math.max(minAmbientLuminance, 1.35 * lumaOf(nightColour)));
    nightPair = (c, c);
  }
  final n = (night * 1.6).clamp(0.0, 1.0);
  final isNight = night >= 0.5;
  final elevation = ((0.5 - height) * 100).clamp(2.0, 85.0);
  final key = switch (side) {
    'left' when strength > 0 =>
      KeyLight(colour: lightColour, strength: strength, arc: elevation),
    'right' when strength > 0 =>
      KeyLight(colour: lightColour, strength: strength, arc: 180 - elevation),
    'moon' when strength > 0 =>
      KeyLight(colour: lightColour, strength: strength, arc: 40, moon: true),
    _ when !isNight =>
      KeyLight(colour: kelvinColour(5600), strength: 0.16, arc: 90),
    _ => const KeyLight(arc: 200),
  };
  final hasSky = !(isNight && glows.sun == 0 && glows.moon == 0);
  return TimeLook(
    // Mixed in the stored (sRGB) values, as version 1's night grade darkened: in linear light a
    // dusk would keep nearly all of the day's brightness.
    sky: lerpArgb(day(_v1DaySky), nightPair.$1, n),
    ground: lerpArgb(day(_v1DayGround), nightPair.$2, n),
    key: key,
    isNight: isNight,
    hasSky: hasSky,
    order: switch (id) {
      'day' || 'noon' => 0.25,
      'sunrise' || 'dawn' => 0.0,
      'sunset' => 0.58,
      'night' || 'moonlitNight' => 0.86,
      _ when !hasSky => null,
      _ when isNight => 0.86,
      _ => switch (side) { 'left' => 0.05, 'right' => 0.58, _ => 0.25 },
    },
    sun: glows.sun,
    moon: glows.moon,
    stars: glows.stars,
    lamps: glows.lamps,
  );
}

// The version 2 pairs the version 1 mapping goes between (noon's and the night's).
const _v1DaySky = 0xFFDDE6F5, _v1DayGround = 0xFFF0EEE6;
const _v1NightSky = 0xFF2B3870, _v1NightGround = 0xFF3A4A84;

int _scaled(int argb, double f) {
  int ch(int shift) => (((argb >> shift) & 0xFF) * f).round().clamp(0, 255);
  return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
}

/// [argb] scaled to the luminance [luma] (its hue kept).
int _keepLuma(int argb, double luma) {
  final l = lumaOf(argb);
  return l < 0.001 ? argb : _scaled(argb, luma / l);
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

/// The weather [d] at day or [night] (a `night…` key wins at night; null: no weather). A
/// definition from a looks version 1 file is read through [weatherFromVersion1].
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
  final WeatherLook rig;
  if (d == null) {
    rig = WeatherLook.clear;
  } else if (d.version < 2) {
    rig = weatherFromVersion1(j, night: night);
  } else {
    final fog = _map(j['fog']);
    final edge = _map(j['edgeGlow']);
    rig = WeatherLook(
      ambientMul: _colour(j['ambientMul'], 0xFFFFFFFF),
      groundMul: _num(j['groundMul'], 1, 0.5, 1.5),
      keyMul: _num(j['keyMul'], 1, 0, 2),
      saturation: _num(j['saturation'], 1, 0.3, 1.8),
      contrast: _num(j['contrast'], 1, 0.6, 1.5),
      shadows: _shadows(j['shadows']),
      fog: _colour(fog['colour'], 0xFFDADFE4),
      fogTop: _num(fog['top'], 0, 0, 1),
      fogBottom: _num(fog['bottom'], 0, 0, 1),
      skyBand: _num(j['skyBand'], 0, 0, 1),
      glowMul: _numOrNull(edge['factor']) == null
          ? null
          : _num(edge['factor'], 1, 0, 3),
      glow: _colourOrNull(edge['colour']),
      glowStrength: _num(edge['strength'], 0.16, 0, 1),
      glowReach: _num(edge['reach'], 0.4, 0.1, 1),
    );
  }
  return (
    neutral: _bool(j['neutral'], false),
    rig: rig,
    glow: _num(at('glow'), 1, 0, 4),
    sunGlow: _num(j['sunGlow'], 1, 0, 4),
    stars: _num(j['stars'], 1, 0, 4),
    streams: streams,
    clouds: _bool(j['clouds'], false),
    thunder: _bool(j['thunder'], false),
    variants: _picks(j['variants']),
    afterRain: _numOrNull(_map(j['afterRain'])['strength']) == null
        ? null
        : _num(_map(j['afterRain'])['strength'], 0.6, 0, 1),
    cloudDark: _num(j['cloudDark'], 0, 0, 1),
    cloudDrift: _num(j['cloudDrift'], 0, 0, 200),
  );
}

/// A weather of looks version 1 read as what it does to the rig (plan light-rig, Decision 4):
/// its grade's saturation and contrast; its level and tint as the ambient's factor; its sun
/// glow as the key's factor (below 0.75 the key casts no shadows: the quick wins' clear sky);
/// its fog amount as the veil (0.6 → 0.42 at the top to 0.16 at the bottom); a cloudy one's
/// darker level as the sky band.
WeatherLook weatherFromVersion1(Map<String, Object?> j, {required bool night}) {
  Object? at(String key) {
    final nightKey = 'night${key[0].toUpperCase()}${key.substring(1)}';
    return night && j.containsKey(nightKey) ? j[nightKey] : j[key];
  }

  final grade = gradeFrom(at('grade'));
  final fog = _num(at('fog'), 0, 0, 1);
  _num(at('shimmer'), 0, 0, 1);
  final sunGlow = _num(j['sunGlow'], 1, 0, 4);
  final white = _scaled(0xFFFFFFFF, grade.level.clamp(0.0, 1.0));
  final mul = grade.tintAmount <= 0
      ? white
      : _keepLuma(
          mixLinear(white, grade.tint, grade.tintAmount * 2), lumaOf(white));
  return WeatherLook(
    ambientMul: mul,
    keyMul: sunGlow >= 0.75 ? 1 : (sunGlow - 0.3).clamp(0.0, 1.0),
    saturation: grade.saturation,
    contrast: grade.contrast,
    shadows: sunGlow >= 0.75 ? RigShadows.real : RigShadows.none,
    fogTop: (fog * 0.7).clamp(0.0, 1.0),
    fogBottom: (fog * 0.27).clamp(0.0, 1.0),
    skyBand:
        _bool(j['clouds'], false) ? (1 - grade.level).clamp(0.0, 0.5) * 2 : 0,
  );
}

RigShadows _shadows(Object? raw) => switch (raw) {
      null || true || 'real' => RigShadows.real,
      false || 'none' => RigShadows.none,
      'soft' => RigShadows.soft,
      // An unknown word (a newer file's) casts none (ADR-0026 rule 5).
      final String _ => RigShadows.none,
      _ => throw FormatException('not a shadows value: $raw'),
    };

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
    streak: _num(j['streak'], 1),
    slant: j['slant'] == null ? null : _num(j['slant'], 0),
    glint: _num(j['glint'], 0.025),
    splash: _bool(j['splash'], d?.renderer != 'snow'),
  ).clamped();
}

/// The rainbow of [d] (plan weather-renderers, revision 4: a soft shimmer). A definition with
/// only the keys of the paper rainbow (`alpha`, `glow`, `twoArcs`, `bandWidth`, looks version
/// 1's rainbow) is read through their mapping: `alpha` ÷ 0.9 the strength, `twoArcs` a second
/// bow at 1.5 times also at lean, `bandWidth` the width, `glow` ÷ 0.55 × 0.8 the glow strip.
BowLook rainbowOf(LookDefinition? d) {
  final j = _map(d?.json['rainbow']);
  const newKeys = {
    'strength', 'secondary', 'band', 'lift', 'width', 'soft', 'pale', //
    'shimmer', 'bloom', 'sparkle', 'secondaryLean', 'glintEvery', 'glowStrip',
  };
  final old = j.isNotEmpty &&
      !j.keys.any((k) => newKeys.contains(k) && k != 'pale') &&
      j.keys.any(
          (k) => const {'alpha', 'glow', 'twoArcs', 'bandWidth'}.contains(k));
  if (old) {
    final twoArcs = _bool(j['twoArcs'], false);
    return BowLook(
      strength: _num(j['alpha'], 0.9) / 0.9,
      secondary: twoArcs ? 1.5 : 1,
      secondaryLean: twoArcs,
      width: _num(j['bandWidth'], 1),
      pale: _num(j['pale'], 0),
      glowStrip: _num(j['glow'], 0.55) / 0.55 * 0.8,
    ).clamped();
  }
  final sparkle = _list(j['sparkle'] ?? const [14, 8]);
  if (sparkle.length != 2) {
    throw FormatException('not a sparkle pair: $sparkle');
  }
  return BowLook(
    strength: _num(j['strength'], 1),
    secondary: _num(j['secondary'], 1),
    secondaryLean: _bool(j['secondaryLean'], false),
    band: _num(j['band'], 1),
    lift: _num(j['lift'], 1),
    width: _num(j['width'], 1),
    soft: _num(j['soft'], 1),
    pale: _num(j['pale'], 0),
    shimmer: _num(j['shimmer'], 1),
    bloom: _num(j['bloom'], 1.5),
    sparkle: (_num(sparkle[0], 14).round(), _num(sparkle[1], 8).round()),
    glintEvery: _num(j['glintEvery'], 0),
    glowStrip: _num(j['glowStrip'], 0.8),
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
    moonFull: _bool(j['moonFull'], false),
    starCount: _num(j['starCount'], 1),
    starSize: _num(j['starSize'], 1),
    twinkle: _num(j['twinkle'], 1),
    glow: _num(j['glow'], 1),
    sunGlow: _num(j['sunGlow'], 1),
    moonGlow: _num(j['moonGlow'], 1),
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
