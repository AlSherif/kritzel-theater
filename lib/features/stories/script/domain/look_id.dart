// SPDX-License-Identifier: AGPL-3.0-or-later

/// The id of a look definition of the theater (ADR-0028, format v5): a weather, season, time of
/// day, mood look, effect variant, colour wash or particle preset, a light colour or a light
/// source's kind. Lower camel case, with at most one dot for a renderer's variant or a toolkit
/// preset (`lightning.diagonal`, `wash.sunsetSky`).
///
/// Open: a new look is a definition, not a format change. The script checks only the syntax
/// ([isWellFormed]); a well-formed id the theater doesn't know is kept, stored and plays as its
/// axis's neutral look (plans 4 and 5 of "Lighting & looks").
extension type const LookId(String id) {
  static final _pattern =
      RegExp(r'^[a-z][A-Za-z0-9]{0,39}(\.[a-z][A-Za-z0-9]{0,39})?$');

  /// Whether [id] has the form of a look id.
  static bool isWellFormed(String id) => _pattern.hasMatch(id);

  /// Whether this id has the form of a look id.
  bool get wellFormed => isWellFormed(id);
}

/// The built-in look ids the script itself needs: each axis's neutral look (the fallback of an
/// id the theater doesn't know) and the ids the v4 → v5 migration writes.
abstract final class LookIds {
  /// No weather look plays (the weather axis's neutral entry).
  static const neutralWeather = LookId('neutral');

  /// No season (the season axis's neutral entry).
  static const noSeason = LookId('none');

  /// No mood look (the mood axis's neutral entry).
  static const noMood = LookId('none');

  /// The times of day the migration writes; `day` is "no special time" (the theater plays it as noon).
  static const day = LookId('day');
  static const night = LookId('night');

  /// The weathers the migration writes (the lighting spike's eight, `neutral` included).
  static const sunny = LookId('sunny');
  static const clear = LookId('clear');
  static const cloudy = LookId('cloudy');
  static const rainy = LookId('rainy');
  static const snowy = LookId('snowy');
  static const foggy = LookId('foggy');

  /// The mood looks of the four story moods (the looks spike's "Parameters for format v5").
  static const cheerful = LookId('cheerful');
  static const exciting = LookId('exciting');
  static const calm = LookId('calm');
  static const spooky = LookId('spooky');

  /// A light's or glow's warm colour (the default of a directed light).
  static const warm = LookId('warm');
}
