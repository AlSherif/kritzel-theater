// SPDX-License-Identifier: AGPL-3.0-or-later

import 'effect_look.dart';
import 'effect_variants.dart';
import 'light_rules.dart';
import 'look_grade.dart';
import 'scene_time.dart';

/// What a scene's look does to the stage (plan scene-looks, Decision 5): the parameters the
/// effects draw, resolved from the scene's weather, season, time of day and mood look by the
/// part `looks` (`resolveSceneLook`). Pure values; the stage applies them.
///
/// - the grade: [darkness] of the night (0..[maxNightDarkness]) in [nightColour] (null: the
///   drawing's own night colour, deepened by [nightStrength]); the combined [grade] of the time,
///   the season, the weather and the mood look (in that order, already eased for the night);
///   the time's [sky] region grade and where its low sun stands ([lowSun], 0..1 of the stage);
/// - the weather: [fog], the sunny [shimmer] (0..1), the [clouds], [rain] or [snow] it plays for
///   the whole scene (null: none; counts already scaled by [particles]), [cloudTint] the
///   clouds' stage tint, [thunder] now and then with its [lightning];
/// - for the steps and for the lights (plan lights-and-toolkit): the [rainbow] a rainbow step
///   plays, the [variants] chosen per renderer, the glows' scale ([glow], [weatherGlow], and
///   [weatherSunGlow] on a drawn sun's glow: the looks spike's K15, a sun doesn't glow through
///   snow and storm), the
///   sky bodies ([bodies], [stars]), the time ([time], [timeLook]), the effects' [motion] and
///   the mood's transition [pace];
/// - [graded]: false when the weather is `neutral` or the family switched "Weather looks" off
///   (only the time of day grades then).
final class StageLook {
  const StageLook({
    this.time = SceneTime.day,
    this.timeLook = TimeLook.neutral,
    this.night = false,
    this.nightStrength = NightStrength.normal,
    this.darkness = 0,
    this.nightColour,
    this.grade = LookGrade.neutral,
    this.sky = SkyGrade.none,
    this.lowSun,
    this.graded = false,
    this.glow = GlowScale.none,
    this.weatherGlow = 1,
    this.weatherSunGlow = 1,
    this.particles = 1,
    this.motion = EffectMood.cheerful,
    this.pace,
    this.fog = 0,
    this.shimmer = 0,
    this.clouds,
    this.cloudTint = 0,
    this.rain,
    this.snow,
    this.thunder = false,
    this.lightning = const LightningLook(shape: BoltShape.diagonal),
    this.rainbow = const RainbowLook(),
    this.bodies = SkyBodiesLook.plain,
    this.stars = 1,
    this.variants = const {},
  });

  /// No look: a plain day exactly as drawn (a stage without definitions).
  static const StageLook plain = StageLook();

  /// The time of day; null for a defined time this version has no rules for (it plays by its
  /// definition's values alone).
  final SceneTime? time;
  final TimeLook timeLook;
  final bool night;
  final NightStrength nightStrength;
  final double darkness;
  final int? nightColour;
  final LookGrade grade;
  final SkyGrade sky;
  final ({double x, double y})? lowSun;
  final bool graded;
  final GlowScale glow;
  final double weatherGlow;
  final double weatherSunGlow;
  final double particles;
  final EffectMood motion;
  final TransitionPace? pace;
  final double fog;
  final double shimmer;
  final CloudLook? clouds;
  final double cloudTint;
  final StreamLook? rain;
  final StreamLook? snow;
  final bool thunder;
  final LightningLook lightning;
  final RainbowLook rainbow;
  final SkyBodiesLook bodies;
  final double stars;
  final Map<String, String> variants;
}
