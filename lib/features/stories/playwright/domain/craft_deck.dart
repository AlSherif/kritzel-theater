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

  /// The craft core's text; empty for a deck without one.
  late final String core = ofKind(CardKinds.core).firstOrNull?.text ?? '';

  /// The audience card's text for the audience [id]; the child's for an audience without its
  /// own card (as the gateway writes under the child's rules for an id it doesn't know), empty
  /// for a deck without either.
  String audienceText(String id) =>
      (card(CardKinds.audience, id) ?? card(CardKinds.audience, 'child'))
          ?.text ??
      '';

  /// The language card's text for [language] (`de`, `en`); empty without one.
  String languageText(String language) =>
      card(CardKinds.language, language)?.text ?? '';

  /// The step card's text for [id] ([StepIds]); null for a deck without it.
  String? step(String id) => card(CardKinds.step, id)?.text;

  /// The cards of [kind], in the file's order. Unmodifiable.
  List<CraftCard> ofKind(String kind) =>
      List.unmodifiable(cards.where((c) => c.kind == kind));

  /// The card of [kind] with [id]; null for null or an id this deck doesn't hold (a brief
  /// keeps such an id as it is).
  CraftCard? card(String kind, String? id) => id == null
      ? null
      : cards.where((c) => c.kind == kind && c.id == id).firstOrNull;
}
