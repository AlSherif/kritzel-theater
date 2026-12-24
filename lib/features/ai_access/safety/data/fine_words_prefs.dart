// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/word_check.dart' show foldWord;
import '../domain/word_ports.dart';

/// The parent's fine words in `shared_preferences` (`ai_access.fineWords`, a list of words; plan
/// language-check, Decision 10): only the words, nothing about the requests.
final class FineWordsPrefs implements FineWords {
  FineWordsPrefs({Future<SharedPreferences> Function()? store})
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const _key = 'ai_access.fineWords';

  /// The longest word kept, in characters (a word, not a text).
  static const maxWordLength = 60;

  @override
  Future<List<String>> read() async {
    try {
      return (await _store()).getStringList(_key) ?? const [];
    } on Object {
      return const [];
    }
  }

  @override
  Future<void> add(String word) async {
    final trimmed = word.trim();
    if (foldWord(trimmed).isEmpty || trimmed.length > maxWordLength) return;
    final store = await _store();
    final words = store.getStringList(_key) ?? const [];
    final folded = foldWord(trimmed);
    if (words.any((w) => foldWord(w) == folded)) return;
    await store.setStringList(_key, [...words, trimmed]);
  }

  @override
  Future<void> remove(String word) async {
    final store = await _store();
    final folded = foldWord(word);
    final words = store.getStringList(_key) ?? const [];
    final kept = [
      for (final w in words)
        if (foldWord(w) != folded) w
    ];
    if (kept.isEmpty) {
      await store.remove(_key);
    } else {
      await store.setStringList(_key, kept);
    }
  }
}
