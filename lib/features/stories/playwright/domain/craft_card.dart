// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../script/script.dart' show StoryMood;
import 'tone_looks.dart';

/// The kinds of craft card this version deals. A card's kind is an open string (ADR-0026): a
/// card file may hold kinds a later version adds (plan new-cards: `spice`, `language`, `core`,
/// `exemplar`); the deck keeps them and deals none of them.
abstract final class CardKinds {
  /// How the story feels (funny, calm …); sets the story's mood and the looks it starts from.
  static const tone = 'tone';

  /// What kind of story it is (fairy tale, rhymes …).
  static const genre = 'genre';

  /// A prepared story idea ("a lost thing is found"), mostly for a family without a prompt.
  /// A story's brief stores its id as `seed`.
  static const idea = 'idea';

  /// The kinds this version knows, in the card file's order.
  static const known = [tone, genre, idea];
}

/// One craft card (ADR-0038, decision 2): a piece of the writer's craft a story is dealt. Its
/// [kind] and its stable [id] (stored in a story's brief), the [labels] the family sees by
/// language, and the [text] the writer is sent (English, like every model instruction; a label
/// is more than a word, owner 2026-12-19). The request says `<what>: <English label>. <text>`,
/// as the story modifiers spike measured it. A tone card also carries the story [mood] it sets
/// and the [looks] it starts from. [extras] holds every key of the card file this version
/// doesn't read, unchanged (ADR-0026).
final class CraftCard {
  CraftCard({
    required this.kind,
    required this.id,
    Map<String, String> labels = const {},
    this.text = '',
    this.mood,
    this.looks,
    Map<String, Object?> extras = const {},
  })  : labels = Map.unmodifiable(labels),
        extras = Map.unmodifiable(extras);

  final String kind;
  final String id;

  /// The labels by language code (`en`, `de`). Unmodifiable.
  final Map<String, String> labels;

  /// The instruction the writer is sent; empty for a card of a kind this version doesn't know
  /// that carries none.
  final String text;

  /// The story mood a tone sets (the spike's fixed table, review C6); null for other cards and
  /// for a mood this version doesn't know (then the writer picks the mood).
  final StoryMood? mood;

  /// The looks a tone starts from; null for other cards.
  final ToneLooks? looks;

  /// What this version doesn't read of the card. Unmodifiable.
  final Map<String, Object?> extras;

  /// The label in [language]; the English one for a language the card has no label in, the id
  /// for a card without labels.
  String label(String language) => labels[language] ?? labels['en'] ?? id;
}
