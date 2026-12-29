// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/playwright/data/prompts/play_prompts.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart'
    show CastPart, Play, PlayLine, playProblems;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../playwright/craft_deck_fixture.dart' show shippedCraftDeck;
import 'writing_fixtures.dart';

// Who may be given lines (ADR-0015, the reversal of 2026-12-29; the owner: "by default all is
// possible so that the writer can build the best possible story"): every figure, a thing and
// the scenery too. The sheets say what a figure is and whether it is marked as making a noise;
// they call no figure silent, and no check turns a speaking thing down.
void main() {
  StoryRequest requestOf(StoryBrief brief,
          {Map<FigureRef, FigureFacts>? facts}) =>
      switch (buildStoryRequest(brief,
          deck: shippedCraftDeck,
          language: 'de',
          stageSets: [meadowSet()],
          facts: facts ?? meadowFacts)) {
        StoryRequestReady(:final request) => request,
        StoryRequestTooMuch() => throw StateError('too much'),
      };

  Map<String, ({CastPart part, bool sounds})> cast(StoryBrief brief,
          {Map<FigureRef, FigureFacts>? facts}) =>
      {
        for (final f
            in commissionOf(requestOf(brief, facts: facts), audience: 'child')
                .figures)
          f.name: (part: f.part, sounds: f.makesSounds),
      };

  test('a figure\'s part is what it is; the noise mark is its own', () {
    final figures = cast(meadowBrief(prompt: null));
    expect(figures['Hoppel'], (part: CastPart.character, sounds: true));
    expect(figures['Mimi']!.part, CastPart.character);
    expect(figures['Ball'], (part: CastPart.thing, sounds: false));
    expect(figures['Baum'], (part: CastPart.scenery, sounds: false));
    expect(figures['Eule'], (part: CastPart.scenery, sounds: true));
  });

  test('the wish and the own lines change no part', () {
    expect(
        cast(meadowBrief(
            prompt: 'Die Eule erzählt dem Baum ein Geheimnis.',
            ownLines: ['Ball: Fang mich doch!'])),
        allOf(
          containsPair('Eule', (part: CastPart.scenery, sounds: true)),
          containsPair('Baum', (part: CastPart.scenery, sounds: false)),
          containsPair('Ball', (part: CastPart.thing, sounds: false)),
        ));
  });

  test('the cast sheet names the part and forbids nobody to speak', () {
    final request = meadowRequest(brief: meadowBrief(prompt: 'Hoppel hüpft.'));
    final prompts =
        PlayPrompts(shippedCraftDeck, commissionOf(request, audience: 'child'));
    final sheet = prompts.castSheet;
    expect(sheet, contains('- Hoppel: Hase; character, makes a noise; small;'));
    expect(sheet, contains('- Ball: Ball; thing; '));
    expect(sheet, contains('- Baum: Baum; scenery; '));
    expect(sheet, contains('- Eule: Eule; scenery, makes a noise; '));
    for (final ban in ['no lines', 'silent', 'can speak', 'never speak']) {
      expect(sheet, isNot(contains(ban)), reason: ban);
      expect(prompts.playStep, isNot(contains(ban)), reason: ban);
    }
    expect(
        prompts.playStep,
        contains('A thing or scenery may speak if the story needs its '
            'voice; its noise is never a line.'));
  });

  test('a play in which the tree and the ball speak has no problem', () {
    final request = meadowRequest(brief: meadowBrief(prompt: 'Hoppel hüpft.'));
    final commission = commissionOf(request, audience: 'child');
    final play = Play('Die Wiese', [
      [
        const PlayLine(null, 'Es war Sommer.'),
        const PlayLine('Baum', 'Ich stehe hier seit hundert Jahren.'),
        const PlayLine('Ball', 'Und ich rolle seit gestern.'),
        const PlayLine('Hoppel', 'Ihr könnt reden?'),
      ]
    ]);
    expect(
        playProblems(play, commission)
            .where((p) => !p.contains('spoken words')),
        isEmpty);
  });

  test('the stager\'s sheet calls no figure silent', () {
    final sheet = requestOf(
            meadowBrief(prompt: null, ownLines: ['Ball: Fang mich doch!']))
        .inputText;
    expect(sheet, contains('movable; '));
    expect(sheet, contains('actor, makes a noise'));
    expect(sheet, isNot(contains('silent')));
    expect(sheet, isNot(contains('speaks;')));
    expect(sheet, isNot(contains('never move or speak')));
  });
}
