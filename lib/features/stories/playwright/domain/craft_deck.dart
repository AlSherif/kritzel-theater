// SPDX-License-Identifier: AGPL-3.0-or-later

import 'craft_card.dart';

/// The craft cards the app holds (ADR-0038, decision 2), as the card file lists them: the
/// order of [cards] is the file's, and the order of the chips. Unmodifiable. [notes] says what
/// the reader met and didn't know (an unknown key, an unknown kind, a newer version; ADR-0026):
/// reported, never dropped. [extras] holds the file's own unknown keys.
final class CraftDeck {
  CraftDeck(
    List<CraftCard> cards, {
    this.version = 1,
    List<String> notes = const [],
    Map<String, Object?> extras = const {},
  })  : cards = List.unmodifiable(cards),
        notes = List.unmodifiable(notes),
        extras = Map.unmodifiable(extras);

  /// A deck without cards: nothing to pick and nothing dealt.
  static final empty = CraftDeck(const []);

  final List<CraftCard> cards;

  /// The version the card file declares.
  final int version;
  final List<String> notes;
  final Map<String, Object?> extras;

  late final List<CraftCard> tones = ofKind(CardKinds.tone);
  late final List<CraftCard> genres = ofKind(CardKinds.genre);
  late final List<CraftCard> ideas = ofKind(CardKinds.idea);

  /// The cards of [kind], in the file's order. Unmodifiable.
  List<CraftCard> ofKind(String kind) =>
      List.unmodifiable(cards.where((c) => c.kind == kind));

  /// The card of [kind] with [id]; null for null or an id this deck doesn't hold (a brief
  /// keeps such an id as it is).
  CraftCard? card(String kind, String? id) => id == null
      ? null
      : cards.where((c) => c.kind == kind && c.id == id).firstOrNull;
}
