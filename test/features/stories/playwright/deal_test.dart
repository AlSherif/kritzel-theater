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
        const CardPicks(tone: 'grumpy', genre: 'ballad', idea: 'gone'), deck);
    expect(dealt.tone, isNull);
    expect(dealt.idea, isNull);
    expect(dealt.genre!.id, 'ballad');
    expect(dealt.unknown, unorderedEquals(['tone/grumpy', 'idea/gone']));
    // A tone id is no genre.
    expect(dealCards(const CardPicks(genre: 'funny'), deck).unknown,
        ['genre/funny']);
  });

  test('the brief keeps an unknown id, the request leaves it out', () {
    final brief = meadowBrief(tone: 'grumpy', genre: 'gone', seed: 'gone');
    final request = meadowRequest(brief: brief);
    expect(request.brief.tone, 'grumpy');
    expect(request.brief.genre, 'gone');
    expect(request.brief.seed, 'gone');
    expect(request.tone, isNull);
    expect(request.genre, isNull);
    expect(request.seed, isNull);
    expect(request.mood, isNull);
    expect(request.startLooks, isNull);
    expect(request.inputText, meadowRequest().inputText);
    expect(request.inputText, isNot(contains('grumpy')));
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

  test(
      'a writer reads a card\'s text for its audience and the device notes the '
      'card names, never another note (plan new-cards)', () {
    final sarcastic = deck.card(CardKinds.tone, 'sarcastic')!;
    // A text for each of the four audiences and a common one.
    final texts = {
      for (final a in ['little', 'child', 'teen', 'adult'])
        a: deck.textFor(sarcastic, a),
    };
    expect(texts.values.toSet(), hasLength(4));
    for (final a in ['child', 'teen', 'adult']) {
      expect(texts[a],
          startsWith('${sarcastic.text} ${sarcastic.textByAudience[a]}'),
          reason: a);
      expect(texts[a], contains(' Devices that fit: '), reason: a);
    }
    // The little ones' text stands in place of the common one and the notes (Decision 16:
    // their preamble says "No irony").
    expect(texts['little'], sarcastic.insteadFor['little']);
    expect(texts['little'], contains('there is no irony in the words'));
    expect(texts['little'], isNot(contains('Tell it with irony')));
    expect(texts['little'], isNot(contains('Devices that fit')));
    // An audience id nobody knows reads the common text with the notes.
    expect(deck.textFor(sarcastic, 'elders'),
        startsWith('${sarcastic.text} Devices that fit: '));
    expect(deck.textFor(sarcastic, 'elders'), isNot(contains('For children')));

    // Only the notes a card names, in its order; a card without any reads its text alone.
    for (final card in deck.cards) {
      final text = deck.textFor(card, 'child');
      for (final MapEntry(key: id, value: note) in deck.deviceNotes.entries) {
        expect(text.contains(note), card.devices.contains(id),
            reason: '${card.id}: $id');
      }
      if (card.devices.isEmpty && card.textByAudience['child'] == null) {
        expect(text, card.text, reason: card.id);
      }
    }
    final funny = deck.card(CardKinds.tone, 'funny')!;
    expect(funny.devices, ['deadpanAbsurdity', 'plainLogicEscalation']);
    expect(
        deck.textFor(funny, 'teen'),
        '${funny.text} Devices that fit: '
        '${deck.deviceNotes['deadpanAbsurdity']} '
        '${deck.deviceNotes['plainLogicEscalation']}');
    // A deck that lacks a note deals the card without it.
    final bare = deck.withDeviceNotes(const {});
    expect(bare.textFor(funny, 'teen'), funny.text);
  });

  test('a deck without another idea deals none', () {
    expect(surpriseIdea(CraftDeck.empty, null, (count) => 0), isNull);
    final one = CraftDeck([deck.ideas.first]);
    expect(surpriseIdea(one, null, (count) => 0), deck.ideas.first.id);
    expect(surpriseIdea(one, deck.ideas.first.id, (count) => 0), isNull);
    // Without a pick nothing is drawn.
    expect(dealCards(const CardPicks(surprise: true), deck).idea, isNull);
  });

  test('a card as an audience is dealt it reads the same for everybody after',
      () {
    final sarcastic = deck.card(CardKinds.tone, 'sarcastic')!;
    for (final audience in ['little', 'child', 'teen', 'adult', 'elders']) {
      final dealt = deck.cardFor(sarcastic, audience);
      expect(dealt.text, deck.textFor(sarcastic, audience), reason: audience);
      expect((dealt.id, dealt.kind, dealt.mood),
          (sarcastic.id, sarcastic.kind, sarcastic.mood));
      expect(dealt.labels, sarcastic.labels);
      expect(dealt.looks, same(sarcastic.looks));
      for (final other in ['little', 'child', 'adult']) {
        expect(deck.textFor(dealt, other), dealt.text,
            reason: '$audience/$other');
        expect(CraftDeck(const []).textFor(dealt, other), dealt.text);
      }
    }
  });

  test('a story without a tone takes its mood look from the story mood', () {
    expect(moodLooks.keys, unorderedEquals(StoryMood.values));
    expect(moodLooks[StoryMood.spookyButKind], const LookId('spooky'));
  });
}
