// SPDX-License-Identifier: AGPL-3.0-or-later

import 'light_rules.dart';
import 'look_grade.dart';

// The times of day of the looks spike (plan looks-spike, items 1 and 2): a darker night in three
// strengths the writer picks, sunrise and sunset with a sky grade and directed sunlight low from
// one side, and the moonlit night. The values of each time come from the draft definitions
// (`times.json`); the steps and the rules stay code. Pure Dart: prototypes for the lab.

/// The time of day of a scene (names settled by the spike). [night] and [moonlitNight] are
/// nights (the night grade darkens), [sunrise] and [sunset] a dusk.
enum SceneTime {
  day,
  sunrise,
  sunset,
  night,
  moonlitNight,

  /// An unlit room (plan effects-round-2, Decision 11): dark without a sky (no sun, moon or
  /// stars, no corner sky); drawn lamps, candles, fires and windows glow and light pools.
  darkRoom;

  /// The lighting spike's time the glows' rules know ([glowFor]): a dusk counts as day for the
  /// sun (low, still shining) and the lamps start to glow ([TimeLook.lamps]).
  SkyTime get sky => switch (this) {
        night || moonlitNight || darkRoom => SkyTime.night,
        _ => SkyTime.day,
      };

  bool get isNight => this == night || this == moonlitNight || this == darkRoom;

  /// Whether it has a sky (sky bodies, the corner sky); false for [darkRoom].
  bool get hasSky => this != darkRoom;
}

/// How dark a night is (item 1; the owner: "night can be even darker by default (adjustable by
/// writer)", "quite a lot darker"): the night grade's darkness (0..1) for each step. The
/// lighting spike's night was 0.47 / 0.59 / 0.71 (from the effect strength); the new steps sit
/// well below it, `normal` about where the old `strong` ended. The curve (0.7) and the light pools
/// stay, so lamps, the moon and the figures' outlines still read in the strong night.
enum NightStrength {
  soft(0.66, 0.85, 0.16),
  normal(0.78, 0.62, 0.11),
  strong(0.88, 0.45, 0.075);

  const NightStrength(this.darkness, this.depth, this.floor);

  /// The share of the night colour a white paper takes (the grade's darkness).
  final double darkness;

  /// How much of the night colour's own brightness stays: the darkness alone can only bring a
  /// colour down to the night colour (the drawing's darkest blue, often a mid blue), so a
  /// darker night deepens that colour too (measured in the lab: with the colour alone the
  /// strong night read barely darker than the lighting spike's normal one).
  final double depth;

  /// The night colour's least brightness (relative luminance): a pencil sheet's darkest
  /// colour is nearly black, and deepened it left the stage unreadable (measured in the lab
  /// on the animals' sheet in a strong spooky night).
  final double floor;
}

/// The night colour [argb] deepened for a night of [strength]: its rgb times
/// [NightStrength.depth], then lifted to the strength's [NightStrength.floor] when darker
/// (alpha kept; a black colour becomes the crayon night blue, deepened).
int nightTone(int argb, NightStrength strength) {
  var r = ((argb >> 16) & 0xFF) * strength.depth;
  var g = ((argb >> 8) & 0xFF) * strength.depth;
  var b = (argb & 0xFF) * strength.depth;
  double lum(double r, double g, double b) =>
      (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
  if (lum(r, g, b) < 0.002) {
    // The crayon night blue (FallbackColours.nightBlue), deepened likewise.
    final d = strength.depth;
    (r, g, b) = (0x27 * d, 0x34 * d, 0x5E * d);
  }
  final l = lum(r, g, b);
  if (l < strength.floor) {
    final f = strength.floor / l;
    (r, g, b) = (r * f, g * f, b * f);
  }
  int ch(double v) => v.round().clamp(0, 255);
  return (argb & 0xFF000000) | (ch(r) << 16) | (ch(g) << 8) | ch(b);
}

/// The cap on any night's darkness: above it the six real sheets' pencil lines vanish (measured
/// in the lab, docs/evaluations/looks.md).
const double maxNightDarkness = 0.92;

/// Where the sun or moon of a time stands and how its light falls (item 2: "directed light from
/// the sun", "directed moonlight at the focus maybe (writer decides)").
final class TimeLight {
  const TimeLight({
    this.colour = 0xFFFFC46B,
    this.strength = 0,
    this.spreadDeg = 40,
    this.side = TimeLightSide.none,
    this.height = 0.35,
    this.pool = 0.6,
  });

  static const TimeLight none = TimeLight();

  final int colour;

  /// 0..1; 0 = no directed light.
  final double strength;
  final double spreadDeg;
  final TimeLightSide side;

  /// How high the low sun stands when none is drawn (share of the stage's height from the top).
  final double height;

  /// How strongly it keeps its landing spot lit in the night grade (a [LightPool]).
  final double pool;

  bool get shines => strength > 0.01 && side != TimeLightSide.none;
}

/// Where a time's directed light comes from: the low sun's side (sunrise from the left, sunset
/// from the right: east and west as children draw them), the moon ([moon]: the drawn or the
/// corner moon), or none.
enum TimeLightSide { none, left, right, moon }

/// What one time of day does to the stage (the values come from `times.json`).
final class TimeLook {
  const TimeLook({
    this.grade = LookGrade.neutral,
    this.sky = SkyGrade.none,
    this.night = 0,
    this.nightColour,
    this.sun = 1,
    this.moon = 1,
    this.stars = 1,
    this.lamps = 1,
    this.light = TimeLight.none,
    this.cornerSun = false,
    this.cornerMoon = false,
  });

  static const TimeLook neutral = TimeLook();

  final LookGrade grade;
  final SkyGrade sky;

  /// Share of the night's darkness this time takes (0: day; a dusk a little; 1: night).
  final double night;

  /// The night colour (ARGB) instead of the drawing's own, e.g. a moonlit night's cool blue.
  final int? nightColour;

  /// Factors on the glows of drawn suns, moons, stars and lamps (and candles, fire, windows).
  final double sun;
  final double moon;
  final double stars;
  final double lamps;

  /// The directed light of the time (the low sun, the moonlight).
  final TimeLight light;

  /// Whether the corner sky adds a sun or a moon when the drawing has none.
  final bool cornerSun;
  final bool cornerMoon;
}

/// The darkness of a scene at [time] (its share [TimeLook.night]) for a night of [strength],
/// with the story mood's extra darkness [moodDarken] (spooky-but-kind 0.25 → a little darker),
/// held under [maxNightDarkness].
double sceneDarkness(TimeLook time, NightStrength strength,
        {double moodDarken = 0}) =>
    (strength.darkness * time.night * (1 + moodDarken * 0.25))
        .clamp(0.0, maxNightDarkness);

/// Where the low sun stands at a dusk (0..1 of the stage): over a drawn sun ([drawnSun], its
/// centre) when there is one, else low at the time's side, at [TimeLight.height]. Null when the
/// time has no low sun.
({double x, double y})? lowSunAt(TimeLook time,
    {({double x, double y})? drawnSun}) {
  final light = time.light;
  if (light.side != TimeLightSide.left && light.side != TimeLightSide.right) {
    return null;
  }
  if (drawnSun != null) return drawnSun;
  return (
    x: light.side == TimeLightSide.left ? 0.07 : 0.93,
    y: light.height.clamp(0.05, 0.8),
  );
}

/// The glow factor of a light source of [kind] at [time] (on top of [glowFor]'s day and night
/// rule).
double timeGlow(TimeLook time, LightSourceKind kind) => switch (kind) {
      LightSourceKind.sun => time.sun,
      LightSourceKind.moon => time.moon,
      LightSourceKind.star => time.stars,
      _ => time.lamps,
    };
