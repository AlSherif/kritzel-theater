// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';

import '../references.dart';
import 'draft_cards.dart';

// The study's deck (plan new-cards, T1): round 1's deck with pass 1, rewritten where the craft
// study gives a reason. It reads with the app's reader, keeps every id a brief may store, has
// four audiences and no spice, stays within the size marks, and its device notes are our own
// words.

void main() {
  final study = DraftCards.study();
  final round1 = DraftCards.load().withPasses(1);

  test('every tone, genre and idea of round 1 is still there, by id and label',
      () {
    for (final kind in [CardKinds.tone, CardKinds.genre, CardKinds.idea]) {
      // Every id of round 1 is still there, in its order; the one new card is the genre
      // `narrated` (the owner, 2026-12-27; plan new-cards, Decision 15).
      expect([
        for (final c in study.deck.ofKind(kind))
          if (c.id != 'narrated') c.id
      ], [
        for (final c in round1.deck.ofKind(kind)) c.id
      ], reason: kind);
      for (final card in study.deck.ofKind(kind)) {
        if (card.id == 'narrated') continue;
        final before = round1.deck.card(kind, card.id)!;
        expect(card.labels, before.labels, reason: card.id);
        expect(card.mood, before.mood, reason: card.id);
        expect(card.looks?.mood, before.looks?.mood, reason: card.id);
      }
    }
    // The ideas are round 1's open premises, unchanged: a question, no moral, no named twist.
    for (final idea in study.deck.ideas) {
      expect(idea.text, round1.deck.card(CardKinds.idea, idea.id)!.text);
      expect(idea.text.trim(), endsWith('?'), reason: idea.id);
      for (final word in ['learn', 'moral', 'twist', 'turns out']) {
        expect(idea.text.toLowerCase(), isNot(contains(word)), reason: idea.id);
      }
    }
    expect(study.deck.tones, hasLength(9));
    expect(study.deck.genres, hasLength(8));
    expect(study.deck.ideas, hasLength(25));
  });

  test('the narrated play: the narrator tells, the figures act without words',
      () {
    final narrated = study.deck.card(CardKinds.genre, 'narrated')!;
    expect(narrated.labels, {'en': 'Narrated play', 'de': 'Erzähltheater'});
    expect(narrated.text, contains('the figures act without words'));
    // The craft core still holds: a want, a trouble and a planted turn, shown.
    expect(narrated.text, contains('its planted turn'));
    expect(narrated.text, contains('one step behind the stage'));
    expect(narrated.text, contains('no sentence and no word to say'));
    expect(narrated.text, contains('never explains a rule'));
    expect(study.deckFor('little').card(CardKinds.genre, 'narrated')!.text,
        contains('For the very young'));
    // The core's rule against a narrator who tells it alone excepts this form, and only it.
    expect(
        study.core,
        contains(
            'the narrator never tells it alone, except in a narrated play'));
    expect(round1.deck.card(CardKinds.genre, 'narrated'), isNull);
    expect(study.core.length - round1.core.length, lessThanOrEqualTo(500));
  });

  test('no spice, no exemplar, no edit step', () {
    expect(study.deck.ofKind(DraftKinds.spice), isEmpty);
    for (final step in ['edit', 'exemplarHeader', 'beatsHeader']) {
      expect(study.deck.card(DraftKinds.step, step), isNull, reason: step);
    }
    for (final step in [
      'plan',
      'play',
      'planAndPlay',
      'stage',
      'lengthShort',
      'lengthFull',
      'lengthLittle',
    ]) {
      expect(study.step(step), isNotEmpty, reason: step);
    }
    // The steps the check does not touch are round 1's, word for word.
    for (final step in ['play', 'planAndPlay', 'stage', 'lengthShort']) {
      expect(study.step(step), round1.step(step), reason: step);
    }
  });

  test('the core keeps twelve rules and the size marks hold', () {
    for (var n = 1; n <= 12; n++) {
      expect(study.core, contains('\n$n. '));
    }
    expect(study.core, isNot(contains('\n13. ')));
    expect(study.core.length - round1.core.length, inInclusiveRange(1, 500));
    expect(study.step('plan').length - round1.step('plan').length,
        inInclusiveRange(1, 400));
    for (final label in ['STAKES:', 'QUESTION:', 'PLANT:', 'CHANGE:']) {
      expect(study.step('plan'), contains(label));
    }
    // The conflict order is a line of the core.
    expect(study.core, contains('the earlier wins: audience'));
  });

  test('four audiences, and the little one plays shorter', () {
    for (final audience in ['little', 'child', 'teen', 'adult']) {
      expect(study.deck.card(DraftKinds.audience, audience), isNotNull,
          reason: audience);
    }
    expect(study.audience('little'), contains('a very young child on a lap'));
    // Reworked after the deck check: the trouble comes right, the words are a
    // three-year-old's, and a picture with many figures still plays two or three.
    expect(
        study.audience('little'), contains('it has come right on the stage'));
    expect(study.audience('little'), contains("the narrator's too"));
    expect(study.audience('little'), contains('Two or three figures play'));
    expect(study.audience('child'), startsWith('The audience: a child and'));
    expect(study.audience('child'), isNot(contains('young')));
    expect(study.length('little'), contains('60 to 110 spoken words'));
    expect(study.length('child'), study.step('lengthShort'));
    expect(study.length('adult', full: true), study.step('lengthFull'));
    // Round 1's deck has no little card and no little length: its child card, the short length.
    expect(round1.audience('little'), round1.audience('child'));
    expect(round1.length('little'), round1.step('lengthShort'));
  });

  test('sarcastic has a text per audience; five more cards have a little text',
      () {
    final sarcastic = study.deck.card(CardKinds.tone, 'sarcastic')!;
    final texts = {
      for (final a in ['little', 'child', 'teen', 'adult'])
        study.toneText(sarcastic, a),
    };
    expect(texts, hasLength(4));
    for (final a in ['child', 'teen', 'adult']) {
      expect(study.toneText(sarcastic, a), startsWith(sarcastic.text));
    }
    // The little ones' text stands in place of the common one (Decision 16): their preamble
    // says "No irony", so that writer reads neither "Tell it with irony" nor the device notes.
    final little = study.textFor(sarcastic, 'little');
    expect(little, contains('there is no irony in the words'));
    expect(little, contains('the child can shout it'));
    expect(little, isNot(contains('Tell it with irony')));
    expect(little, isNot(contains('Devices that fit')));
    expect(study.textFor(sarcastic, 'child'), contains('Devices that fit'));
    // An audience nobody knows gets the common text.
    expect(study.toneText(sarcastic, 'elders'), sarcastic.text);
    for (final (kind, id) in [
      (CardKinds.tone, 'spooky'),
      (CardKinds.tone, 'serious'),
      (CardKinds.tone, 'sadHopeful'),
      (CardKinds.genre, 'detective'),
      (CardKinds.genre, 'ballad'),
    ]) {
      final card = study.deck.card(kind, id)!;
      final little = study.deckFor('little').card(kind, id)!.text;
      expect(little, contains('For the very young'), reason: id);
      expect(study.deckFor('child').card(kind, id)!.text,
          isNot(contains('For the very young')),
          reason: id);
      expect(little, startsWith(card.text), reason: id);
    }
  });

  test('the largest deal leaves the play step room under the gateway\'s limit',
      () {
    int longest(Iterable<String> texts) =>
        texts.fold(0, (a, t) => t.length > a ? t.length : a);
    var worst = 0;
    for (final audience in ['little', 'child', 'teen', 'adult']) {
      final deck = study.deckFor(audience);
      final size = study.core.length +
          study.audience(audience).length +
          study.step('play').length +
          // The length the play step shows this audience (the little ones have their own).
          study.length(audience, full: true).length +
          longest(deck.tones.map((c) => c.text)) +
          longest(deck.genres.map((c) => c.text)) +
          longest(deck.ideas.map((c) => c.text)) +
          longest(['de', 'en'].map(study.language));
      if (size > worst) worst = size;
    }
    // The play step's cards for the largest deal (each card with its device notes and its
    // text for the audience), without the preamble and the figures: the app's play step must
    // stay under 9,000 characters with them (plan new-cards, acceptance; built there in T6).
    expect(worst, lessThan(7500), reason: "$worst");
  });

  test('a card names only device notes that exist, at most three', () {
    for (final card in study.deck.cards) {
      final ids = [...card.extras['devices'] as List? ?? const []];
      expect(ids.length, lessThanOrEqualTo(3), reason: card.id);
      for (final id in ids) {
        expect(study.devices, contains(id), reason: '${card.id}: $id');
      }
      expect(study.devicesOf(card), hasLength(ids.length), reason: card.id);
    }
    expect(
        study.devicesOf(study.deck.card(CardKinds.genre, 'detective')!).single,
        contains('a thing that did not happen'));
  });

  test('a device note is ours: it says after whom, quotes nothing', () {
    // The best-known phrases of the authors a note is written after: a run of five shared
    // words fails.
    const known = [
      'the curious incident of the dog in the night-time',
      'the dog did nothing in the night-time that was the curious incident',
      'romance at short notice was her speciality',
      'nobody could call me a fussy man',
      'I do like a little bit of butter to my bread',
      'wo kommen die Löcher im Käse her',
      'the ships hung in the sky in much the same way that bricks don\'t',
      'so long and thanks for all the fish',
      'million-to-one chances crop up nine times out of ten',
      'there was once a prince who wanted to marry a princess',
    ];
    final verbatim = [for (final s in referenceSources()) s.verbatim];
    for (final file in Directory('$draftCardsDir/devices')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.md'))) {
      final text = file.readAsStringSync();
      final reason = file.path;
      expect(text, contains('Our own note on a device, nothing quoted.'),
          reason: reason);
      expect(text, matches(RegExp(r'- After: .+\(.*died \d{4}; ')),
          reason: reason);
      expect(text, matches(RegExp(r'; (protected[^)]*|free in the EU)\)')),
          reason: reason);
      expect(text, isNot(matches(RegExp('["“”„«»]'))), reason: reason);
      final note = text.substring(text.indexOf('Device:'));
      for (final phrase in known) {
        expect(longestSharedRun(note, phrase), lessThan(5), reason: reason);
      }
      for (final whole in verbatim) {
        expect(longestSharedRun(note, whole), lessThan(5), reason: reason);
      }
      for (final beats in beatSummaries()) {
        expect(longestSharedRun(note, beats.body), lessThan(6), reason: reason);
      }
    }
    // A note reaches the writer without its heading and its author.
    for (final note in study.devices.values) {
      for (final name in [
        'Adams',
        'Pratchett',
        'Doyle',
        'Saki',
        'Milne',
        'Nesbit',
        'Tucholsky',
      ]) {
        expect(note, isNot(contains(name)));
      }
      expect(note.split(' ').length, inInclusiveRange(30, 95));
    }
  });

  test('no card softens what the audience\'s limits already say', () {
    for (final card in study.deck.cards) {
      final text = card.text.toLowerCase();
      for (final softener in [
        'gentle and',
        'keep it safe',
        'nothing scary',
        'child-friendly',
        'age-appropriate',
        'wholesome',
      ]) {
        expect(text, isNot(contains(softener)), reason: card.id);
      }
    }
  });
}
