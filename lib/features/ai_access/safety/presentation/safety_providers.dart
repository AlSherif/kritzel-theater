// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/asset_word_lists.dart';
import '../data/fine_words_prefs.dart';
import '../domain/word_ports.dart';

/// The word check's lists: the bundled files (tests override it with small lists).
final wordListSourceProvider =
    Provider<WordListSource>((ref) => AssetWordLists());

/// The words a parent marked as fine on this device (tests override it).
final fineWordsProvider = Provider<FineWords>((ref) => FineWordsPrefs());

/// The fine words as the AI settings show them; refreshed after a change.
final fineWordListProvider =
    FutureProvider<List<String>>((ref) => ref.watch(fineWordsProvider).read());
