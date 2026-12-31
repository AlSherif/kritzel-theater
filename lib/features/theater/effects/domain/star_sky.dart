// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'light_rig.dart' show TimeLook;

// The night's stars of light (owner, 2026-12-30: "The small light glwoing stars may be added
// though if no stars exist."): how many, how they glow and whether they light the scene. A
// story asks for them with `light:star` and its three settings ([askedStarSky]); a night whose
// picture shows no drawn stars gets a few faint ones by itself ([defaultStarSky]). Pure Dart.

/// How many stars stand in the sky (the setting `stars`): about 12, 30 and 80.
enum StarNumber {
  few(12),
  some(30),
  many(80);

  const StarNumber(this.count);
  final int count;

  /// The number the word [word] names; null for another word.
  static StarNumber? of(String? word) =>
      values.where((n) => n.name == word).firstOrNull;

  /// The number a step's [strength] picks when no word names one (soft, normal, strong).
  static StarNumber ofStrength(double strength) => strength < 0.45
      ? few
      : strength < 0.8
          ? some
          : many;
}

/// How the stars glow (the setting `shine`): small dim dots breathing slowly ([faint]), clear
/// points with a halo that twinkle ([twinkling]), big bright ones with a wide halo and a glint
/// ([shining]).
enum StarShine {
  faint,
  twinkling,
  shining;

  /// The glow the word [word] names; null for another word.
  static StarShine? of(String? word) =>
      values.where((s) => s.name == word).firstOrNull;
}

/// The stars of light in a night's sky: [count] of them glowing as [shine] at [level] (a factor
/// on their brightness, 1 as written), in [colour] (opaque ARGB; null: their own cold white),
/// and whether they give the scene a cold, faint light ([lightsScene]).
final class StarSky {
  const StarSky({
    required this.count,
    required this.shine,
    this.lightsScene = false,
    this.level = 1,
    this.colour,
  });

  final int count;
  final StarShine shine;
  final bool lightsScene;
  final double level;
  final int? colour;

  /// The stars' own colour: a cold white.
  static const int coldWhite = 0xFFE6ECFF;

  /// The colour of the light the stars give the scene: a cold blue-white.
  static const int starlightColour = 0xFFBFD0FF;

  /// The share of the picture's height the stars keep to, from its top: the upper three
  /// tenths, a little more for a sky full of stars (the stage knows no sky area of a picture;
  /// [starRegion] is where a known one comes in).
  double get skyShare => count > 40 ? 0.35 : 0.3;

  /// The most the stars may lift the scene's light.
  static const double mostStarlight = 0.3;

  /// How much the stars lift the scene's light (0: not at all; at most about a quarter, a
  /// sky full of shining stars): a faint light, never a second moon.
  double get starlight => !lightsScene
      ? 0
      : ((0.1 + 0.12 * math.min(1.0, count / StarNumber.many.count)) *
              switch (shine) {
                StarShine.faint => 0.6,
                StarShine.twinkling => 0.85,
                StarShine.shining => 1.0,
              } *
              level)
          .clamp(0.0, mostStarlight);

  /// This sky with [count] stars (the detail level's and the weather's fewer).
  StarSky withCount(int count) => StarSky(
      count: count,
      shine: shine,
      lightsScene: lightsScene,
      level: level,
      colour: colour);

  @override
  bool operator ==(Object other) =>
      other is StarSky &&
      other.count == count &&
      other.shine == shine &&
      other.lightsScene == lightsScene &&
      other.level == level &&
      other.colour == colour;

  @override
  int get hashCode => Object.hash(count, shine, lightsScene, level, colour);

  @override
  String toString() =>
      'StarSky($count, ${shine.name}${lightsScene ? ', lights the scene' : ''}, '
      'level $level)';
}

/// The stars a `light:star` step asks for: the settings `stars` ([number]: few, some, many),
/// `shine` ([shine]: faint, twinkling, shining) and `starlight` ([starlight]: yes or no), each
/// by itself. Without a number the step's [strength] picks it (soft few, strong many); without
/// a glow they twinkle; without a word they light nothing. The strength also scales their
/// brightness a little (0.6, the default, is as written).
StarSky askedStarSky({
  String? number,
  String? shine,
  String? starlight,
  double strength = 0.6,
  int? colour,
}) =>
    StarSky(
      count: (StarNumber.of(number) ?? StarNumber.ofStrength(strength)).count,
      shine: StarShine.of(shine) ?? StarShine.twinkling,
      lightsScene: starlight == 'yes',
      level: 0.7 + 0.5 * strength.clamp(0.0, 1.0),
      colour: colour,
    );

/// The stars a scene's `stars` variant picks (the story's pick, as a `light:star` step's):
/// `stars.soft` a few faint ones, `stars.twinkling` some that twinkle, `stars.many` a sky full;
/// null for another variant.
StarSky? variantStarSky(String? variant) => switch (variant) {
      'stars.soft' =>
        StarSky(count: StarNumber.few.count, shine: StarShine.faint),
      'stars.twinkling' =>
        StarSky(count: StarNumber.some.count, shine: StarShine.twinkling),
      'stars.many' =>
        StarSky(count: StarNumber.many.count, shine: StarShine.twinkling),
      _ => null,
    };

/// Whether [time] has a dark sky (stars may stand in it by themselves): a night, or a time
/// of the day's course whose sun is down (blue hour, dusk). The neutral time (no definitions,
/// the picture as drawn) and a dark room have none.
bool darkSky(TimeLook time) =>
    time.hasSky && time.order != null && (time.isNight || !time.sunUp);

/// The stars a night gets by itself (the default; no story step needed): a few faint ones,
/// giving no light. None when the picture shows drawn stars ([drawnStars]: they glow, nothing
/// is added), when [time] has no dark sky ([darkSky]), in a room ([indoors]), when the scene
/// switched its light sources off ([lightsOff]) or keeps its sky as drawn ([asDrawn]).
/// The weather's star factor ([weather]: a clear night 1.6, clouds 0.3, a storm 0) scales
/// their number, the time's star factor their brightness (dusk a little dimmer).
StarSky? defaultStarSky({
  required TimeLook time,
  required double weather,
  required bool drawnStars,
  bool indoors = false,
  bool lightsOff = false,
  bool asDrawn = false,
}) {
  if (drawnStars || indoors || lightsOff || asDrawn || !darkSky(time)) {
    return null;
  }
  final count = (StarNumber.few.count * weather.clamp(0.0, 2.0)).round();
  final level = time.stars.clamp(0.0, 1.0);
  if (count <= 0 || level <= 0.01) return null;
  return StarSky(count: count, shine: StarShine.faint, level: level);
}

/// A part of the picture, in fractions of it (0..1 from its left and its top).
typedef SkyRegion = ({double left, double top, double right, double bottom});

/// Where in the picture the stars of [sky] may stand: the one place that decides it. A picture
/// whose sky is known ([zone], e.g. a scan's sky area, once scans find one) gives its own;
/// without one it is the picture's upper part over its whole width ([StarSky.skyShare]).
SkyRegion starRegion(StarSky sky, {SkyRegion? zone}) =>
    zone ?? (left: 0, top: 0, right: 1, bottom: sky.skyShare);

/// How far the stars keep off a thing drawn in the sky (a cloud, a sun, a moon, another drawn
/// light) of [width] × [height] stage units: about a seventh of its longer side, at least a
/// bright star's own halo and at most 64, so no star sits on it or leans against it.
double starClearance(double width, double height) =>
    (math.max(width, height) * 0.15).clamp(24.0, 64.0);
