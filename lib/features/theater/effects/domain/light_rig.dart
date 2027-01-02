// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

// The stage's light rig (plan light-rig; ADR-0036 "The stage's light is one rig"; the lights
// round, 2026-12-25, section 4.1): one rig per scene, computed in the grade's one pass, so light
// multiplies the drawing instead of being painted over it:
//
//   colour = drawing × light, light = mix(sky, ground, y) + key × sideFalloff, clamped,
//
// of whose dark each practical takes its share (`withPracticals` in `stage_grade.frag`),
// then the rig's saturation and contrast, the fog veil and the edge glow as a screen term. The
// times of day give the ambient pair and the key (the sun or the moon on its arc), the weathers
// scale them ([rigOf]); a change of time mixes two rigs ([mixRigs]). Pure Dart.

/// How the key casts the figures' shadows: not at all (clouds, rain, storm, fog), only the mild
/// shadow under the feet ([soft]: snow), or by its arc and strength ([real]).
enum RigShadows { none, soft, real }

/// The key light: the sun (or the moon, [moon]) on its arc. [colour] (opaque ARGB) and
/// [strength] (0..1, 0 = no key) light the picture; [arc] is its place on the sun's path in
/// degrees: 0 the left horizon, 90 overhead, 180 the right horizon (morning from the left,
/// evening from the right, as children draw east and west). Below the horizon (under 0 or over
/// 180) it doesn't shine ([shining]).
final class KeyLight {
  const KeyLight({
    this.colour = 0xFFFFFFFF,
    this.strength = 0,
    this.arc = 90,
    this.moon = false,
  });

  /// No key.
  static const KeyLight none = KeyLight();

  final int colour;
  final double strength;
  final double arc;
  final bool moon;

  /// The strength it lights with now: [strength], fading out over the last two degrees above
  /// the horizon and 0 below it.
  double get shining =>
      strength *
      ((arc / 2).clamp(0.0, 1.0) * ((180 - arc) / 2).clamp(0.0, 1.0));

  KeyLight copyWith({int? colour, double? strength, double? arc}) => KeyLight(
        colour: colour ?? this.colour,
        strength: strength ?? this.strength,
        arc: arc ?? this.arc,
        moon: moon,
      );

  @override
  bool operator ==(Object other) =>
      other is KeyLight &&
      other.colour == colour &&
      other.strength == strength &&
      other.arc == arc &&
      other.moon == moon;

  @override
  int get hashCode => Object.hash(colour, strength, arc, moon);

  @override
  String toString() =>
      'KeyLight(#${(colour & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}, '
      '${strength.toStringAsFixed(3)}, arc ${arc.toStringAsFixed(1)}'
      '${moon ? ', moon' : ''})';
}

/// The light a drawn moon gives a time without a key of its own (owner, 2027-01-02: a moon in a
/// plain night glowed, but lit nothing and cast no shadow; `drawnMoon` in `times.json`): its
/// [colour] (opaque ARGB) and [strength] as the key, clearly under the moonlit night's, and the
/// [halo] (0..1, a screen term) round it in the sky, reaching [haloReach] of the picture's width.
/// [withDrawnMoon] puts it into the rig while a moon shines on the stage.
final class DrawnMoonLight {
  const DrawnMoonLight({
    this.colour = 0xFFC9D9FF,
    this.strength = 0,
    this.halo = 0,
    this.haloReach = 0.25,
  });

  final int colour;
  final double strength;
  final double halo;
  final double haloReach;

  /// This light with the key times [key] and the halo times [halo] (a weather's factors).
  DrawnMoonLight scaled({required double key, required double halo}) =>
      DrawnMoonLight(
        colour: colour,
        strength: (strength * key).clamp(0.0, 1.0),
        halo: (this.halo * halo).clamp(0.0, 1.0),
        haloReach: haloReach,
      );

  /// The light [t] (0..1) of the way from [a] to [b] (null: none).
  static DrawnMoonLight? lerp(DrawnMoonLight? a, DrawnMoonLight? b, double t) {
    if (a == null && b == null) return null;
    final from = a ?? b!, to = b ?? a!;
    double l(double x, double y) => x + (y - x) * t;
    return DrawnMoonLight(
      colour: mixLinear(from.colour, to.colour, t),
      strength: l(a?.strength ?? 0, b?.strength ?? 0),
      halo: l(a?.halo ?? 0, b?.halo ?? 0),
      haloReach: l(from.haloReach, to.haloReach),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DrawnMoonLight &&
      other.colour == colour &&
      other.strength == strength &&
      other.halo == halo &&
      other.haloReach == haloReach;

  @override
  int get hashCode => Object.hash(colour, strength, halo, haloReach);

  @override
  String toString() => 'DrawnMoonLight(${_hex(colour)}, '
      '${strength.toStringAsFixed(3)}, halo ${halo.toStringAsFixed(2)}/'
      '${haloReach.toStringAsFixed(2)})';
}

/// A light at a place (a lamp's pool, a candle, a window; plan 4 adds its sources): its centre
/// ([x], [y], 0..1 of the picture), its radii ([rx], [ry], shares of the stage height; equal for
/// a point light), its [colour] (opaque ARGB) and [strength], and where its falloff starts
/// ([inner], 0..1: 0.35 soft, 0.55 a spot, 0.9 a hard edge).
final class Practical {
  const Practical({
    required this.x,
    required this.y,
    required this.rx,
    required this.ry,
    this.colour = 0xFFFFFFFF,
    this.strength = 1,
    this.inner = 0.35,
  });

  final double x, y, rx, ry;
  final int colour;
  final double strength;
  final double inner;

  @override
  bool operator ==(Object other) =>
      other is Practical &&
      other.x == x &&
      other.y == y &&
      other.rx == rx &&
      other.ry == ry &&
      other.colour == colour &&
      other.strength == strength &&
      other.inner == inner;

  @override
  int get hashCode => Object.hash(x, y, rx, ry, colour, strength, inner);
}

/// One scene's light (ADR-0036): the ambient pair ([sky] at the top of the picture, [ground] at
/// its bottom, opaque ARGB), the [key], the edge glow at the key's side ([glow], null: none, at
/// [glowStrength], reaching [glowReach] of the picture's width; [glowAt]: round a place of the
/// picture instead, a drawn moon's halo), what a drawn moon would give ([drawnMoon], null:
/// nothing; [withDrawnMoon] plays it), up to [maxPracticals]
/// [practicals], the weather's [saturation] and [contrast], the darker top of a bad-weather sky
/// ([skyBand], 0..1), the fog veil ([fog] from [fogTop] at the top to [fogBottom] at the
/// bottom, 0..1) and whether the key casts shadows ([shadows]).
final class LightRig {
  const LightRig({
    this.sky = 0xFFFFFFFF,
    this.ground = 0xFFFFFFFF,
    this.key = KeyLight.none,
    this.glow,
    this.glowStrength = 0,
    this.glowReach = 0.5,
    this.glowAt,
    this.drawnMoon,
    this.practicals = const [],
    this.saturation = 1,
    this.contrast = 1,
    this.skyBand = 0,
    this.fog = 0xFFFFFFFF,
    this.fogTop = 0,
    this.fogBottom = 0,
    this.shadows = RigShadows.none,
    this.dark = DarkLook.none,
  });

  /// No light of the stage's own: the picture exactly as drawn (a `neutral` weather by day).
  static const LightRig asDrawn = LightRig();

  /// The most practicals one rig carries (the shader's uniforms).
  static const int maxPracticals = 6;

  final int sky, ground;
  final KeyLight key;
  final int? glow;
  final double glowStrength;
  final double glowReach;
  final ({double x, double y})? glowAt;
  final DrawnMoonLight? drawnMoon;
  final List<Practical> practicals;
  final double saturation, contrast;
  final double skyBand;
  final int fog;
  final double fogTop, fogBottom;
  final RigShadows shadows;

  /// Darkness with a source (plan light-sources-and-shapes): how far and how fast the point
  /// practicals reach and the figures' contour glow ([DarkLook.none] for every time but the
  /// dark room and pitch black).
  final DarkLook dark;

  /// The falloff of the point practicals (0: the rig's edge as it is; pitch black 4).
  double get practicalFalloff => dark.falloff;

  /// This rig with [key], [practicals] or [sky] and [ground] replaced (a `side` light, the key
  /// from a drawn sun, a light wash).
  /// Whether the key is only a drawn moon's gentle light ([withDrawnMoon]), not a moonlit night's.
  bool get keyIsDrawnMoon =>
      key.moon && drawnMoon != null && key.strength <= drawnMoon!.strength;

  LightRig copyWith(
          {KeyLight? key,
          List<Practical>? practicals,
          int? sky,
          int? ground,
          double? glowStrength,
          DarkLook? dark}) =>
      LightRig(
        sky: sky ?? this.sky,
        ground: ground ?? this.ground,
        key: key ?? this.key,
        glow: glow,
        glowStrength: glowStrength ?? this.glowStrength,
        glowReach: glowReach,
        glowAt: glowAt,
        drawnMoon: drawnMoon,
        practicals: practicals ?? this.practicals,
        saturation: saturation,
        contrast: contrast,
        skyBand: skyBand,
        fog: fog,
        fogTop: fogTop,
        fogBottom: fogBottom,
        shadows: shadows,
        dark: dark ?? this.dark,
      );

  /// Whether it changes nothing (within a rounding step): the stage plays as drawn.
  bool get isAsDrawn =>
      sky == 0xFFFFFFFF &&
      ground == 0xFFFFFFFF &&
      key.shining <= 0.001 &&
      (glow == null || glowStrength <= 0.001) &&
      practicals.every((p) => p.strength <= 0.001) &&
      (saturation - 1).abs() <= 0.001 &&
      (contrast - 1).abs() <= 0.001 &&
      skyBand <= 0.001 &&
      fogTop <= 0.001 &&
      fogBottom <= 0.001;

  /// The ambient's luminance: the mean of the pair's ([lumaOf]).
  double get ambientLuminance => (lumaOf(sky) + lumaOf(ground)) / 2;

  /// How dark the scene is (0 a bright day … 1 a deep night), from the ambient's luminance: what
  /// the pools of light, the mood's night easing and the probe read in place of the old night
  /// grade's darkness. A noon (luminance about 0.9) is 0, a normal night (about 0.26) about
  /// 0.85, the floor (0.20) about 0.93: the night strengths stay apart.
  double get darkness => ((0.9 - ambientLuminance) / 0.75).clamp(0.0, 1.0);

  @override
  bool operator ==(Object other) =>
      other is LightRig &&
      other.sky == sky &&
      other.ground == ground &&
      other.key == key &&
      other.glow == glow &&
      other.glowStrength == glowStrength &&
      other.glowReach == glowReach &&
      other.glowAt == glowAt &&
      other.drawnMoon == drawnMoon &&
      _sameList(other.practicals, practicals) &&
      other.saturation == saturation &&
      other.contrast == contrast &&
      other.skyBand == skyBand &&
      other.fog == fog &&
      other.fogTop == fogTop &&
      other.fogBottom == fogBottom &&
      other.shadows == shadows &&
      other.dark == dark;

  @override
  int get hashCode => Object.hash(
      sky,
      ground,
      key,
      glow,
      glowStrength,
      glowReach,
      Object.hash(glowAt, drawnMoon),
      Object.hashAll(practicals),
      saturation,
      contrast,
      skyBand,
      fog,
      fogTop,
      fogBottom,
      shadows,
      dark);

  @override
  String toString() => 'LightRig(sky ${_hex(sky)}, ground ${_hex(ground)}, '
      '$key, glow ${glow == null ? 'none' : _hex(glow!)} '
      '${glowStrength.toStringAsFixed(2)}/${glowReach.toStringAsFixed(2)}, '
      'sat ${saturation.toStringAsFixed(2)}, con ${contrast.toStringAsFixed(2)}, '
      'band ${skyBand.toStringAsFixed(2)}, fog ${fogTop.toStringAsFixed(2)}–'
      '${fogBottom.toStringAsFixed(2)}, ${practicals.length} practicals, '
      'shadows ${shadows.name}${dark == DarkLook.none ? '' : ', $dark'})';
}

bool _sameList(List<Practical> a, List<Practical> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String _hex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Darkness with a source (plan light-sources-and-shapes, "Darkness with a source"; the owner,
/// 2026-12-26: "light should still work … it will just struggle vs the missing ambient light and
/// maybe not reach as far"): the `dark` block of the dark room and pitch black (`times.json`).
/// [reach] multiplies the radius of every point practical, [falloff] makes it fade faster
/// ([darkFade]); [contourGlow] is the most a figure's soft contour glow adds ([speakerGlow] for
/// the figure that speaks), in [glowColour], blurred by [glowWidth] (a share of the stage
/// height). [none]: the rig as it is, no glow.
final class DarkLook {
  const DarkLook({
    this.reach = 1,
    this.falloff = 0,
    this.contourGlow = 0,
    this.speakerGlow = 0,
    this.glowColour = 0xFFAFC0E6,
    this.glowWidth = 0.012,
  });

  /// No darkness of its own: reach 1, falloff 0, no contour glow (the dark room's values).
  static const DarkLook none = DarkLook();

  final double reach;
  final double falloff;
  final double contourGlow;
  final double speakerGlow;
  final int glowColour;
  final double glowWidth;

  /// Whether the figures glow along their contours.
  bool get glows => contourGlow > 0.001 || speakerGlow > 0.001;

  /// The darkness [t] (0..1) of the way from [a] to [b] (a change into pitch black tightens the
  /// lights over its seconds).
  static DarkLook lerp(DarkLook a, DarkLook b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    double l(double x, double y) => x + (y - x) * t;
    return DarkLook(
      reach: l(a.reach, b.reach),
      falloff: l(a.falloff, b.falloff),
      contourGlow: l(a.contourGlow, b.contourGlow),
      speakerGlow: l(a.speakerGlow, b.speakerGlow),
      glowColour: a.glows
          ? (b.glows ? mixLinear(a.glowColour, b.glowColour, t) : a.glowColour)
          : b.glowColour,
      glowWidth: l(a.glowWidth, b.glowWidth),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DarkLook &&
      other.reach == reach &&
      other.falloff == falloff &&
      other.contourGlow == contourGlow &&
      other.speakerGlow == speakerGlow &&
      other.glowColour == glowColour &&
      other.glowWidth == glowWidth;

  @override
  int get hashCode => Object.hash(
      reach, falloff, contourGlow, speakerGlow, glowColour, glowWidth);

  @override
  String toString() => 'DarkLook(reach ${reach.toStringAsFixed(2)}, falloff '
      '${falloff.toStringAsFixed(2)}, glow ${contourGlow.toStringAsFixed(2)}/'
      '${speakerGlow.toStringAsFixed(2)})';
}

/// How strong a point practical is at the distance [s] from it (0 at the light, 1 at its
/// radius) in the dark (plan light-sources-and-shapes): `(1 − s²)² ÷ (1 + falloff × s²)`, close
/// to the inverse square near the light and exactly 0 at the radius; for falloff 4 about 0.70 at
/// a quarter, 0.28 at half and 0.06 at three quarters of the reach. The grade's shader does the
/// same per pixel (`stage_grade.frag`, `uDark`).
double darkFade(double s, double falloff) {
  final d = s.clamp(0.0, 1.0);
  final q = 1 - d * d;
  return q * q / (1 + falloff * d * d);
}

/// The key's arc (degrees: 0 the left horizon, 90 overhead, 180 the right horizon) of a sun or
/// moon drawn at [x], [y] (0..1 of the picture, y down; plan light-sources-and-shapes, "Drawn
/// lights"): `atan2(1 − y, 0.5 − x)` seen from the picture's bottom centre. A sun at the top
/// right gives about 120°.
double arcOfPlace(double x, double y) {
  return math.atan2((1 - y).clamp(0.0, 1.0), 0.5 - x.clamp(0.0, 1.0)) *
      180 /
      math.pi;
}

/// Where along the sun's path a sun or moon at [arc] degrees stands (0..1 of the picture): from
/// the left horizon over the top to the right; below the horizon (under 0, over 180) under the
/// picture's bottom edge. The inverse of [arcOfPlace] on that path.
({double x, double y}) placeOfArc(double arc) {
  final a = arc * math.pi / 180;
  return (x: 0.5 - 0.45 * math.cos(a), y: 0.95 - 0.85 * math.sin(a));
}

/// A moon that shines on the stage now: its place in the picture ([x], [y], 0..1) and how far it
/// shines ([shown], 0..1: a moon that comes or hides brings or takes its light softly).
typedef ShiningMoon = ({double x, double y, double shown});

/// [rig] lit by a drawn [moon] (owner, 2027-01-02; the one answer whether a moon gives light where
/// the time has no key of its own: for the picture, the figures, the shadows and a room's
/// windows): its key is the moon's ([LightRig.drawnMoon]) from its place ([arcOfPlace]), with its
/// halo in the sky. [rig] itself without a moon and in a time that gives a drawn moon no light (by
/// day, in pitch black). On a change of time's way the moon comes as the time's own sun, moon or
/// edge glow goes: it takes over where the two are equally weak, so nothing jumps.
LightRig withDrawnMoon(LightRig rig, ShiningMoon? moon) {
  final light = rig.drawnMoon;
  if (light == null || moon == null) return rig;
  final shown = moon.shown.clamp(0.0, 1.0);
  final own = rig.key.shining;
  final strength = light.strength * shown - (rig.key.moon ? 0 : 2 * own);
  if (strength <= 0.001 || strength <= own) return rig;
  final ownGlow = rig.glow == null ? 0.0 : rig.glowStrength;
  final haloStrength = light.halo * shown - 2 * ownGlow;
  final halo = haloStrength > ownGlow;
  return LightRig(
    sky: rig.sky,
    ground: rig.ground,
    key: KeyLight(
        colour: light.colour,
        strength: strength,
        arc: arcOfPlace(moon.x, moon.y),
        moon: true),
    glow: halo ? light.colour : rig.glow,
    glowStrength: halo ? haloStrength : rig.glowStrength,
    glowReach: halo ? light.haloReach : rig.glowReach,
    glowAt: halo ? (x: moon.x, y: moon.y) : rig.glowAt,
    drawnMoon: light,
    practicals: rig.practicals,
    saturation: rig.saturation,
    contrast: rig.contrast,
    skyBand: rig.skyBand,
    fog: rig.fog,
    fogTop: rig.fogTop,
    fogBottom: rig.fogBottom,
    shadows: rig.shadows,
    dark: rig.dark,
  );
}

/// The night's strength the writer picks (soft, normal, strong): a factor on a night's ambient
/// (the owner, Q7: "a quarter, strong a fifth"): a night's ambient luminance about 0.31, 0.25 and
/// 0.20; never under [minAmbientLuminance].
enum NightStrength {
  soft(1.25),
  normal(1),
  strong(0.8);

  const NightStrength(this.factor);

  final double factor;
}

/// The least luminance of either ambient colour (the lights round's floor: the stage stays
/// readable in the strongest night and the darkest storm).
const double minAmbientLuminance = 0.20;

/// What a time of day gives the rig (from `times.json`, looks format version 2): the ambient
/// pair ([sky], [ground]), the [key], the edge glow ([glow], null: none, with its [glowStrength]
/// and [glowReach]), whether it is a night ([isNight]: the night strengths scale its ambient,
/// lamps glow as at night) and has a sky ([hasSky]: false for a dark room, no sun, moon or
/// stars), its place in the day ([order], 0..1; null: none, a dark room), and the factors on
/// the glows of drawn suns, moons, stars and lamps.
final class TimeLook {
  const TimeLook({
    this.sky = 0xFFFFFFFF,
    this.ground = 0xFFFFFFFF,
    this.key = KeyLight.none,
    this.glow,
    this.glowStrength = 0,
    this.glowReach = 0.5,
    this.isNight = false,
    this.hasSky = true,
    this.order,
    this.sun = 1,
    this.moon = 1,
    this.stars = 1,
    this.lamps = 1,
    this.dark,
    this.drawnMoon,
  });

  /// The built-in neutral time (no definitions): the picture as drawn.
  static const TimeLook neutral = TimeLook();

  final int sky, ground;
  final KeyLight key;
  final int? glow;
  final double glowStrength;
  final double glowReach;
  final bool isNight;
  final bool hasSky;
  final double? order;
  final double sun, moon, stars, lamps;

  /// Darkness with a source (the dark room and pitch black; plan light-sources-and-shapes):
  /// null for every other time.
  final DarkLook? dark;

  /// The light a drawn moon gives this time, which has no key of its own (a plain night, dusk);
  /// null: a drawn moon only glows.
  final DrawnMoonLight? drawnMoon;

  /// Whether its sun stands above the horizon (a drawn sun shows): a time with a sky that is
  /// no night and whose key is the sun between 0 and 180 degrees.
  bool get sunUp =>
      hasSky && !isNight && !key.moon && key.arc > 0 && key.arc < 180;

  /// Whether it is full day (a drawn moon and stars hide): the sun well up (20 to 160 degrees)
  /// and shining; at dawn, sunrise, golden hour, sunset and after them both show, and at the
  /// neutral time without a key (the empty catalog: every sky body as drawn).
  bool get fullDay =>
      sunUp && key.strength > 0 && key.arc >= 20 && key.arc <= 160;

  /// This time with its key replaced (an alias's own key, `sunrise` of `dawn`).
  TimeLook withKey(KeyLight key) => TimeLook(
        sky: sky,
        ground: ground,
        key: key,
        glow: glow,
        glowStrength: glowStrength,
        glowReach: glowReach,
        isNight: isNight,
        hasSky: hasSky,
        order: order,
        sun: sun,
        moon: moon,
        stars: stars,
        lamps: lamps,
        dark: dark,
        drawnMoon: drawnMoon,
      );
}

/// What a weather does to the rig (from `weathers.json`, looks format version 2): factors on
/// the ambient ([ambientMul], opaque ARGB, and [groundMul] on the ground: snow's bounce), on the
/// key ([keyMul]), the [saturation] and [contrast], whether the key casts shadows ([shadows]),
/// the fog veil ([fog] from [fogTop] to [fogBottom]), the darker top of the sky ([skyBand]),
/// and the edge glow ([glowMul]; null: the key's factor, at most 1; [glow] with [glowStrength]
/// and [glowReach] for a time without one while the sun is up: `sunny` at noon).
final class WeatherLook {
  const WeatherLook({
    this.ambientMul = 0xFFFFFFFF,
    this.groundMul = 1,
    this.keyMul = 1,
    this.saturation = 1,
    this.contrast = 1,
    this.shadows = RigShadows.real,
    this.fog = 0xFFFFFFFF,
    this.fogTop = 0,
    this.fogBottom = 0,
    this.skyBand = 0,
    this.glowMul,
    this.glow,
    this.glowStrength = 0,
    this.glowReach = 0.4,
  });

  /// Fair weather: the time's light as it is.
  static const WeatherLook clear = WeatherLook();

  final int ambientMul;
  final double groundMul;
  final double keyMul;
  final double saturation, contrast;
  final RigShadows shadows;
  final int fog;
  final double fogTop, fogBottom;
  final double skyBand;
  final double? glowMul;
  final int? glow;
  final double glowStrength;
  final double glowReach;
}

/// The relative luminance of [argb] on its encoded channels (Rec. 709 weights, 0..1): the
/// measure of the lights round's numbers (a night's ambient about 0.25).
double lumaOf(int argb) =>
    (0.2126 * ((argb >> 16) & 0xFF) +
        0.7152 * ((argb >> 8) & 0xFF) +
        0.0722 * (argb & 0xFF)) /
    255;

/// The rig of [time] under [weather] for a night of [strength] (the lights round, 4.2 and 4.3):
/// the ambient pair times the weather's factors (and a night's strength, darker by
/// [moodDarken], 0..0.4, the mood's extra night darkness), lifted to [minAmbientLuminance]; the key times the weather's; the edge glow scaled with the key (sunny
/// strengthens it and gives one to a time without); the weather's saturation, contrast, fog,
/// sky band and shadows.
LightRig rigOf(TimeLook time, WeatherLook weather,
    {required NightStrength strength, double moodDarken = 0}) {
  final night =
      time.isNight ? strength.factor * (1 - moodDarken.clamp(0.0, 0.4)) : 1.0;
  // Darkness with a source (pitch black) goes below the floor: that is its point; its night
  // strength doesn't scale it (it is the darkest already).
  final dark = time.dark;
  final floor = dark == null || dark == DarkLook.none ? _floor : (int c) => c;
  final darkNight = dark != null && dark != DarkLook.none ? 1.0 : night;
  final sky = floor(_scale(_multiply(time.sky, weather.ambientMul), darkNight));
  final ground = floor(_scale(_multiply(time.ground, weather.ambientMul),
      darkNight * weather.groundMul));
  final key = time.key.copyWith(strength: time.key.strength * weather.keyMul);
  final glowFactor = weather.glowMul ?? math.min(1.0, weather.keyMul);
  int? glow = time.glow;
  var glowStrength = time.glowStrength * glowFactor;
  var glowReach = time.glowReach;
  if (glow == null &&
      weather.glow != null &&
      time.sunUp &&
      time.key.shining > 0.01) {
    glow = weather.glow;
    glowStrength = weather.glowStrength;
    glowReach = weather.glowReach;
  }
  return LightRig(
    sky: sky,
    ground: ground,
    key: key,
    glow: glow != null && glowStrength > 0.001 ? glow : null,
    glowStrength: glow != null && glowStrength > 0.001 ? glowStrength : 0,
    glowReach: glowReach,
    drawnMoon: time.drawnMoon?.scaled(key: weather.keyMul, halo: glowFactor),
    saturation: weather.saturation,
    contrast: weather.contrast,
    skyBand: weather.skyBand,
    fog: weather.fog,
    fogTop: weather.fogTop,
    fogBottom: weather.fogBottom,
    shadows: weather.shadows,
    dark: dark ?? DarkLook.none,
  );
}

/// [a] times [b], channel by channel (opaque).
int _multiply(int a, int b) {
  int ch(int shift) => (((a >> shift) & 0xFF) * ((b >> shift) & 0xFF) / 255)
      .round()
      .clamp(0, 255);
  return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
}

/// [argb] with its channels times [f] (opaque).
int _scale(int argb, double f) {
  if (f == 1) return argb | 0xFF000000;
  int ch(int shift) => (((argb >> shift) & 0xFF) * f).round().clamp(0, 255);
  return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
}

/// [argb] lifted to [minAmbientLuminance] when darker (its hue kept).
int _floor(int argb) {
  final l = lumaOf(argb);
  if (l >= minAmbientLuminance) return argb | 0xFF000000;
  if (l < 0.001) {
    final v = (minAmbientLuminance * 255).round();
    return 0xFF000000 | v << 16 | v << 8 | v;
  }
  return _scale(argb, minAmbientLuminance / l + 0.0005);
}

/// How much of the key reaches the picture at [x] (0..1 of its width) for a key at [arc]
/// degrees: 1 at the key's side to 0.45 at the far side (the lights round, 4.1); even for a
/// key overhead.
double sideFalloff(double arc, double x) {
  final c = math.cos(arc * math.pi / 180);
  final u = (c >= 0 ? x : 1 - x).clamp(0.0, 1.0);
  return 1 - c.abs() * (1 - 0.45) * (u * u * (3 - 2 * u));
}

/// The colour a key's cast shadow multiplies into the picture at [x], [y] (0..1 of the picture)
/// under [rig] (plan lit-figures-and-shadows, Decision 2; ADR-0036): per channel the ambient
/// there divided by the ambient plus the key's share there ([sideFalloff]), as the grade adds
/// them (`stage_grade.frag`: the encoded channels, the ambient mixed by a smoothstep of [y]).
/// Under the grade a shadow of this colour at full strength leaves the drawing times the
/// ambient: it removes the key, not the ambient, so it takes the ambient's colour (blue at
/// sunset), never grey or black. White (opaque) when the key adds nothing.
int shadowTintAt(LightRig rig, double x, double y) {
  final key = rig.key.shining;
  if (key <= 0) return 0xFFFFFFFF;
  final v = y.clamp(0.0, 1.0);
  final t = v * v * (3 - 2 * v);
  final f = key * sideFalloff(rig.key.arc, x.clamp(0.0, 1.0));
  int ch(int shift) {
    final sky = ((rig.sky >> shift) & 0xFF) / 255;
    final ground = ((rig.ground >> shift) & 0xFF) / 255;
    final ambient = sky + (ground - sky) * t;
    final k = ((rig.key.colour >> shift) & 0xFF) / 255 * f;
    final sum = ambient + k;
    return sum <= 0 ? 255 : (ambient / sum * 255).round().clamp(0, 255);
  }

  return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
}

/// Where the edge glow of a key at [arc] comes from (0..1 of the picture; outside it at the
/// edges): low at the left at dawn, high at the left in the morning, above the picture at noon,
/// low at the right at sunset, so the glow travels with the sun.
({double x, double y}) glowFrom(double arc) {
  final a = arc * math.pi / 180;
  return (x: 0.5 - 0.55 * math.cos(a), y: 0.62 - 0.82 * math.sin(a));
}

/// The rig [t] (0..1) of the way from [a] to [b] (a change of time, a fade): every field; the
/// colours mixed in linear light; the key's arc travels (so the sun moves over the top; from a
/// night to a time with the sun up forward under the stage), and
/// between the sun and the moon the one fades out before the other fades in from its own arc;
/// practicals by their index (a missing one fades from or to nothing at the same place).
LightRig mixRigs(LightRig a, LightRig b, double t) {
  final u = t.clamp(0.0, 1.0);
  if (u <= 0) return a;
  if (u >= 1) return b;
  double l(double x, double y) => x + (y - x) * u;
  final KeyLight key;
  if (a.key.moon != b.key.moon) {
    key = u < 0.5
        ? a.key.copyWith(strength: a.key.strength * (1 - 2 * u))
        : b.key.copyWith(strength: b.key.strength * (2 * u - 1));
  } else {
    // From below the horizon on the right (a night) to a time with the sun up the sun comes
    // round under the stage, forward, and rises on the left: never back up on the right.
    final to =
        a.key.arc >= 180 && b.key.arc < 180 ? b.key.arc + 360 : b.key.arc;
    final arc = l(a.key.arc, to);
    key = KeyLight(
      colour: mixLinear(a.key.colour, b.key.colour, u),
      strength: l(a.key.strength, b.key.strength),
      arc: arc >= 330 ? arc - 360 : arc,
      moon: a.key.moon,
    );
  }
  final glowA = a.glow == null ? 0.0 : a.glowStrength;
  final glowB = b.glow == null ? 0.0 : b.glowStrength;
  final glowColour = a.glow == null
      ? b.glow
      : b.glow == null
          ? a.glow
          : mixLinear(a.glow!, b.glow!, u);
  final glowStrength = l(glowA, glowB);
  final fogA = a.fogTop > 0 || a.fogBottom > 0;
  final fogB = b.fogTop > 0 || b.fogBottom > 0;
  final practicals = <Practical>[
    for (var i = 0; i < math.max(a.practicals.length, b.practicals.length); i++)
      _mixPractical(i < a.practicals.length ? a.practicals[i] : null,
          i < b.practicals.length ? b.practicals[i] : null, u),
  ];
  return LightRig(
    sky: mixLinear(a.sky, b.sky, u),
    ground: mixLinear(a.ground, b.ground, u),
    key: key,
    glow: glowColour != null && glowStrength > 0.0005 ? glowColour : null,
    glowStrength:
        glowColour != null && glowStrength > 0.0005 ? glowStrength : 0,
    glowReach: l(a.glowReach, b.glowReach),
    drawnMoon: DrawnMoonLight.lerp(a.drawnMoon, b.drawnMoon, u),
    practicals: practicals,
    saturation: l(a.saturation, b.saturation),
    contrast: l(a.contrast, b.contrast),
    skyBand: l(a.skyBand, b.skyBand),
    fog: !fogA
        ? b.fog
        : !fogB
            ? a.fog
            : mixLinear(a.fog, b.fog, u),
    fogTop: l(a.fogTop, b.fogTop),
    fogBottom: l(a.fogBottom, b.fogBottom),
    shadows: u < 0.5 ? a.shadows : b.shadows,
    dark: DarkLook.lerp(a.dark, b.dark, u),
  );
}

Practical _mixPractical(Practical? a, Practical? b, double t) {
  final from = a ?? b!, to = b ?? a!;
  double l(double x, double y) => x + (y - x) * t;
  return Practical(
    x: l(from.x, to.x),
    y: l(from.y, to.y),
    rx: l(from.rx, to.rx),
    ry: l(from.ry, to.ry),
    colour: mixLinear(from.colour, to.colour, t),
    strength: l(a?.strength ?? 0, b?.strength ?? 0),
    inner: l(from.inner, to.inner),
  );
}

/// The colour [t] of the way from [a] to [b], mixed in linear light (opaque ARGB): a mix of
/// two skies doesn't sink into a muddy middle as an encoded mix would.
int mixLinear(int a, int b, double t) {
  if (t <= 0) return a | 0xFF000000;
  if (t >= 1) return b | 0xFF000000;
  int ch(int shift) {
    final x = _toLinear(((a >> shift) & 0xFF) / 255);
    final y = _toLinear(((b >> shift) & 0xFF) / 255);
    return (_toEncoded(x + (y - x) * t) * 255).round().clamp(0, 255);
  }

  return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
}

double _toLinear(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _toEncoded(double c) => c <= 0.0031308
    ? c * 12.92
    : 1.055 * math.pow(c, 1 / 2.4).toDouble() - 0.055;
