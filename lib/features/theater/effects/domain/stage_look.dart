// SPDX-License-Identifier: AGPL-3.0-or-later

import 'effect_look.dart';
import 'effect_variants.dart';
import 'light_bow.dart';
import 'light_rig.dart';
import 'light_rules.dart';
import 'look_grade.dart';

/// What a scene's look does to the stage (plan scene-looks, Decision 5; plan light-rig): the
/// parameters the effects draw, resolved from the scene's weather, season, time of day and mood
/// look by the part `looks` (`resolveSceneLook`). Pure values; the stage applies them.
///
/// - the light: the scene's [rig] (the time of day under the weather; null: none, the picture
///   as drawn, a `neutral` weather by day), the time ([timeId], the definition whose values
///   play, an alias resolved, and [timeLook]), whether it is a [night] and its
///   [nightStrength];
/// - the colours: the combined [grade] of the season and the mood look (after the rig; eased
///   for the night);
/// - the weather: the [clouds], [rain] or [snow] it plays for the whole scene (null: none;
///   counts already scaled by [particles]), [cloudTint] the clouds' stage tint, [thunder] now
///   and then with its [lightning], and what it does to the drawn clouds ([cloudDark] toward
///   their storm grey, while graded; [cloudDrift] in stage units per second; plan drawn-clouds);
/// - for the steps and for the lights (plan lights-and-toolkit): the [rainbow] a rainbow step
///   plays, the [variants] chosen per renderer, the glows' scale ([glow], [weatherGlow], and
///   [weatherSunGlow] on a drawn sun's glow: the looks spike's K15, a sun doesn't glow through
///   snow and storm), the sky bodies ([bodies], [stars]), the effects' [motion] and the mood's
///   transition [pace];
/// - [graded]: false when the weather is `neutral` or the family switched "Weather looks" off
///   (the weather, the season and the mood look play neutral then).
final class StageLook {
  const StageLook({
    this.timeId = 'noon',
    this.timeLook = TimeLook.neutral,
    this.night = false,
    this.nightStrength = NightStrength.normal,
    this.rig,
    this.grade = LookGrade.neutral,
    this.graded = false,
    this.glow = GlowScale.none,
    this.weatherGlow = 1,
    this.weatherSunGlow = 1,
    this.particles = 1,
    this.motion = EffectMood.cheerful,
    this.pace,
    this.clouds,
    this.cloudTint = 0,
    this.rain,
    this.snow,
    this.thunder = false,
    this.lightning = const LightningLook(shape: BoltShape.diagonal),
    this.rainbow = BowLook.bright,
    this.afterRain,
    this.cloudDark = 0,
    this.cloudDrift = 0,
    this.bodies = SkyBodiesLook.plain,
    this.stars = 1,
    this.variants = const {},
  });

  /// No look: a plain day exactly as drawn (a stage without definitions).
  static const StageLook plain = StageLook();

  /// The time of day's definition id whose values play (an alias resolved: `day` plays `noon`).
  final String timeId;
  final TimeLook timeLook;
  final bool night;
  final NightStrength nightStrength;

  /// The scene's light; null: the picture as drawn.
  final LightRig? rig;
  final LookGrade grade;
  final bool graded;
  final GlowScale glow;
  final double weatherGlow;
  final double weatherSunGlow;
  final double particles;
  final EffectMood motion;
  final TransitionPace? pace;
  final CloudLook? clouds;
  final double cloudTint;
  final StreamLook? rain;
  final StreamLook? snow;
  final bool thunder;
  final LightningLook lightning;
  final BowLook rainbow;

  /// The strength of the rainbow that comes by itself when rain ends into this look's weather
  /// under a low sun (plan weather-renderers, Decision 11: `afterRain` of `clear` and `sunny`,
  /// 0.6); null: none.
  final double? afterRain;

  /// How far the weather darkens the drawn clouds (0..1; 0 when not [graded]) and how fast it
  /// moves them (stage units per second; plan drawn-clouds).
  final double cloudDark;
  final double cloudDrift;
  final SkyBodiesLook bodies;
  final double stars;
  final Map<String, String> variants;

  /// How dark the scene is (0..1, the rig's [LightRig.darkness]; 0 as drawn).
  double get darkness => rig?.darkness ?? 0;
}
