// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/playwright/data/openrouter_playwright.dart';
import 'package:kritzel_theater/features/stories/playwright/data/prompts/play_prompts.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show DealtCards, PlayCommission, PlayLength, StepIds, StoryPlan;

import 'craft_deck_fixture.dart';

/// The size of what the playwright is sent for the largest deal (plan new-cards, acceptance):
/// the play step's instructions (the craft core, the audience card and the play step) and the
/// cards of the wish (the longest tone, genre and idea as that audience reads them, device
/// notes included, and the language card) stay under 9,000 characters; the wish's cards alone
/// take less than a third of the material the playwright may send
/// (`OpenRouterPlaywright.maxMaterialCharacters`), so the figures, the places and the
/// family's wish keep their room.
void main() {
  final deck = shippedCraftDeck;

  CraftCard longest(Iterable<CraftCard> cards, String audience) =>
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
                    tone: longest(deck.tones, audience),
                    genre: longest(deck.genres, audience),
                    idea: longest(deck.ideas, audience))));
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
            contains(deck.textFor(longest(deck.tones, audience), audience)));
      }
    }
    // The little ones read their own audience card and length, the longest instructions.
    expect(sizes.values.reduce((a, b) => a > b ? a : b), greaterThan(6000),
        reason: '$sizes');
  });

  test('the core and the plan step stay within their size marks', () {
    // Round 1's core has 1,765 characters and its plan step 776 (the deck plan
    // writer-pipeline shipped): the study's core may be 500 longer, its plan step 400.
    expect(deck.core.length, inInclusiveRange(1766, 1765 + 500));
    expect(deck.step(StepIds.plan)!.length, inInclusiveRange(777, 776 + 400));
  });
}
