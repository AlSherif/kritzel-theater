// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show LookId, LookStep, SceneLook, StoryLook, StoryMood;

import '../../effects/effects_model.dart';
import 'look_catalog.dart';
import 'look_definition.dart';
import 'look_values.dart';

/// The renderers a scene picks a variant for.
const _renderers = [
  'lightning',
  'clouds',
  'rain',
  'snow',
  'stars',
  'sun',
  'moon',
  'rainbow',
];

/// The stage look of a scene (plan scene-looks, Decision 5; the looks spike's rules; plan
/// light-rig): [scene]'s weather, time of day with its strength and variants, its mood look and
/// season (or the [story]'s), from [catalog]'s definitions; an unknown or missing id plays its
/// axis's neutral look (a missing or unknown time: `noon`, a clear day). [storyMood] moves the
/// effects when no mood look is chosen. [weatherLooks] false (the family's stage setting
/// "Weather looks: off", Decision 6) plays the weather, the season and the mood look neutral (no
/// grades, glow scaling or cloud tint; the time's light under fair weather) and keeps the rain,
/// the snow, the clouds, the thunder and the time of day with its strength. A `neutral` weather
/// leaves the stage as drawn the same way, and by day at the neutral time without any light of
/// the stage's (the definition's rule, Decision 13: as before this plan). [limits] are the
/// story's audience's (plan audience-setting; ADR-0039): for the little ones a scary variant
/// plays its gentle one and the lightning flashes softer.
///
/// The light is one rig ([rigOf], ADR-0036): the time of day under the weather, a night's
/// ambient by its strength and the mood's extra darkness (spooky-but-kind a little darker). The
/// season's and the mood look's grades combine after it (Decision 8), eased for the night
/// ([LookGrade.atNight]).
StageLook resolveSceneLook(
  SceneLook scene, {
  StoryLook story = StoryLook.plain,
  StoryMood storyMood = StoryMood.cheerful,
  required LookCatalog catalog,
  bool weatherLooks = true,
  required AudienceLimits limits,
}) {
  // For the little ones a scary time plays its gentle counterpart (plan
  // light-sources-and-shapes, Decision 6: pitch black is a strong night, without contour glows).
  final forAudience = catalog.timeForAudience(scene.time.id, limits);
  final timeDef = catalog.time(forAudience.id);
  final isNight = timeDef.look.isNight;
  final weather = catalog.weather(scene.weather.id, night: isNight);
  final moodId = (scene.mood ?? story.mood).id;
  final seasonId = (scene.season ?? story.season).id;
  final mood = catalog.mood(moodId);
  final season = catalog.season(seasonId);
  final graded = weatherLooks && !weather.neutral;
  final strength = NightStrength.values
          .where((n) => n.name == forAudience.strength)
          .firstOrNull ??
      NightStrength.values.byName(scene.nightStrength.name);
  final hasMood = moodId != neutralIds[DefinitionAxis.mood] &&
      catalog.find(DefinitionAxis.mood, moodId) != null;
  final motion = graded && hasMood
      ? mood.motion
      : EffectMood.values.byName(storyMood.name);
  final asDrawn =
      weather.neutral && timeDef.id == neutralIds[DefinitionAxis.time];
  final rig = asDrawn
      ? null
      : rigOf(timeDef.look, graded ? weather.rig : WeatherLook.clear,
          strength: strength,
          moodDarken:
              graded ? motion.darken * 0.25 + mood.style.nightDarken : 0);
  final lit = rig == null || rig.isAsDrawn ? null : rig;
  final grade = LookGrade.combine([
    if (graded) season.style.grade,
    if (graded) mood.style.grade,
  ]).atNight(lit?.darkness ?? 0);
  final variants = {
    for (final renderer in _renderers)
      renderer: catalog.forAudience(
          renderer,
          variantFor(renderer,
              chosen: scene.variants[renderer]?.id,
              mood: graded ? mood.style : LookStyle.none,
              season: graded ? season.style : LookStyle.none,
              weather: weather.variants,
              fallback: catalog.defaultVariant(renderer)),
          limits),
  };
  LookDefinition? variant(String renderer) =>
      catalog.variant(renderer, variants[renderer]);
  final particles =
      graded ? season.style.particles * mood.style.particles : 1.0;
  CloudLook? clouds;
  if (weather.clouds) {
    final c = cloudsOf(variant('clouds'));
    clouds = CloudLook(
        count: math.max(1, (c.count * math.min(1.3, particles)).round()),
        size: c.size,
        speed: c.speed,
        alpha: c.alpha,
        colours: c.colours,
        band: c.band,
        shade: c.shade,
        wobble: c.wobble);
  }
  StreamLook? stream(String kind) {
    if (weather.streams != kind) return null;
    final s = streamOf(variant(kind));
    return StreamLook(
        count: math.max(1, (s.count * particles).round()),
        speed: s.speed,
        size: s.size,
        slantDeg: s.slantDeg,
        sway: s.sway,
        alpha: s.alpha,
        tint: graded ? s.tint : 0,
        streak: s.streak,
        slant: s.slant,
        glint: s.glint,
        splash: s.splash);
  }

  return StageLook(
    timeId: timeDef.id,
    timeLook: timeDef.look,
    night: isNight,
    nightStrength: strength,
    rig: lit,
    grade: grade,
    graded: graded,
    glow: graded ? season.style.glow.then(mood.style.glow) : GlowScale.none,
    weatherGlow: graded ? weather.glow : 1,
    weatherSunGlow: graded ? weather.sunGlow : 1,
    particles: particles,
    motion: motion,
    pace: graded ? mood.style.pace ?? season.style.pace : null,
    clouds: clouds,
    cloudTint: graded ? clouds?.shade ?? 0 : 0,
    rain: stream('rain'),
    snow: stream('snow'),
    thunder: weather.thunder,
    lightning: limits.lightning(lightningOf(variant('lightning'))),
    rainbow: rainbowOf(variant('rainbow')),
    afterRain: graded ? weather.afterRain : null,
    // The drawn clouds darken with the grade and move with the weather (plan drawn-clouds).
    cloudDark: graded ? weather.cloudDark : 0,
    cloudDrift: weather.neutral ? 0 : weather.cloudDrift,
    // A sky-body variant someone picked wins over the time's bodies; a renderer's default
    // doesn't (the moonlit night's full moon would be lost to the default crescent).
    bodies: skyBodiesOf([
      for (final r in const ['stars', 'sun', 'moon'])
        if (variants[r] == catalog.defaultVariant(r)) bodiesOf(variant(r)),
      timeDef.bodies,
      if (graded) season.bodies,
      for (final r in const ['stars', 'sun', 'moon'])
        if (variants[r] != catalog.defaultVariant(r)) bodiesOf(variant(r)),
      if (graded) mood.bodies,
    ]),
    stars: weather.stars,
    variants: variants,
  );
}

/// [look] after [step]: every axis the step names changes, the rest stays (a look change within
/// a scene, format v5; the `night` and `day` stage effects change the time the same way).
SceneLook lookAfter(SceneLook look, LookStep step) => SceneLook(
      weather: step.weather ?? look.weather,
      time: step.time ?? look.time,
      nightStrength: step.nightStrength ?? look.nightStrength,
      lightOn: look.lightOn,
      lightSources: step.lightSources ?? look.lightSources,
      skyBodies: step.skyBodies ?? look.skyBodies,
      variants: look.variants,
      mood: step.mood ?? look.mood,
      season: step.season ?? look.season,
      extras: look.extras,
    );

/// The variant of [renderer] a stage effect step plays (Decision 7): the step's own [chosen]
/// one when it belongs to [renderer], else the scene's ([look]'s pick: the writer's, the mood
/// look's, the season's, the weather's or the default); under [limits] (plan audience-setting)
/// a scary one plays its gentle counterpart.
LookDefinition? stepVariant(
    LookCatalog catalog, StageLook look, String renderer, LookId? chosen,
    {required AudienceLimits limits}) {
  final id = chosen != null && chosen.id.startsWith('$renderer.')
      ? chosen.id
      : look.variants[renderer];
  return catalog.variant(
      renderer, id == null ? null : catalog.forAudience(renderer, id, limits));
}
