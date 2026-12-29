// SPDX-License-Identifier: AGPL-3.0-or-later

import 'craft_card.dart';
import 'craft_deck.dart';
import 'fact_card.dart';

/// What a story asks the deck for: the ids of the [tone], [genre] and [idea] its brief holds
/// (null = none), and whether the idea is drawn at random ([surprise]: "Surprise me", another
/// idea than [idea]).
final class CardPicks {
  const CardPicks({this.tone, this.genre, this.idea, this.surprise = false});

  final String? tone;
  final String? genre;
  final String? idea;
  final bool surprise;
}

/// The cards a story is dealt: its [tone], [genre] and [idea], each null when the story asked
/// for none or for an id the deck doesn't hold. Such ids are in [unknown] (`kind/id`): the
/// brief keeps them, the request leaves them out. And its [facts]: the checked true facts its
/// figures matched (`matchFacts`; at most two, often none), which the playwright may use.
final class DealtCards {
  DealtCards(
      {this.tone,
      this.genre,
      this.idea,
      List<String> unknown = const [],
      List<FactCard> facts = const []})
      : unknown = List.unmodifiable(unknown),
        facts = List.unmodifiable(facts);

  final CraftCard? tone;
  final CraftCard? genre;
  final CraftCard? idea;
  final List<String> unknown;
  final List<FactCard> facts;

  /// The dealt cards in the order the request names them: idea, tone, genre.
  List<CraftCard> get cards => [
        if (idea case final card?) card,
        if (tone case final card?) card,
        if (genre case final card?) card,
      ];
}

/// Deals [picks] from [deck] (ADR-0038, decision 2). Today a story is dealt what it asked for:
/// its tone, genre and idea. With [CardPicks.surprise] the idea is one of the deck's ideas
/// other than the picked one, chosen by [pick] (an index below the count; a random one in the
/// app, a fixed one in tests); a deck without another idea deals none.
DealtCards dealCards(CardPicks picks, CraftDeck deck,
    [int Function(int count)? pick]) {
  final unknown = <String>[];
  CraftCard? known(String kind, String? id) {
    final card = deck.card(kind, id);
    if (id != null && card == null) unknown.add('$kind/$id');
    return card;
  }

  final CraftCard? idea;
  if (picks.surprise) {
    final choices = [
      for (final c in deck.ideas)
        if (c.id != picks.idea) c,
    ];
    idea =
        choices.isEmpty || pick == null ? null : choices[pick(choices.length)];
  } else {
    idea = known(CardKinds.idea, picks.idea);
  }
  return DealtCards(
    idea: idea,
    tone: known(CardKinds.tone, picks.tone),
    genre: known(CardKinds.genre, picks.genre),
    unknown: unknown,
  );
}

/// The idea "Surprise me" picks: one of [deck]'s ideas other than [current], by [pick]; null
/// when the deck has no other idea.
String? surpriseIdea(
        CraftDeck deck, String? current, int Function(int count) pick) =>
    dealCards(CardPicks(idea: current, surprise: true), deck, pick).idea?.id;
