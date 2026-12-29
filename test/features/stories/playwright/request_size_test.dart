// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/playwright/data/openrouter_playwright.dart';
import 'package:kritzel_theater/features/stories/playwright/data/prompts/play_prompts.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show PlayCommission, PlayLength, StepIds, StoryPlan;

import 'craft_deck_fixture.dart';

/// The size of what the playwright is sent for the largest deal (plan new-cards, acceptance):
/// the play step's instructions (the craft core, the audience card and the play step) and the
/// cards of the wish (the longest tone, genre and idea as that audience reads them, device
/// notes included, and the language card) stay under 9,000 characters; the wish's cards alone
/// take less than a third of the material the playwright may send
/// (`OpenRouterPlaywright.maxMaterialCharacters`), so the figures, the places and the
/// family's wish keep their room. With plan fact-cards the same holds with two facts.
/// The most the largest deal may take with two facts (plan fact-cards): plan new-cards'
/// 9,000 characters and the room of the two longest facts with their hooks and their frame.
const _mostWithFacts = 9000 + _factsRoom;

/// What two facts may add to the material: two texts of at most 140 characters, two hooks of
/// at most 120, the heading and the frame of each line.
const _factsRoom = 700;

void main() {
  final deck = shippedCraftDeck;

  CraftCard longest_(Iterable<CraftCard> cards, String audience) =>
      cards.reduce((a, b) =>
          deck.textFor(a, audience).length >= deck.textFor(b, audience).length
              ? a
              : b);

  test('the largest deal is under 9,000 characters for every audience', () {
    final sizes = <String, int>{};
    for (final audience in ['little', 'child', 'teen', 'adult']) {
      for (final language in ['de', 'en']) {
        final prompts = PlayPrompts(
            deck,
            PlayCommission(
                audience: audience,
                language: language,
                length: PlayLength.full,
                cards: DealtCards(
                    tone: longest_(deck.tones, audience),
                    genre: longest_(deck.genres, audience),
                    idea: longest_(deck.ideas, audience))));
        final sent = prompts.planAndPlay();
        final size = prompts.play(StoryPlan(text: '')).instructions.length +
            prompts.wishSheet.length;
        sizes['$audience/$language'] = size;
        expect(size, lessThan(9000), reason: '$audience/$language: $size');
        expect(prompts.wishSheet.length,
            lessThan(OpenRouterPlaywright.maxMaterialCharacters ~/ 3),
            reason: '$audience/$language');
        // The one call that plans and writes carries the plan step on top.
        expect(sent.instructions.length, lessThan(7000),
            reason: '$audience/$language: ${sent.instructions.length}');
        // The cards are in it as that audience reads them.
        expect(sent.user,
            contains(deck.textFor(longest_(deck.tones, audience), audience)));
      }
    }
    // The little ones read their own audience card and length, the longest instructions.
    expect(sizes.values.reduce((a, b) => a > b ? a : b), greaterThan(6000),
        reason: '$sizes');
  });

  test('two facts fit: the largest deal with the two longest facts', () {
    // Plan fact-cards: a story is dealt at most two facts, each with its hook.
    final sizes = <String, int>{};
    for (final language in ['de', 'en']) {
      int size(FactCard fact) =>
          fact.text(language).length + (fact.hook?.length ?? 0);
      final longest = [...shippedFactDeck.facts]
        ..sort((a, b) => size(b).compareTo(size(a)));
      for (final audience in ['little', 'child', 'teen', 'adult']) {
        DealtCards cards(List<FactCard> facts) => DealtCards(
            tone: longest_(deck.tones, audience),
            genre: longest_(deck.genres, audience),
            idea: longest_(deck.ideas, audience),
            facts: facts);
        PlayPrompts prompts(List<FactCard> facts) => PlayPrompts(
            deck,
            PlayCommission(
                audience: audience,
                language: language,
                length: PlayLength.full,
                cards: cards(facts)));
        final without = prompts(const []);
        final withFacts = prompts(longest.take(2).toList());
        expect(without.wishSheet, isNot(contains(factsHeading)));
        expect(withFacts.wishSheet, contains(factsHeading));
        final more = withFacts.wishSheet.length - without.wishSheet.length;
        // Two facts of at most 140 characters, two hooks of at most 120, and their frame.
        expect(more, inInclusiveRange(1, _factsRoom),
            reason: '$audience/$language');
        final total = withFacts.play(StoryPlan(text: '')).instructions.length +
            withFacts.wishSheet.length;
        sizes['$audience/$language'] = total;
        expect(total, lessThan(_mostWithFacts),
            reason: '$audience/$language: $total');
        // The wish with its cards and facts: a third of the material and the facts' room.
        expect(
            withFacts.wishSheet.length,
            lessThan(
                OpenRouterPlaywright.maxMaterialCharacters ~/ 3 + _factsRoom),
            reason: '$audience/$language');
        expect(withFacts.planAndPlay().instructions.length, lessThan(7000),
            reason: '$audience/$language');
      }
    }
    // The German deals with two facts pass plan new-cards' 9,000 by the facts' room at
    // most (the little ones' largest: 9,587).
    expect(sizes.values.reduce((a, b) => a > b ? a : b), greaterThan(9000),
        reason: '$sizes');
  });

  test('the core and the plan step stay within their size marks', () {
    // Round 1's core has 1,765 characters and its plan step 776 (the deck plan
    // writer-pipeline shipped): the study's core may be 500 longer, its plan step 400.
    expect(deck.core.length, inInclusiveRange(1766, 1765 + 500));
    expect(deck.step(StepIds.plan)!.length, inInclusiveRange(777, 776 + 400));
  });
}
