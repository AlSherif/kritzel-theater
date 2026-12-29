// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show CommissionFigure;

import 'craft_deck_fixture.dart';

/// The match of plan fact-cards (T3): which checked facts a story's figures are dealt.
void main() {
  final deck = shippedFactDeck;

  CommissionFigure figure(String name,
          {String? kind,
          List<String> tags = const [],
          bool optional = false}) =>
      CommissionFigure(name: name, kind: kind, tags: tags, optional: optional);

  List<String> deal(List<CommissionFigure> figures,
          {String language = 'en',
          int seed = 1,
          String audience = 'child',
          List<String> fits = const [],
          FactDeck? from}) =>
      [
        for (final fact in matchFacts(figures,
            language: language,
            deck: from ?? deck,
            random: Random(seed),
            audience: audience,
            fits: fits))
          fact.id,
      ];

  /// Every fact some seed deals [figures].
  Set<String> dealtOverSeeds(List<CommissionFigure> figures,
          {String language = 'en',
          String audience = 'child',
          List<String> fits = const []}) =>
      {
        for (var seed = 0; seed < 60; seed++)
          ...deal(figures,
              language: language, seed: seed, audience: audience, fits: fits),
      };

  Set<String> factsOn(String subject) => {
        for (final fact in deck.facts)
          if (fact.subjects.contains(subject)) fact.id,
      };

  test('the German and the English forms, plurals and compounds match', () {
    final octopus = factsOn('octopus');
    expect(octopus, isNotEmpty);
    for (final (name, language) in [
      ('Tintenfisch', 'de'),
      ('Oktopus', 'de'),
      ('der kleine Krake', 'de'),
      ('octopuses', 'en'),
      ('Octopus', 'en'),
    ]) {
      final dealt = dealtOverSeeds([figure(name)], language: language);
      expect(dealt, isNotEmpty, reason: name);
      expect(octopus.containsAll(dealt), isTrue, reason: '$name: $dealt');
    }
    // What it is counts like the name, and so does the word of its kind tag.
    expect(dealtOverSeeds([figure('Otto', kind: 'octopus')]), isNotEmpty);
    expect(
        dealtOverSeeds([
          figure('Otto', tags: ['kind:octopus'])
        ]),
        isNotEmpty);
    expect(
        dealtOverSeeds([
          figure('Otto', tags: ['Kind:Octopus'])
        ], language: 'de'),
        isNotEmpty,
        reason: 'a tag is language-free');
  });

  test('a word matches in the story\'s language only', () {
    expect(deal([figure('Tintenfisch')], language: 'en'), isEmpty);
    expect(deal([figure('octopuses')], language: 'de'), isEmpty);
  });

  test('no match on a part of another word, and the longest run wins', () {
    final star = factsOn('star');
    final starfish = factsOn('starfish');
    expect(star.intersection(starfish), isEmpty);
    for (final name in ['Starfish', 'a sea star', 'Sea-Stars']) {
      final dealt = dealtOverSeeds([figure(name)]);
      expect(dealt, isNotEmpty, reason: name);
      expect(starfish.containsAll(dealt), isTrue, reason: '$name: $dealt');
    }
    expect(star.containsAll(dealtOverSeeds([figure('Star')])), isTrue);
    expect(dealtOverSeeds([figure('Star')]), isNotEmpty);
    // "Starling" holds "star" and is no star; "Catalogue" no cat.
    expect(deal([figure('Starling')]), isEmpty);
    expect(deal([figure('Catalogue')]), isEmpty);
    // A colour, a style or a setting tag's word names no subject.
    expect(
        deal([
          figure('Thing', tags: ['colour:orange', 'style:star', 'mood:cat'])
        ]),
        isEmpty);
  });

  test('without a match, no fact; with an empty deck, none', () {
    expect(deal([figure('Zorblatt', kind: 'squiggle')]), isEmpty);
    expect(deal(const []), isEmpty);
    expect(deal([figure('Cat')], from: FactDeck.empty), isEmpty);
  });

  test('at most two facts, never two on the same subject', () {
    final cast = [
      figure('Mimi', kind: 'cat'),
      figure('Rex', kind: 'dog'),
      figure('Hoppel', kind: 'rabbit'),
      figure('Otto', kind: 'octopus'),
      figure('Sun'),
      figure('Moon'),
    ];
    for (var seed = 0; seed < 200; seed++) {
      final dealt = [
        for (final id in deal(cast, seed: seed)) deck.fact(id)!,
      ];
      expect(dealt, hasLength(2), reason: 'seed $seed');
      expect(dealt[0].subjects.toSet().intersection(dealt[1].subjects.toSet()),
          isEmpty,
          reason: 'seed $seed: ${dealt.map((f) => f.id)}');
    }
    // One figure, one subject: one fact, however many the subject has.
    expect(factsOn('cat').length, greaterThan(1));
    for (var seed = 0; seed < 50; seed++) {
      final dealt = deal([figure('Cat')], seed: seed);
      expect(dealt, hasLength(1), reason: 'seed $seed');
    }
  });

  test('never two facts through one matched word', () {
    // The German "Eis" is ice and ice cream.
    final ice = factsOn('ice');
    final iceCream = factsOn('icecream');
    expect(ice, isNotEmpty);
    expect(iceCream, isNotEmpty);
    final seen = <String>{};
    for (var seed = 0; seed < 200; seed++) {
      final dealt = deal([figure('Eis')], language: 'de', seed: seed);
      expect(dealt, hasLength(1), reason: 'seed $seed: $dealt');
      seen.addAll(dealt);
    }
    expect(seen.intersection(ice), isNotEmpty);
    expect(seen.intersection(iceCream), isNotEmpty);
    // A second word of its own lets the second fact in.
    expect(
        deal([figure('Eis'), figure('Katze')], language: 'de'), hasLength(2));
  });

  test('a seeded random among several matches', () {
    final cast = [figure('Cat'), figure('Dog'), figure('Rabbit')];
    expect(deal(cast, seed: 7), deal(cast, seed: 7));
    expect(dealtOverSeeds(cast).length, greaterThan(3));
    expect(
        {
          for (var seed = 0; seed < 60; seed++)
            deal(cast, seed: seed).join(','),
        }.length,
        greaterThan(3));
  });

  test('a fact the tone or the genre fits comes first; without one, any', () {
    final cats = factsOn('cat');
    final spooky = {
      for (final id in cats)
        if (deck.fact(id)!.fits.contains('spooky') &&
            deck.fact(id)!.suits('child'))
          id,
    };
    expect(spooky, isNotEmpty);
    expect(spooky.length, lessThan(cats.length));
    expect(dealtOverSeeds([figure('Cat')], fits: ['spooky']), spooky);
    // A tone no cat fact names, and an id nobody knows: any cat fact.
    expect(dealtOverSeeds([figure('Cat')], fits: ['noSuchTone']).length,
        greaterThan(spooky.length));
  });

  test('only facts that suit the audience are dealt', () {
    final teenOnly = [
      for (final fact in deck.facts)
        if (!fact.suits('child')) fact,
    ];
    expect(teenOnly, isNotEmpty);
    for (final fact in teenOnly) {
      expect(fact.suits('little'), isFalse, reason: fact.id);
      expect(fact.suits('teen'), isTrue, reason: fact.id);
      // An audience this version doesn't know reads as the child's.
      expect(fact.suits('toddler'), isFalse, reason: fact.id);
    }
    final falcon = deck.fact('peregrine')!;
    final subject = deck.subjects[falcon.subjects.first]!;
    final cast = [figure(subject.words['en']!.first)];
    expect(dealtOverSeeds(cast, audience: 'teen'), contains('peregrine'));
    expect(dealtOverSeeds(cast, audience: 'adult'), contains('peregrine'));
    for (final audience in ['little', 'child', 'toddler']) {
      expect(dealtOverSeeds(cast, audience: audience),
          isNot(contains('peregrine')),
          reason: audience);
    }
    // The little ones get only theirs.
    for (final id in dealtOverSeeds(
        [figure('Cat'), figure('Dog'), figure('Octopus')],
        audience: 'little')) {
      expect(deck.fact(id)!.audiences, contains('little'), reason: id);
    }
  });

  test(
      'the family\'s figures are read; the library\'s candidates only when '
      'there are no others', () {
    final cats = factsOn('cat');
    final dealt =
        dealtOverSeeds([figure('Zorblatt'), figure('Cat', optional: true)]);
    expect(dealt, isEmpty);
    final only = dealtOverSeeds([figure('Cat', optional: true)]);
    expect(only, isNotEmpty);
    expect(cats.containsAll(only), isTrue);
  });

  test('a kind tag\'s word is English in every story; a name is the story\'s',
      () {
    // "Wand" is a wall in German and a magic wand in English.
    final small = FactDeck([
      FactCard(id: 'wall', subjects: const ['wall'], texts: const {'en': 'W.'}),
      FactCard(id: 'wand', subjects: const ['wand'], texts: const {'en': 'M.'}),
    ], subjects: {
      'wall': FactSubject('wall', words: const {
        'en': ['wall'],
        'de': ['Wand', 'Mauer'],
      }),
      'wand': FactSubject('wand', words: const {
        'en': ['wand'],
        'de': ['Zauberstab'],
      }),
    });
    final tagged = [
      figure('Ding', tags: ['kind:wand'])
    ];
    expect(deal(tagged, language: 'de', from: small), ['wand']);
    expect(deal(tagged, language: 'en', from: small), ['wand']);
    expect(deal([figure('Wand')], language: 'de', from: small), ['wall']);
    expect(deal([figure('Wand')], language: 'en', from: small), ['wand']);
  });

  test('two facts never share a matched word or tag, whichever comes first',
      () {
    final small = FactDeck([
      FactCard(id: 'ice', subjects: const ['ice'], texts: const {'en': 'I.'}),
      FactCard(
          id: 'cream', subjects: const ['icecream'], texts: const {'en': 'C.'}),
    ], subjects: {
      'ice': FactSubject('ice', words: const {
        'de': ['Eis'],
        'en': ['ice'],
      }),
      'icecream': FactSubject('icecream', words: const {
        'de': ['Eis'],
        'en': ['ice cream'],
      }, tags: const [
        'kind:ice cream'
      ]),
    });
    final seen = <String>{};
    for (var seed = 0; seed < 60; seed++) {
      final dealt = deal([
        figure('Eis', tags: ['kind:ice cream'])
      ], language: 'de', seed: seed, from: small);
      expect(dealt, hasLength(1), reason: 'seed $seed: $dealt');
      seen.addAll(dealt);
    }
    expect(seen, {'ice', 'cream'});
  });

  test('a subject the table does not hold never matches', () {
    final small = FactDeck([
      FactCard(id: 'a', subjects: const ['ghost'], texts: const {'en': 'A.'}),
      FactCard(
          id: 'b',
          subjects: const ['cat'],
          texts: const {'en': 'B.', 'de': 'B'}),
    ], subjects: {
      'cat': FactSubject('cat', words: const {
        'en': ['cat']
      })
    });
    expect(deal([figure('ghost'), figure('cat')], from: small), ['b']);
    expect(small.fact('b')!.text('fr'), 'B.');
    expect(small.fact('b')!.text('de'), 'B');
    // Without its own list a fact suits every audience from the child up.
    expect(small.fact('b')!.suits('little'), isFalse);
    expect(small.fact('b')!.suits('adult'), isTrue);
  });
}
