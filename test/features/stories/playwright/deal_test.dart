// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import '../writing/writing_fixtures.dart';
import 'craft_deck_fixture.dart';

/// The deal (plan craft-cards; ADR-0038, decision 2): a story is dealt the tone, genre and
/// idea it asked for; "Surprise me" draws another idea; an id the deck doesn't hold stays in
/// the brief and is left out of the request.
void main() {
  final deck = shippedCraftDeck;

  test('a story is dealt what it asked for', () {
    final dealt = dealCards(
        const CardPicks(tone: 'funny', genre: 'ballad', idea: 'rescue'), deck);
    expect(dealt.tone, same(deck.card(CardKinds.tone, 'funny')));
    expect(dealt.genre, same(deck.card(CardKinds.genre, 'ballad')));
    expect(dealt.idea, same(deck.card(CardKinds.idea, 'rescue')));
    expect(dealt.unknown, isEmpty);
    // The order the request names them in.
    expect(dealt.cards.map((c) => c.kind),
        [CardKinds.idea, CardKinds.tone, CardKinds.genre]);

    final none = dealCards(const CardPicks(), deck);
    expect(none.cards, isEmpty);
    expect(none.unknown, isEmpty);
  });

  test('an id the deck doesn\'t hold is reported and not dealt', () {
    final dealt = dealCards(
        const CardPicks(tone: 'sarcastic', genre: 'ballad', idea: 'gone'),
        deck);
    expect(dealt.tone, isNull);
    expect(dealt.idea, isNull);
    expect(dealt.genre!.id, 'ballad');
    expect(dealt.unknown, unorderedEquals(['tone/sarcastic', 'idea/gone']));
    // A tone id is no genre.
    expect(dealCards(const CardPicks(genre: 'funny'), deck).unknown,
        ['genre/funny']);
  });

  test('the brief keeps an unknown id, the request leaves it out', () {
    final brief = meadowBrief(tone: 'sarcastic', genre: 'gone', seed: 'gone');
    final request = meadowRequest(brief: brief);
    expect(request.brief.tone, 'sarcastic');
    expect(request.brief.genre, 'gone');
    expect(request.brief.seed, 'gone');
    expect(request.tone, isNull);
    expect(request.genre, isNull);
    expect(request.seed, isNull);
    expect(request.mood, isNull);
    expect(request.startLooks, isNull);
    expect(request.inputText, meadowRequest().inputText);
    expect(request.inputText, isNot(contains('sarcastic')));
  });

  test('"Surprise me" draws another idea, by the seeded pick', () {
    final ids = [for (final c in deck.ideas) c.id];
    expect(surpriseIdea(deck, null, (count) => 0), ids.first);
    expect(surpriseIdea(deck, null, (count) => count - 1), ids.last);
    // Never the one already picked: the choice is among the 24 others.
    expect(
        surpriseIdea(deck, ids.first, (count) {
          expect(count, ids.length - 1);
          return 0;
        }),
        ids[1]);
    // A seeded random gives the same ideas again.
    List<String?> draw(int seed) {
      final random = Random(seed);
      String? current;
      return [
        for (var i = 0; i < 30; i++)
          current = surpriseIdea(deck, current, random.nextInt),
      ];
    }

    final drawn = draw(7);
    expect(draw(7), drawn);
    expect(drawn, everyElement(isIn(ids)));
    for (var i = 1; i < drawn.length; i++) {
      expect(drawn[i], isNot(drawn[i - 1]));
    }
    // The tone and the genre are dealt as asked beside a drawn idea.
    final dealt = dealCards(
        const CardPicks(tone: 'calm', idea: 'rescue', surprise: true),
        deck,
        (count) => 0);
    expect(dealt.tone!.id, 'calm');
    expect(dealt.idea!.id, ids.first);
    expect(dealt.unknown, isEmpty);
  });

  test('a deck without another idea deals none', () {
    expect(surpriseIdea(CraftDeck.empty, null, (count) => 0), isNull);
    final one = CraftDeck([deck.ideas.first]);
    expect(surpriseIdea(one, null, (count) => 0), deck.ideas.first.id);
    expect(surpriseIdea(one, deck.ideas.first.id, (count) => 0), isNull);
    // Without a pick nothing is drawn.
    expect(dealCards(const CardPicks(surprise: true), deck).idea, isNull);
  });

  test('a story without a tone takes its mood look from the story mood', () {
    expect(moodLooks.keys, unorderedEquals(StoryMood.values));
    expect(moodLooks[StoryMood.spookyButKind], const LookId('spooky'));
  });
}
