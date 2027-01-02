// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../../captions/captions_model.dart'
    show CaptionBackground, CaptionStyle;
import '../../effects/effects_model.dart' show StageDetail;
import '../domain/stage_style.dart';

/// The family's stage settings on this device (`shared_preferences`, keys prefixed `theater.`):
/// the speaker cue style (`theater.cue`), the caption style (`theater.caption`), the caption
/// font (`theater.captionFont`: `look` or a reading font's family name) and the caption
/// background (`theater.captionBackground`; plan design-settings-theater) and the weather
/// looks (`theater.weatherLooks`, plan scene-looks);
/// and, measured by the stage itself, never set by the family (plan lit-figures-and-shadows,
/// ADR-0037), its detail level (`theater.stage.detail`), the app version that measured it
/// (`theater.stage.detail.version`) and the good shows in a row since
/// (`theater.stage.detail.goodShows`).
///
/// Reads never fail: a missing or unknown value or an unavailable store gives the default
/// ([SpeakerCueStyle.glow], [CaptionStyle.band], "As the look" (null), [CaptionBackground.soft],
/// [WeatherLooks.automatic]). Writes throw when the store is unavailable.
class StagePreferences {
  StagePreferences([Future<SharedPreferences> Function()? store])
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const _cueKey = 'theater.cue';
  static const _captionKey = 'theater.caption';
  static const _captionFontKey = 'theater.captionFont';
  static const _captionBackgroundKey = 'theater.captionBackground';

  /// The setting "How do the effects look?", gone with plan effect-looks: never read, and taken
  /// away with the next write.
  static const retiredLookKey = 'theater.effectsLook';

  static const _weatherLooksKey = 'theater.weatherLooks';
  static const detailKey = 'theater.stage.detail';
  static const detailVersionKey = 'theater.stage.detail.version';
  static const detailGoodShowsKey = 'theater.stage.detail.goodShows';

  static const defaultCueStyle = SpeakerCueStyle.glow;
  static const defaultCaptionStyle = CaptionStyle.band;
  static const defaultCaptionBackground = CaptionBackground.soft;

  /// What `theater.captionFont` holds for "As the look".
  static const captionFontAsLook = 'look';
  static const defaultWeatherLooks = WeatherLooks.automatic;

  Future<SpeakerCueStyle> cueStyle() =>
      _read(_cueKey, SpeakerCueStyle.values, defaultCueStyle);

  Future<void> setCueStyle(SpeakerCueStyle style) async =>
      (await _toWrite()).setString(_cueKey, style.name);

  Future<CaptionStyle> captionStyle() =>
      _read(_captionKey, CaptionStyle.values, defaultCaptionStyle);

  Future<void> setCaptionStyle(CaptionStyle style) async =>
      (await _toWrite()).setString(_captionKey, style.name);

  /// The caption font's family name as stored; null for "As the look" (a missing value, the
  /// word `look`, an unavailable store). Whether this version bundles the family is
  /// [captionFontOf]'s question.
  Future<String?> captionFont() async {
    try {
      final name = (await _store()).getString(_captionFontKey);
      return name == null || name.isEmpty || name == captionFontAsLook
          ? null
          : name;
    } on Object {
      return null;
    }
  }

  /// Keeps the caption font [family]; null: "As the look".
  Future<void> setCaptionFont(String? family) async => (await _toWrite())
      .setString(_captionFontKey, family ?? captionFontAsLook);

  Future<CaptionBackground> captionBackground() => _read(_captionBackgroundKey,
      CaptionBackground.values, defaultCaptionBackground);

  Future<void> setCaptionBackground(CaptionBackground background) async =>
      (await _toWrite()).setString(_captionBackgroundKey, background.name);

  Future<WeatherLooks> weatherLooks() =>
      _read(_weatherLooksKey, WeatherLooks.values, defaultWeatherLooks);

  Future<void> setWeatherLooks(WeatherLooks looks) async =>
      (await _toWrite()).setString(_weatherLooksKey, looks.name);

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
    final store = await _toWrite();
    await store.setString(detailKey, level.name);
    await store.setString(detailVersionKey, version);
    await store.setInt(detailGoodShowsKey, goodShows);
  }

  /// The store for a write, without what this version no longer knows.
  Future<SharedPreferences> _toWrite() async {
    final store = await _store();
    if (store.containsKey(retiredLookKey)) {
      await store.remove(retiredLookKey);
    }
    return store;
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
