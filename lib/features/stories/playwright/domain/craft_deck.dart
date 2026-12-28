// SPDX-License-Identifier: AGPL-3.0-or-later

import 'craft_card.dart';

/// The craft cards the app holds (ADR-0038, decision 2), as the card file lists them: the
/// order of [cards] is the file's, and the order of the chips. Unmodifiable. [notes] says what
/// the reader met and didn't know (an unknown key, an unknown kind, a newer version; ADR-0026):
/// reported, never dropped. [extras] holds the file's own unknown keys. [deviceNotes] are the
/// device notes the cards name, by id, as the loader read them from their own files.
final class CraftDeck {
  CraftDeck(
    List<CraftCard> cards, {
    this.version = 1,
    List<String> notes = const [],
    Map<String, Object?> extras = const {},
    Map<String, String> deviceNotes = const {},
  })  : cards = List.unmodifiable(cards),
        notes = List.unmodifiable(notes),
        extras = Map.unmodifiable(extras),
        deviceNotes = Map.unmodifiable(deviceNotes);

  /// A deck without cards: nothing to pick and nothing dealt.
  static final empty = CraftDeck(const []);

  final List<CraftCard> cards;

  /// The version the card file declares.
  final int version;
  final List<String> notes;
  final Map<String, Object?> extras;

  /// The device notes by id (a device in our own words, one or a few sentences). A card names
  /// its notes; a note no card names is never dealt. Unmodifiable.
  final Map<String, String> deviceNotes;

  /// The ids of the device notes the cards name, each once, in the cards' order.
  late final List<String> deviceIds = List.unmodifiable({
    for (final card in cards) ...card.devices,
  });

  /// This deck with [deviceNotes] and [more] notes of the reader's (a note that is missing).
  CraftDeck withDeviceNotes(Map<String, String> deviceNotes,
          {List<String> more = const []}) =>
      CraftDeck(cards,
          version: version,
          notes: [...notes, ...more],
          extras: extras,
          deviceNotes: deviceNotes);

  /// [card] as a story for [audience] is dealt it: its text is [textFor]'s, and it carries no
  /// text per audience and no device note any more, so whoever reads it again, for any
  /// audience and from any deck, reads the same. For a request that is written without the
  /// deck at hand (the single-call writer, the stager's sheet).
  CraftCard cardFor(CraftCard card, String audience) => CraftCard(
        kind: card.kind,
        id: card.id,
        labels: card.labels,
        text: textFor(card, audience),
        mood: card.mood,
        looks: card.looks,
        extras: card.extras,
      );

  /// What a writer for the audience [audience] reads of [card] (plan new-cards, Decisions 4,
  /// 14 and 16; the wording the deck check measured):
  /// - the card's text for that audience in place of everything else, where it has one
  ///   ([CraftCard.insteadFor]);
  /// - else its common text, then what it adds for that audience
  ///   ([CraftCard.textByAudience]), then the device notes it names and this deck holds.
  ///
  /// An audience the card says nothing to (an id a later version adds, too) reads the common
  /// text with the notes. Never a note the card doesn't name.
  String textFor(CraftCard card, String audience) {
    if (card.insteadFor[audience] case final own?) return own;
    final more = card.textByAudience[audience];
    final text = more == null ? card.text : '${card.text} $more';
    final notes = [
      for (final id in card.devices)
        if (deviceNotes[id] case final note?) note,
    ];
    return notes.isEmpty ? text : '$text Devices that fit: ${notes.join(' ')}';
  }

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
