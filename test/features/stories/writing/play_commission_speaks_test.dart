// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/playwright/data/prompts/play_prompts.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../playwright/craft_deck_fixture.dart' show shippedCraftDeck;
import 'writing_fixtures.dart';

// Who may be given lines (ADR-0015 as amended 2026-12-29, plan eval-inputs): every character;
// a thing only when the family gave it a voice. "Makes sounds" is a noise, never lines.
void main() {
  Map<String, ({bool speaks, bool sounds})> cast(StoryBrief brief,
      {Map<FigureRef, FigureFacts>? facts}) {
    final request = switch (buildStoryRequest(brief,
        deck: shippedCraftDeck,
        language: 'de',
        stageSets: [meadowSet()],
        facts: facts ?? meadowFacts)) {
      StoryRequestReady(:final request) => request,
      StoryRequestTooMuch() => throw StateError('too much'),
    };
    return {
      for (final f in commissionOf(request, audience: 'child').figures)
        f.name: (speaks: f.speaks, sounds: f.makesSounds),
    };
  }

  test('a character speaks, a thing has no lines, whatever noise it makes', () {
    final figures = cast(meadowBrief(prompt: null));
    expect(figures['Hoppel'], (speaks: true, sounds: true));
    expect(figures['Mimi']!.speaks, isTrue);
    expect(figures['Ball'], (speaks: false, sounds: false));
    expect(figures['Baum'], (speaks: false, sounds: false));
    // The owl is scenery that makes a sound: a noise for the stage, no lines.
    expect(figures['Eule'], (speaks: false, sounds: true));
  });

  test('a character the scan heard no sound from speaks all the same', () {
    final figures = cast(meadowBrief(), facts: {
      ...meadowFacts,
      const FigureRef('cat'):
          FigureFacts(name: 'Mimi', what: 'Fisch', makesSounds: false),
    });
    expect(figures['Mimi'], (speaks: true, sounds: false));
  });

  test('a thing the family gives a voice speaks: in the wish, or an own line',
      () {
    expect(
        cast(meadowBrief(prompt: 'Die Eule erzählt dem Baum ein Geheimnis.')),
        allOf(
          containsPair('Eule', (speaks: true, sounds: true)),
          containsPair('Baum', (speaks: true, sounds: false)),
          containsPair('Ball', (speaks: false, sounds: false)),
        ));
    // A name inside another word is not the name.
    expect(
        cast(meadowBrief(prompt: 'Hoppel spielt Fußball im Baumhaus.')),
        allOf(
          containsPair('Ball', (speaks: false, sounds: false)),
          containsPair('Baum', (speaks: false, sounds: false)),
        ));
    expect(
        cast(meadowBrief(prompt: null, ownLines: ['ball: Fang mich doch!']))[
            'Ball'],
        (speaks: true, sounds: false));
  });

  test('the cast sheet says it in words, and a thing with a line is a problem',
      () {
    // The wish names no thing (a thing the wish names may speak).
    final request = meadowRequest(brief: meadowBrief(prompt: 'Hoppel hüpft.'));
    final sheet =
        PlayPrompts(shippedCraftDeck, commissionOf(request, audience: 'child'))
            .castSheet;
    expect(sheet, contains('- Hoppel: Hase; speaks; small;'));
    expect(sheet, contains('- Ball: Ball; a thing: no lines; '));
    expect(sheet, contains('- Eule: Eule; a thing: no lines, makes a noise; '));
    expect(sheet, isNot(contains('silent')));
    expect(sheet, isNot(contains('can speak')));
  });

  test('the stager\'s sheet agrees: a thing the family gave a voice speaks',
      () {
    String sheet(StoryBrief brief) => meadowRequest(brief: brief).inputText;
    final plain = sheet(meadowBrief(prompt: 'Hoppel hüpft.'));
    expect(plain, contains('movable; silent;'));
    expect(plain, isNot(contains('movable; speaks;')));
    final voiced =
        sheet(meadowBrief(prompt: null, ownLines: ['Ball: Fang mich doch!']));
    expect(voiced, contains('movable; speaks;'));
  });
}
