// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'craft_deck_fixture.dart';

/// The shipped craft cards (plan craft-cards; the modifier list's tests before it): the 8
/// tones, 7 genres and 25 story ideas in their order, each with an id, both labels and a text,
/// each tone with its mood and start looks.
void main() {
  final deck = shippedCraftDeck;

  test(
      'the deck holds 8 tones, 7 genres and 25 story ideas (Decision 16, plan '
      'modifiers-round-2), and nothing it doesn\'t know', () {
    expect(deck.version, 2);
    expect(deck.notes, isEmpty);
    expect(deck.cards.where((c) => CardKinds.known.contains(c.kind)),
        hasLength(40));
    expect(deck.tones.map((m) => m.id), [
      'funny',
      'exciting',
      'calm',
      'spooky',
      'sadHopeful',
      'serious',
      'dreamy',
      'unbearablyBoring',
    ]);
    expect(deck.genres.map((m) => m.id), [
      'fairyTale',
      'rhyme',
      'slapstick',
      'detective',
      'fable',
      'musical',
      'ballad',
    ]);
    expect(deck.ideas, hasLength(25));
    expect(
        deck.ideas.map((m) => m.id),
        containsAll([
          'rescue',
          'fightTheDragon',
          'thatsMine',
          'defense',
          'attack',
          'spellGoesWrong',
          'swapped',
          'treasureMap',
          'somethingEscapes',
          'bigSecret',
          'unexpectedVisitor',
        ]));
    // Round 2's new ideas come last, so the list's order stays (plan modifiers-round-2).
    expect(deck.ideas.skip(21).map((m) => m.id), [
      'misunderstoodMonster',
      'raceAgainstTime',
      'upsideDownDay',
      'bigShow',
    ]);
  });

  test('every card has an id, both labels and a text', () {
    for (final kind in CardKinds.known) {
      final ids = <String>{};
      for (final m in deck.ofKind(kind)) {
        expect(m.kind, kind);
        expect(m.id, matches(RegExp(r'^[a-z][A-Za-z]+$')));
        expect(ids.add(m.id), isTrue, reason: 'duplicate ${m.id}');
        expect(m.labels.keys, unorderedEquals(['en', 'de']), reason: m.id);
        expect(m.label('en').trim(), isNotEmpty, reason: m.id);
        expect(m.label('de').trim(), isNotEmpty, reason: m.id);
        // A language without a label reads the English one.
        expect(m.label('fr'), m.label('en'));
        expect(m.text.length, greaterThan(40), reason: m.id);
        expect(m.text, endsWith('.'), reason: m.id);
        expect(m.extras, isEmpty, reason: m.id);
      }
    }
  });

  test('every tone has a story mood, by the spike\'s table, and start looks',
      () {
    StoryMood? moodOf(String? id) => deck.card(CardKinds.tone, id)?.mood;
    for (final tone in deck.tones) {
      expect(tone.mood, isNotNull, reason: tone.id);
      expect(tone.looks, isNotNull, reason: tone.id);
      expect(tone.looks!.variants, isNotEmpty, reason: tone.id);
    }
    for (final card in [...deck.genres, ...deck.ideas]) {
      expect(card.mood, isNull, reason: card.id);
      expect(card.looks, isNull, reason: card.id);
    }
    expect(moodOf('funny'), StoryMood.cheerful);
    expect(moodOf('exciting'), StoryMood.exciting);
    expect(moodOf('spooky'), StoryMood.spookyButKind);
    expect(moodOf('dreamy'), StoryMood.calm);
    expect(moodOf('unbearablyBoring'), StoryMood.calm);
    expect(moodOf(null), isNull);
    expect(moodOf('gone'), isNull);
  });

  test('an id this deck doesn\'t hold is no card, nor is another kind\'s', () {
    expect(deck.card(CardKinds.idea, 'rescue')?.label('en'), 'Rescue');
    expect(deck.card(CardKinds.idea, 'gone'), isNull);
    expect(deck.card(CardKinds.tone, null), isNull);
    expect(deck.card(CardKinds.tone, 'rescue'), isNull);
    expect(CraftDeck.empty.card(CardKinds.tone, 'funny'), isNull);
  });

  test('the deck and its cards can\'t be changed', () {
    expect(() => deck.cards.add(deck.cards.first), throwsUnsupportedError);
    expect(() => deck.tones.clear(), throwsUnsupportedError);
    expect(() => deck.cards.first.labels['en'] = 'x', throwsUnsupportedError);
    expect(
        () => deck.tones.first.looks!.variants.clear(), throwsUnsupportedError);
  });

  test('round 2\'s texts ask for a turn and an ending that pays off', () {
    expect(deck.card(CardKinds.tone, 'funny')!.text,
        contains('comes back three times'));
    expect(deck.card(CardKinds.tone, 'unbearablyBoring')!.text,
        contains('everyone misses it'));
    for (final id in ['serious', 'dreamy']) {
      expect(deck.card(CardKinds.tone, id)!.text,
          endsWith('Keep it short: a few lines per scene.'),
          reason: id);
    }
    expect(deck.card(CardKinds.idea, 'bigShow')!.label('de'),
        'Die große Vorstellung');
    expect(deck.card(CardKinds.idea, 'whoIsWho'), isNull,
        reason: 'measured, not taken');
  });

  test('the ballad is a rhyming heroic tale', () {
    final ballad = deck.card(CardKinds.genre, 'ballad')!;
    expect(ballad.text, contains('rhyming heroic tale'));
    expect(ballad.label('de'), 'Ballade');
  });
}
