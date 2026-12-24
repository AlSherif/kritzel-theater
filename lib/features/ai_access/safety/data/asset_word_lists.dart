// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../domain/word_check.dart';
import '../domain/word_ports.dart';

/// The bundled lists (plan language-check): `assets/ai_access/word_lists/de.txt`, `en.txt` and
/// the false friends in `allow.txt`; read once, kept for the app's life.
final class AssetWordLists implements WordListSource {
  AssetWordLists({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  Future<WordLists>? _loaded;

  /// The folder of the list files.
  static const folder = 'assets/ai_access/word_lists';

  /// The languages with a list.
  static const languages = ['de', 'en'];

  @override
  Future<WordLists> load() {
    final loaded = _loaded ??= _read();
    // A failed read is tried again next time.
    loaded.then<void>((_) {}, onError: (Object _) {
      if (identical(_loaded, loaded)) _loaded = null;
    });
    return loaded;
  }

  Future<WordLists> _read() async => WordLists(
        lists: [
          for (final language in languages)
            parseWordList(
                language, await _bundle.loadString('$folder/$language.txt')),
        ],
        allow: parseAllowList(await _bundle.loadString('$folder/allow.txt')),
      );
}
