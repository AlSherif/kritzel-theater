// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../playwright/craft_deck_fixture.dart';
import 'writing_fixtures.dart';

/// The facts a request's commission is dealt (plan fact-cards, T3): by the request's seed,
/// for the story's audience, the tone's and the genre's first.
void main() {
  List<String> factsOf(StoryRequest request,
          {String audience = 'child', bool facts = true}) =>
      [
        for (final fact
            in commissionOf(request, audience: audience, facts: facts).facts)
          fact.id,
      ];

  test('one request deals the same facts every time; another seed, others', () {
    final request = meadowRequest(factDeck: shippedFactDeck, factSeed: 11);
    final dealt = factsOf(request);
    expect(dealt, hasLength(2));
    expect(factsOf(request), dealt);
    // As the story's audience reads its cards, the facts stay.
    expect(factsOf(request.forAudience('child')), dealt);
    expect(
        {
          for (var seed = 0; seed < 40; seed++)
            factsOf(meadowRequest(factDeck: shippedFactDeck, factSeed: seed))
                .join(','),
        }.length,
        greaterThan(3));
  });

  test('without a fact deck, or when asked without facts, none', () {
    expect(factsOf(meadowRequest()), isEmpty);
    expect(factsOf(meadowRequest(factDeck: shippedFactDeck), facts: false),
        isEmpty);
  });

  test('the facts are in the story\'s language and suit its audience', () {
    // The meadow's figures are named in German: an English story matches no word of theirs.
    expect(factsOf(meadowRequest(factDeck: shippedFactDeck, language: 'en')),
        isEmpty);
    for (var seed = 0; seed < 40; seed++) {
      final request = meadowRequest(factDeck: shippedFactDeck, factSeed: seed);
      for (final audience in ['little', 'child', 'teen', 'adult']) {
        for (final id in factsOf(request, audience: audience)) {
          expect(shippedFactDeck.fact(id)!.suits(audience), isTrue,
              reason: '$id for $audience');
        }
      }
    }
  });

  test('a fact the tone or the genre fits is dealt first', () {
    for (var seed = 0; seed < 40; seed++) {
      final request = meadowRequest(
          brief: meadowBrief(tone: 'spooky', genre: 'detective'),
          factDeck: shippedFactDeck,
          factSeed: seed);
      final first = shippedFactDeck.fact(factsOf(request).first)!;
      expect(first.fits.any({'spooky', 'detective'}.contains), isTrue,
          reason: 'seed $seed: ${first.id}');
    }
  });

  test('a figure\'s light word counts as its light tag', () {
    // The request keeps a figure's light in its own field; the list names the moon by
    // `lightsource:moon`.
    final moon = FactDeck([
      FactCard(id: 'moonFact', subjects: const [
        'moon'
      ], texts: const {
        'de': 'Mond.',
        'en': 'Moon.',
      }, audiences: const [
        'child'
      ]),
    ], subjects: {
      'moon': FactSubject('moon', words: const {
        'de': ['Mond'],
        'en': ['moon'],
      }, tags: const [
        'lightsource:moon'
      ]),
    });
    StoryRequest withLight(String? light) =>
        switch (buildStoryRequest(meadowBrief(),
            deck: shippedCraftDeck,
            factDeck: moon,
            language: 'de',
            stageSets: [
              meadowSet()
            ],
            facts: {
              ...meadowFacts,
              const FigureRef('cat'):
                  FigureFacts(name: 'Mimi', what: 'gelber Kreis', light: light),
            })) {
          StoryRequestReady(:final request) => request,
          StoryRequestTooMuch() => throw StateError('too much'),
        };
    expect(factsOf(withLight('moon')), ['moonFact']);
    expect(factsOf(withLight(null)), isEmpty);
    // The playwright's cast sheet is as before: the light word is no tag there.
    expect(
        commissionOf(withLight('moon'), audience: 'child')
            .figures
            .expand((f) => f.tags),
        isNot(contains('lightsource:moon')));
  });

  test('the facts are not in the stager\'s or the single call\'s request', () {
    final request = meadowRequest(factDeck: shippedFactDeck);
    final commission = commissionOf(request, audience: 'child');
    expect(commission.facts, isNotEmpty);
    for (final fact in commission.facts) {
      expect(request.inputText, isNot(contains(fact.text('de'))));
    }
    expect(request.inputText, meadowRequest().inputText);
  });
}
