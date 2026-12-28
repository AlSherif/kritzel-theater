// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/playwright/data/bundled_craft_deck.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show StepIds;
import 'package:kritzel_theater/features/stories/stories.dart';

import 'craft_deck_fixture.dart';

/// The shipped craft cards (plan craft-cards; since plan new-cards the deck the craft study
/// wrote and round 1b of the story-quality evaluation kept): 9 tones as voices, 8 genres as
/// forms and 25 story ideas as open premises in their order, each with an id, both labels and
/// a text, each tone with its mood and start looks; four audience cards; the device notes.
void main() {
  final deck = shippedCraftDeck;

  /// The deck the evaluation measured (`cards-2.json`; a card's JSON by `kind/id`).
  final measured = {
    for (final card in (jsonDecode(
        File('test/eval/story_quality/cards/cards-2.json')
            .readAsStringSync()) as Map<String, Object?>)['cards']! as List)
      '${(card as Map)['kind']}/${card['id']}': card.cast<String, Object?>(),
  };

  test(
      'the deck holds 9 tones, 8 genres and 25 story ideas, and nothing it '
      'doesn\'t know', () {
    expect(deck.version, 3);
    expect(deck.notes, isEmpty);
    expect(deck.cards.where((c) => CardKinds.known.contains(c.kind)),
        hasLength(42));
    expect(deck.tones.map((m) => m.id), [
      'funny',
      'exciting',
      'calm',
      'spooky',
      'sadHopeful',
      'serious',
      'dreamy',
      'unbearablyBoring',
      'sarcastic',
    ]);
    expect(deck.genres.map((m) => m.id), [
      'fairyTale',
      'rhyme',
      'slapstick',
      'detective',
      'fable',
      'musical',
      'ballad',
      'narrated',
    ]);
    expect(deck.ideas, hasLength(25));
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
        expect(m.text, matches(RegExp(r'[.?]$')), reason: m.id);
        expect(m.extras, isEmpty, reason: m.id);
      }
    }
  });

  test('the deck that ships is the one the evaluation measured (Decision 1)',
      () {
    // Every dealt card, the core, the audience and language cards, the plan step and the
    // lengths are the study's deck, key for key; the play, plan-and-play and edit steps are
    // plan writer-pipeline's (the play step names each scene's time and weather).
    final own = {'step/play', 'step/edit'};
    final shipped = {
      for (final card in (jsonDecode(File(craftDeckAsset).readAsStringSync())
          as Map<String, Object?>)['cards']! as List)
        '${(card as Map)['kind']}/${card['id']}': card.cast<String, Object?>(),
    };
    for (final MapEntry(:key, :value) in shipped.entries) {
      if (own.contains(key)) continue;
      expect(value, measured[key], reason: key);
    }
    // What the study's deck has and the app doesn't ship: the rig's own steps.
    expect(measured.keys.toSet().difference(shipped.keys.toSet()),
        {'step/planField', 'step/stage'});
    expect(deck.step(StepIds.play), contains('time of day and the weather'));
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

  test(
      '"Sarcastic" is cheerful and starts from the looks of "Funny", the flat '
      'variants on call (Decision 4)', () {
    final sarcastic = deck.card(CardKinds.tone, 'sarcastic')!;
    final funny = deck.card(CardKinds.tone, 'funny')!;
    expect(sarcastic.labels, {'en': 'Sarcastic', 'de': 'Sarkastisch'});
    expect(sarcastic.mood, StoryMood.cheerful);
    expect(sarcastic.looks!.mood, funny.looks!.mood);
    expect(sarcastic.looks!.weather, funny.looks!.weather);
    expect(sarcastic.looks!.time, funny.looks!.time);
    expect(sarcastic.looks!.variants, funny.looks!.variants);
    expect(sarcastic.looks!.note, contains('clouds.plainGrey'));
    // A text for each of the four audiences, and a common one.
    expect(sarcastic.text, startsWith('Tell it with irony.'));
    expect(sarcastic.textByAudience.keys, ['child', 'teen', 'adult']);
    expect(sarcastic.insteadFor.keys, ['little']);
  });

  test(
      'the cards that could frighten or puzzle the little ones say how they '
      'are told to them (Decision 14)', () {
    for (final (kind, id) in [
      (CardKinds.tone, 'spooky'),
      (CardKinds.tone, 'serious'),
      (CardKinds.tone, 'sadHopeful'),
      (CardKinds.tone, 'calm'),
      (CardKinds.genre, 'detective'),
      (CardKinds.genre, 'ballad'),
      (CardKinds.genre, 'narrated'),
    ]) {
      final card = deck.card(kind, id)!;
      expect(card.textByAudience['little'], startsWith('For the very young'),
          reason: id);
      expect(deck.textFor(card, 'little'), contains('For the very young'),
          reason: id);
      expect(deck.textFor(card, 'child'), isNot(contains('For the very young')),
          reason: id);
    }
    // No card says anything to an audience this version doesn't know.
    for (final card in deck.cards) {
      expect(
          {...card.textByAudience.keys, ...card.insteadFor.keys}
              .difference({'little', 'child', 'teen', 'adult'}),
          isEmpty,
          reason: card.id);
    }
  });

  test('the narrated play is a genre like every other (Decision 15)', () {
    final narrated = deck.card(CardKinds.genre, 'narrated')!;
    expect(narrated.labels, {'en': 'Narrated play', 'de': 'Erzähltheater'});
    expect(narrated.text, contains('the figures act without words'));
    expect(
        deck.core,
        contains(
            'the narrator never tells it alone, except in a narrated play'));
  });

  test(
      'four audience cards; the core keeps twelve rules and the conflict order',
      () {
    expect(deck.ofKind(CardKinds.audience).map((c) => c.id),
        ['little', 'child', 'teen', 'adult']);
    expect(deck.audienceText('child'), startsWith('The audience: a child and'));
    for (var n = 1; n <= 12; n++) {
      expect(deck.core, contains('\n$n. '));
    }
    expect(deck.core, isNot(contains('\n13. ')));
    expect(deck.core, contains('the earlier wins: audience'));
    for (final label in ['STAKES:', 'QUESTION:', 'PLANT:', 'CHANGE:']) {
      expect(deck.step(StepIds.plan), contains(label));
    }
  });

  test('no idea names its twist or its moral: each is an open question', () {
    for (final idea in deck.ideas) {
      expect(idea.text.trim(), endsWith('?'), reason: idea.id);
      for (final word in ['twist', 'moral', 'learn', 'turns out', 'lesson']) {
        expect(idea.text.toLowerCase(), isNot(contains(word)), reason: idea.id);
      }
    }
    expect(deck.card(CardKinds.idea, 'bigShow')!.label('de'),
        'Die große Vorstellung');
    expect(deck.card(CardKinds.idea, 'whoIsWho'), isNull,
        reason: 'measured, not taken');
  });

  test(
      'every device note a card names ships, is the evaluation\'s file byte '
      'for byte and reaches the writer without its author', () {
    expect(deck.deviceIds, hasLength(9));
    expect(deck.deviceNotes.keys, unorderedEquals(deck.deviceIds));
    final shipped = Directory(deviceNotesFolder)
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toList();
    // No note ships that no card names.
    expect(
        shipped, unorderedEquals([for (final id in deck.deviceIds) '$id.md']));
    for (final id in deck.deviceIds) {
      final file = File(deviceNoteAsset(id)).readAsStringSync();
      // The guard on the notes' wording (ours, nothing quoted) reads the evaluation's files
      // (`test/eval/story_quality/cards/cards_2_test.dart`): the shipped ones are the same.
      expect(
          file,
          File('test/eval/story_quality/cards/devices/$id.md')
              .readAsStringSync(),
          reason: id);
      expect(file, contains('Our own note on a device, nothing quoted.'),
          reason: id);
      final note = deck.deviceNotes[id]!;
      expect(note, deviceNoteOf(file));
      expect(note, isNot(contains('After:')), reason: id);
      for (final name in [
        'Adams',
        'Pratchett',
        'Doyle',
        'Saki',
        'Milne',
        'Nesbit',
        'Tucholsky',
      ]) {
        expect(note, isNot(contains(name)), reason: '$id: $name');
      }
    }
    for (final card in deck.cards) {
      expect(card.devices.length, lessThanOrEqualTo(3), reason: card.id);
    }
    expect(deviceNoteOf('# A note\n\nNo mark here.'), isNull);
    expect(deviceNoteOf('Device:   '), isNull);
  });

  test('the loader reads the notes the cards name and reports a missing one',
      () async {
    final plain = decodeDeckFile();
    final loaded = await withDeviceNotesFrom(
        plain, (id) async => File(deviceNoteAsset(id)).readAsStringSync());
    expect(loaded.notes, isEmpty);
    expect(loaded.deviceNotes, deck.deviceNotes);
    final holey = await withDeviceNotesFrom(
        plain,
        (id) async => id == 'missingClue'
            ? throw const FileSystemException('gone')
            : File(deviceNoteAsset(id)).readAsStringSync());
    expect(
        holey.notes.single, contains('device note "missingClue" is missing'));
    final detective = holey.card(CardKinds.genre, 'detective')!;
    expect(holey.textFor(detective, 'child'), detective.text);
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
    expect(() => deck.tones.first.devices.clear(), throwsUnsupportedError);
    expect(
        () => deck.tones.last.textByAudience.clear(), throwsUnsupportedError);
    expect(() => deck.tones.last.insteadFor.clear(), throwsUnsupportedError);
    expect(() => deck.deviceNotes.clear(), throwsUnsupportedError);
  });
}
