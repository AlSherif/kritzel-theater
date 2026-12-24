// SPDX-License-Identifier: AGPL-3.0-or-later

import 'word_check.dart';

/// Where the word check's lists come from (plan language-check): the bundled files in the app,
/// small lists in tests.
abstract interface class WordListSource {
  /// The lists and the false friends; loaded once.
  Future<WordLists> load();
}

/// Lists given as they are (tests, and a gateway built without the bundled lists).
final class FixedWordLists implements WordListSource {
  const FixedWordLists(this._lists);

  final WordLists _lists;

  @override
  Future<WordLists> load() async => _lists;
}

/// The words a parent marked as fine on this device (plan language-check, Decision 10): a
/// falsely flagged word (a child's name, say) that the check then skips. Never leaves the device.
abstract interface class FineWords {
  /// The words, as the parent marked them (each once, in the order they were added).
  Future<List<String>> read();

  /// Adds [word] (nothing happens for a word already there or an empty one).
  Future<void> add(String word);

  /// Removes [word].
  Future<void> remove(String word);
}

/// No fine words (tests, and a gateway built without the parent's list).
final class NoFineWords implements FineWords {
  const NoFineWords();

  @override
  Future<List<String>> read() async => const [];

  @override
  Future<void> add(String word) async {}

  @override
  Future<void> remove(String word) async {}
}
