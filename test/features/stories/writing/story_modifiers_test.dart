// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

void main() {
  test('the list holds 8 tones, 7 genres and 21 story seeds (Decision 16)', () {
    expect(storyTones.map((m) => m.id), [
      'funny',
      'exciting',
      'calm',
      'spooky',
      'sadHopeful',
      'serious',
      'dreamy',
      'unbearablyBoring',
    ]);
    expect(storyGenres.map((m) => m.id), [
      'fairyTale',
      'rhyme',
      'slapstick',
      'detective',
      'fable',
      'musical',
      'ballad',
    ]);
    expect(storySeeds, hasLength(21));
    expect(
        storySeeds.map((m) => m.id),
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
  });

  test('every modifier has an id, both labels and an instruction', () {
    for (final kind in ModifierKind.values) {
      final ids = <String>{};
      for (final m in modifiersOf(kind)) {
        expect(m.kind, kind);
        expect(m.id, matches(RegExp(r'^[a-z][A-Za-z]+$')));
        expect(ids.add(m.id), isTrue, reason: 'duplicate ${m.id}');
        expect(m.en.trim(), isNotEmpty, reason: m.id);
        expect(m.de.trim(), isNotEmpty, reason: m.id);
        expect(m.instruction.length, greaterThan(40), reason: m.id);
        expect(m.instruction, endsWith('.'), reason: m.id);
        expect(m.label('de'), m.de);
        expect(m.label('en'), m.en);
      }
    }
  });

  test('every tone has a story mood, by the spike\'s table', () {
    for (final tone in storyTones) {
      expect(moodOfTone(tone.id), isNotNull, reason: tone.id);
    }
    expect(toneMoods.keys.toSet(), storyTones.map((t) => t.id).toSet());
    expect(moodOfTone('funny'), StoryMood.cheerful);
    expect(moodOfTone('exciting'), StoryMood.exciting);
    expect(moodOfTone('spooky'), StoryMood.spookyButKind);
    expect(moodOfTone('dreamy'), StoryMood.calm);
    expect(moodOfTone('unbearablyBoring'), StoryMood.calm);
    expect(moodOfTone(null), isNull);
    expect(moodOfTone('gone'), isNull);
  });

  test('an id this version doesn\'t know is no modifier', () {
    expect(modifierOf(ModifierKind.seed, 'rescue')?.en, 'Rescue');
    expect(modifierOf(ModifierKind.seed, 'gone'), isNull);
    expect(modifierOf(ModifierKind.tone, null), isNull);
  });

  test('the ballad is a rhyming heroic tale', () {
    final ballad = modifierOf(ModifierKind.genre, 'ballad')!;
    expect(ballad.instruction, contains('rhyming heroic tale'));
    expect(ballad.de, 'Ballade');
  });
}
