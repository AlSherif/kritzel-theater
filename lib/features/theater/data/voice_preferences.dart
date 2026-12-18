// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/voice_choice.dart';

/// The family's voice settings on this device (`shared_preferences`, keys prefixed `theater.`):
/// the preferred voice per language (none = automatic, the best installed voice), the narrator's
/// voice per language ("Narrator only"; none = the same voice as every part) and the tempo.
///
/// Reads never fail: a missing value or an unavailable store gives the default (automatic,
/// [Tempo.normal]). Writes throw when the store is unavailable.
class VoicePreferences {
  VoicePreferences([Future<SharedPreferences> Function()? store])
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const _tempoKey = 'theater.tempo';
  static String _voiceKey(String language) => 'theater.voice.$language';
  static String _narratorKey(String language) =>
      'theater.narratorVoice.$language';

  /// The preferred voice id for the language of [tag] (BCP 47); null = automatic.
  Future<String?> voiceFor(String tag) => _read(_voiceKey(languageOf(tag)));

  /// Stores [voiceId] as the preferred voice for the language of [tag]; null = automatic.
  Future<void> setVoiceFor(String tag, String? voiceId) =>
      _write(_voiceKey(languageOf(tag)), voiceId);

  /// The narrator's voice id for the language of [tag] (a Personal Voice for the narrator only);
  /// null = the narrator speaks with the voice of every part ([voiceFor]).
  Future<String?> narratorVoiceFor(String tag) =>
      _read(_narratorKey(languageOf(tag)));

  /// Stores [voiceId] as the narrator's voice for the language of [tag]; null = the same voice as
  /// every part.
  Future<void> setNarratorVoiceFor(String tag, String? voiceId) =>
      _write(_narratorKey(languageOf(tag)), voiceId);

  Future<String?> _read(String key) async {
    try {
      return (await _store()).getString(key);
    } on Object {
      return null;
    }
  }

  Future<void> _write(String key, String? value) async {
    final store = await _store();
    if (value == null) {
      await store.remove(key);
    } else {
      await store.setString(key, value);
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
