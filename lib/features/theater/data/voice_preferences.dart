// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/voice_choice.dart';

/// The family's voice settings on this device (`shared_preferences`, keys prefixed `theater.`):
/// the preferred voice per language (none = automatic, the best installed voice) and the tempo.
///
/// Reads never fail: a missing value or an unavailable store gives the default (automatic,
/// [Tempo.normal]). Writes throw when the store is unavailable.
class VoicePreferences {
  VoicePreferences([Future<SharedPreferences> Function()? store])
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const _tempoKey = 'theater.tempo';
  static String _voiceKey(String language) => 'theater.voice.$language';

  /// The preferred voice id for the language of [tag] (BCP 47); null = automatic.
  Future<String?> voiceFor(String tag) async {
    try {
      return (await _store()).getString(_voiceKey(languageOf(tag)));
    } on Object {
      return null;
    }
  }

  /// Stores [voiceId] as the preferred voice for the language of [tag]; null = automatic.
  Future<void> setVoiceFor(String tag, String? voiceId) async {
    final store = await _store();
    final key = _voiceKey(languageOf(tag));
    if (voiceId == null) {
      await store.remove(key);
    } else {
      await store.setString(key, voiceId);
    }
  }

  Future<Tempo> tempo() async {
    try {
      final name = (await _store()).getString(_tempoKey);
      return Tempo.values.firstWhere((tempo) => tempo.name == name,
          orElse: () => Tempo.normal);
    } on Object {
      return Tempo.normal;
    }
  }

  Future<void> setTempo(Tempo tempo) async =>
      (await _store()).setString(_tempoKey, tempo.name);
}
