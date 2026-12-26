// SPDX-License-Identifier: AGPL-3.0-or-later

import 'json_extras.dart';
import 'look_id.dart';
import 'story_script.dart';

/// The story's own looks (format v5, the looks spike's "Parameters for format v5"): its mood look
/// and its season. A scene may override either ([SceneLook.mood], [SceneLook.season]).
class StoryLook {
  const StoryLook({
    this.mood = LookIds.noMood,
    this.season = LookIds.noSeason,
    this.extras = JsonExtras.empty,
  });

  /// No mood look and no season: what a code-built script plays (Decision 4).
  static const plain = StoryLook();

  /// The mood look (`cheerful`, `calm`, `spooky`, `boring`, …; `none`).
  final LookId mood;

  /// The season (`winter`, `spring`, `summer`, `autumn`; `none`).
  final LookId season;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026).
  final JsonExtras extras;

  @override
  bool operator ==(Object other) =>
      other is StoryLook &&
      other.mood == mood &&
      other.season == season &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(StoryLook, mood, season, extras);
}

/// How dark a night time of day is (`night`, `moonlitNight`); ignored by day.
enum TimeStrength { soft, normal, strong }

/// Whether the light sources of the scene's drawing glow by the theater's rules ([auto]) or not
/// at all ([off]: the writer switched them off; a glow step still lights one).
enum LightSources { auto, off }

/// Whether sky bodies follow the time of day ([auto]: a drawn sun hides at night, a drawn moon
/// and stars by day) or stay as drawn ([asDrawn]).
enum SkyBodies { auto, asDrawn }

/// A scene's look (format v5): its weather, time of day and how dark a night is, where low or
/// moon light falls, whether the drawing's light sources glow and sky bodies follow the time,
/// the variants it asks for, and overrides of the story's mood look and season. Every id refers
/// to the theater's definitions; an unknown well-formed one plays as its axis's neutral look.
/// A scene built without a weather plays a clear sky (plan light-rig, Decision 11: the default
/// is a clear day at noon); a stored `neutral` keeps meaning "as drawn" (Decision 13).
class SceneLook {
  SceneLook({
    this.weather = LookIds.clear,
    this.time = LookIds.day,
    this.nightStrength = TimeStrength.normal,
    this.lightOn,
    this.lightSources = LightSources.auto,
    this.skyBodies = SkyBodies.auto,
    Map<String, LookId> variants = const {},
    this.mood,
    this.season,
    this.extras = JsonExtras.empty,
  }) : variants = Map.unmodifiable(variants);

  /// The look a code-built scene plays (Decision 4; plan light-rig, Decision 11): a clear sky,
  /// day (the theater plays it as noon), no overrides.
  static final plain = SceneLook();

  /// The weather (`neutral`, `sunny`, `clear`, `cloudy`, `foggy`, `rainy`, `snowy`, `stormy`).
  final LookId weather;

  /// The time of day from the scene's start (`day`, `sunrise`, `sunset`, `night`,
  /// `moonlitNight`); the `night` and `day` stage effects change it within the scene.
  final LookId time;

  /// How dark a night is.
  final TimeStrength nightStrength;

  /// The role the moonlight (moonlit night) or the low sun's light (sunrise, sunset) falls on;
  /// null = across the stage.
  final RoleId? lightOn;

  final LightSources lightSources;
  final SkyBodies skyBodies;

  /// The variants the scene asks for, by renderer (`lightning` → `lightning.sheet`); empty = the
  /// look picks them.
  final Map<String, LookId> variants;

  /// The scene's mood look instead of the story's; null = the story's.
  final LookId? mood;

  /// The scene's season instead of the story's; null = the story's.
  final LookId? season;

  /// Unknown keys of this object as read, written back unchanged (ADR-0026).
  final JsonExtras extras;

  /// This look with the given fields changed.
  SceneLook copyWith({
    LookId? weather,
    LookId? time,
    TimeStrength? nightStrength,
    LightSources? lightSources,
    SkyBodies? skyBodies,
  }) =>
      SceneLook(
        weather: weather ?? this.weather,
        time: time ?? this.time,
        nightStrength: nightStrength ?? this.nightStrength,
        lightOn: lightOn,
        lightSources: lightSources ?? this.lightSources,
        skyBodies: skyBodies ?? this.skyBodies,
        variants: variants,
        mood: mood,
        season: season,
        extras: extras,
      );

  @override
  bool operator ==(Object other) =>
      other is SceneLook &&
      other.weather == weather &&
      other.time == time &&
      other.nightStrength == nightStrength &&
      other.lightOn == lightOn &&
      other.lightSources == lightSources &&
      other.skyBodies == skyBodies &&
      _sameMap(other.variants, variants) &&
      other.mood == mood &&
      other.season == season &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(
        weather,
        time,
        nightStrength,
        lightOn,
        lightSources,
        skyBodies,
        Object.hashAllUnordered(
            variants.entries.map((e) => Object.hash(e.key, e.value))),
        mood,
        season,
        extras,
      );
}

bool _sameMap<K, V>(Map<K, V> a, Map<K, V> b) {
  if (a.length != b.length) return false;
  for (final MapEntry(:key, :value) in a.entries) {
    if (!b.containsKey(key) || b[key] != value) return false;
  }
  return true;
}
