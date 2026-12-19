// SPDX-License-Identifier: AGPL-3.0-or-later

import 'effect_look.dart';
import 'light_rules.dart';

/// The weather and light of a scene (plan lighting-spike, revision 3; the owner, 2026-12-19:
/// "Every scene should probably have a weather: cloude turns everything a bit gray, foggy create
/// some gray fog effect if possible, sunny add light, brightness, golden shimmer and mor color
/// depth"). A prototype for format v4's per-scene weather: the writer picks one, the default
/// comes from the story's mood ([moodLook]).
///
/// [neutral] ("No weather", the owner, 2026-12-19: "a weather type which does not change
/// anything … for users who don't want to have to many effects") leaves the stage untouched,
/// the mood's small colour shift included; the writer picks it only with a good reason.
/// [clear] is fair weather: no tint or fog, only the mood's small colour shift.
enum SceneWeather { neutral, sunny, clear, cloudy, foggy, rainy, snowy, stormy }

/// How a [SceneWeather] tints the whole stage and its effects.
///
/// [saturation] and [contrast] are 1 for unchanged ("colour depth" above 1); [level] multiplies
/// the stage's brightness; [tint] (ARGB) pulls every colour toward it by [tintAmount] (keeping
/// its brightness); [fog] 0..1 is the drifting fog layer; [shimmer] 0..1 the golden motes of a
/// sunny day; [glow] multiplies every light source's glow; [stars] multiplies the night's stars;
/// [streams] is the falling weather the stage plays with it (rain, snow; [StageWeather.clear]
/// for none) and [thunder] whether flashes come now and then.
final class AirLook {
  const AirLook({
    this.saturation = 1,
    this.contrast = 1,
    this.level = 1,
    this.tint = 0xFFFFFFFF,
    this.tintAmount = 0,
    this.fog = 0,
    this.shimmer = 0,
    this.glow = 1,
    this.stars = 1,
    this.streams = StageWeather.clear,
    this.thunder = false,
  });

  final double saturation;
  final double contrast;
  final double level;
  final int tint;
  final double tintAmount;
  final double fog;
  final double shimmer;
  final double glow;
  final double stars;
  final StageWeather streams;
  final bool thunder;

  /// Whether the look changes the stage's colours at all.
  bool get grades =>
      (saturation - 1).abs() > 0.001 ||
      (contrast - 1).abs() > 0.001 ||
      (level - 1).abs() > 0.001 ||
      tintAmount > 0.001;
}

/// The look of [weather] at [time] for a story of [mood] (revision 3).
///
/// By day: sunny is brighter, warmer (a golden tint), more saturated and contrasted, with golden
/// motes; cloudy is a bit grey (less saturation and contrast, a cool grey tint, a little
/// darker); foggy is pale and soft with a drifting fog; rain is cloudy and darker with rain;
/// snow is cool and bright with snow; storm is the darkest grey with rain and thunder. At night
/// the night grade does the darkening: sunny becomes a clear night with more stars and no motes,
/// clouds hide most stars, fog stays (bluer, thinner) and the falling weather goes on. The mood
/// shifts it a little: cheerful and exciting a bit more colour, calm a bit softer,
/// spooky-but-kind a bit more fog and less colour.
///
/// [looks] false is the family's setting "Weather looks: off": every scene plays as
/// [SceneWeather.neutral] (no tint, fog, shimmer or dimming) but keeps its falling weather and
/// thunder, which are story events the lines may talk about ("it starts to rain"); the
/// stage's reduced-motion setting is what calms those.
AirLook airFor(
  SceneWeather weather, {
  SkyTime time = SkyTime.day,
  EffectMood mood = EffectMood.cheerful,
  bool looks = true,
}) {
  if (weather == SceneWeather.neutral) return const AirLook();
  final night = time == SkyTime.night;
  final base = switch (weather) {
    SceneWeather.neutral => const AirLook(),
    SceneWeather.sunny => night
        ? const AirLook(saturation: 1.05, stars: 1.6)
        : const AirLook(
            saturation: 1.18,
            contrast: 1.08,
            level: 1.04,
            tint: 0xFFFFD27A,
            tintAmount: 0.10,
            shimmer: 1,
            glow: 1.1),
    SceneWeather.clear => const AirLook(),
    SceneWeather.cloudy => AirLook(
        saturation: 0.72,
        contrast: 0.94,
        level: night ? 1 : 0.93,
        tint: 0xFFB7BFCB,
        tintAmount: 0.10,
        glow: 0.75,
        stars: 0.3),
    SceneWeather.foggy => AirLook(
        saturation: 0.7,
        contrast: 0.85,
        level: night ? 1 : 0.98,
        tint: night ? 0xFF9AA6BF : 0xFFD9DDE2,
        tintAmount: 0.08,
        fog: night ? 0.45 : 0.6,
        glow: 0.7,
        stars: 0.2),
    SceneWeather.rainy => AirLook(
        saturation: 0.7,
        contrast: 0.94,
        level: night ? 1 : 0.86,
        tint: 0xFFA9B4C6,
        tintAmount: 0.12,
        glow: 0.55,
        stars: 0,
        streams: StageWeather.rain),
    SceneWeather.snowy => AirLook(
        saturation: 0.8,
        contrast: 0.92,
        level: night ? 1 : 0.98,
        tint: 0xFFDCE6F2,
        tintAmount: 0.12,
        glow: 0.7,
        stars: 0.3,
        streams: StageWeather.snow),
    SceneWeather.stormy => AirLook(
        saturation: 0.6,
        contrast: 1.0,
        level: night ? 0.9 : 0.74,
        tint: 0xFF8C93A6,
        tintAmount: 0.16,
        glow: 0.45,
        stars: 0,
        streams: StageWeather.rain,
        thunder: true),
  };
  if (!looks) return AirLook(streams: base.streams, thunder: base.thunder);
  final (sat, fog) = switch (mood) {
    EffectMood.cheerful => (1.04, 1.0),
    EffectMood.exciting => (1.06, 1.0),
    EffectMood.calm => (0.96, 1.0),
    EffectMood.spookyButKind => (0.9, 1.25),
  };
  return AirLook(
    saturation: base.saturation * sat,
    contrast: base.contrast,
    level: base.level,
    tint: base.tint,
    tintAmount: base.tintAmount,
    fog: (base.fog * fog).clamp(0.0, 1.0),
    shimmer: base.shimmer,
    glow: base.glow,
    stars: base.stars,
    streams: base.streams,
    thunder: base.thunder,
  );
}

/// What a story's mood sets when the writer doesn't (revision 3: the owner's "a set of effects
/// or tweaks to all effects" per mood): the scenes' default weather, the glows' strength, a
/// factor on every particle effect's amount and whether lasting effects come and go softly.
typedef MoodLook = ({
  SceneWeather weather,
  LightStrength glow,
  double particles,
  TransitionPace pace,
});

/// The defaults per [EffectMood] (the story mood the tones map to: funny → cheerful, exciting →
/// exciting, calm, sad but hopeful, serious, dreamy and unbearably boring → calm, a little spooky
/// → spooky-but-kind; the story modifiers spike). The writer's per-tone choices (dreamy → foggy,
/// unbearably boring → cloudy) go further: see `docs/evaluations/lighting.md`.
MoodLook moodLook(EffectMood mood) => switch (mood) {
      EffectMood.cheerful => (
          weather: SceneWeather.sunny,
          glow: LightStrength.normal,
          particles: 1.0,
          pace: TransitionPace.normal,
        ),
      EffectMood.exciting => (
          weather: SceneWeather.clear,
          glow: LightStrength.strong,
          particles: 1.3,
          pace: TransitionPace.quick,
        ),
      EffectMood.calm => (
          weather: SceneWeather.clear,
          glow: LightStrength.soft,
          particles: 0.7,
          pace: TransitionPace.slow,
        ),
      EffectMood.spookyButKind => (
          weather: SceneWeather.foggy,
          glow: LightStrength.normal,
          particles: 0.8,
          pace: TransitionPace.slow,
        ),
    };
