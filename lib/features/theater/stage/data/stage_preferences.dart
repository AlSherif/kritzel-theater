// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/stage_style.dart';

/// The family's stage settings on this device (`shared_preferences`, keys prefixed `theater.`):
/// the speaker cue style (`theater.cue`), the caption style (`theater.caption`), the effects
/// look (`theater.effectsLook`) and the weather looks (`theater.weatherLooks`, plan scene-looks).
///
/// Reads never fail: a missing or unknown value or an unavailable store gives the default
/// ([SpeakerCueStyle.glow], [CaptionStyle.band], [EffectsLook.automatic],
/// [WeatherLooks.automatic]). Writes throw when the store is unavailable.
class StagePreferences {
  StagePreferences([Future<SharedPreferences> Function()? store])
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const _cueKey = 'theater.cue';
  static const _captionKey = 'theater.caption';
  static const _effectsLookKey = 'theater.effectsLook';
  static const _weatherLooksKey = 'theater.weatherLooks';

  static const defaultCueStyle = SpeakerCueStyle.glow;
  static const defaultCaptionStyle = CaptionStyle.band;
  static const defaultEffectsLook = EffectsLook.automatic;
  static const defaultWeatherLooks = WeatherLooks.automatic;

  Future<SpeakerCueStyle> cueStyle() =>
      _read(_cueKey, SpeakerCueStyle.values, defaultCueStyle);

  Future<void> setCueStyle(SpeakerCueStyle style) async =>
      (await _store()).setString(_cueKey, style.name);

  Future<CaptionStyle> captionStyle() =>
      _read(_captionKey, CaptionStyle.values, defaultCaptionStyle);

  Future<void> setCaptionStyle(CaptionStyle style) async =>
      (await _store()).setString(_captionKey, style.name);

  Future<EffectsLook> effectsLook() =>
      _read(_effectsLookKey, EffectsLook.values, defaultEffectsLook);

  Future<void> setEffectsLook(EffectsLook look) async =>
      (await _store()).setString(_effectsLookKey, look.name);

  Future<WeatherLooks> weatherLooks() =>
      _read(_weatherLooksKey, WeatherLooks.values, defaultWeatherLooks);

  Future<void> setWeatherLooks(WeatherLooks looks) async =>
      (await _store()).setString(_weatherLooksKey, looks.name);

  Future<T> _read<T extends Enum>(
      String key, List<T> values, T fallback) async {
    try {
      final name = (await _store()).getString(key);
      return values.firstWhere((value) => value.name == name,
          orElse: () => fallback);
    } on Object {
      return fallback;
    }
  }
}
