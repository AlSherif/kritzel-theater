// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../../effects/effects_model.dart' show StageDetail;
import '../domain/stage_style.dart';

/// The family's stage settings on this device (`shared_preferences`, keys prefixed `theater.`):
/// the speaker cue style (`theater.cue`), the caption style (`theater.caption`), the effects
/// look (`theater.effectsLook`) and the weather looks (`theater.weatherLooks`, plan scene-looks);
/// and, measured by the stage itself, never set by the family (plan lit-figures-and-shadows,
/// ADR-0037), its detail level (`theater.stage.detail`), the app version that measured it
/// (`theater.stage.detail.version`) and the good shows in a row since
/// (`theater.stage.detail.goodShows`).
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
  static const detailKey = 'theater.stage.detail';
  static const detailVersionKey = 'theater.stage.detail.version';
  static const detailGoodShowsKey = 'theater.stage.detail.goodShows';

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

  /// The detail level the stage measured on this device, the app version that measured it and
  /// the good shows in a row since; a missing or unknown level reads as none (null), a missing
  /// count as 0; an unavailable store gives none.
  Future<({StageDetail? level, String? version, int goodShows})>
      detail() async {
    try {
      final store = await _store();
      final name = store.getString(detailKey);
      return (
        level:
            StageDetail.values.where((level) => level.name == name).firstOrNull,
        version: store.getString(detailVersionKey),
        goodShows: store.getInt(detailGoodShowsKey) ?? 0,
      );
    } on Object {
      return (level: null, version: null, goodShows: 0);
    }
  }

  /// Keeps the measured detail [level], the app [version] that measured it and the [goodShows]
  /// in a row.
  Future<void> setDetail(StageDetail level,
      {required String version, required int goodShows}) async {
    final store = await _store();
    await store.setString(detailKey, level.name);
    await store.setString(detailVersionKey, version);
    await store.setInt(detailGoodShowsKey, goodShows);
  }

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
