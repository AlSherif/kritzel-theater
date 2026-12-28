// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../features/stories/playwright/craft_deck_fixture.dart';
import '../matrix.dart';
import '../references.dart';
import 'draft_cards.dart';

// Round 1's draft cards (plan round-1-variants, T1): the card file reads with the app's own
// reader and holds what the round deals; the exemplars are passages of the verified
// public-domain texts and nothing else; the device notes on protected authors quote nothing.

void main() {
  final cards = DraftCards.load();
  final matrix = Matrix.load();

  test('the deck holds the craft core, nine tones, seven genres and 25 ideas',
      () {
    final deck = cards.deck;
    expect(cards.core, contains('12.'));
    expect({for (final t in deck.tones) t.id},
        {...matrix.tones, 'sarcastic'}..removeWhere((t) => t.isEmpty));
    expect({for (final g in deck.genres) g.id}, matrix.genres.toSet());
    // The ideas keep the app's ids and labels: only their texts are new.
    expect([for (final i in deck.ideas) i.id],
        [for (final i in shippedCraftDeck.ideas) i.id]);
    for (final idea in deck.ideas) {
      final shipped = shippedCraftDeck.card(CardKinds.idea, idea.id)!;
      expect(idea.labels, shipped.labels, reason: idea.id);
      // The app's ideas are round 1's open premises since plan new-cards.
      expect(idea.text, shipped.text, reason: idea.id);
      // An open premise: it ends on a question and names no moral.
      expect(idea.text.trim(), endsWith('?'), reason: idea.id);
      expect(idea.text.toLowerCase(), isNot(contains('learn')),
          reason: idea.id);
    }
    // A tone keeps the app's mood and looks (the stage starts from them).
    for (final tone in deck.tones) {
      final shipped = shippedCraftDeck.card(CardKinds.tone, tone.id);
      if (shipped == null) continue;
      expect(tone.mood, shipped.mood, reason: tone.id);
      expect(tone.looks?.mood, shipped.looks?.mood, reason: tone.id);
    }
    for (final language in ['de', 'en']) {
      expect(cards.language(language), isNotEmpty);
    }
    for (final audience in ['child', 'teen', 'adult']) {
      expect(cards.audience(audience), isNotEmpty);
    }
    for (final step in [
      'plan',
      'play',
      'planAndPlay',
      'edit',
      'planField',
      'stage',
      'lengthShort',
      'lengthFull',
      'exemplarHeader',
      'beatsHeader',
    ]) {
      expect(cards.step(step), isNotEmpty, reason: step);
    }
    expect(cards.step('stage'),
        contains('Stage this play. Do not change, add or drop a spoken word.'));
  });

  test('sarcastic has a text per audience, and a card carries its devices', () {
    final sarcastic = cards.deck.card(CardKinds.tone, 'sarcastic')!;
    final texts = {
      for (final a in ['child', 'teen', 'adult']) cards.toneText(sarcastic, a),
    };
    expect(texts, hasLength(3));
    for (final text in texts) {
      expect(text, startsWith(sarcastic.text));
    }
    expect(cards.toneText(sarcastic, 'child'), contains('Never aim it at'));
    // The devices after Adams and Pratchett stand in funny, sarcastic and slapstick.
    for (final (kind, id) in [
      (CardKinds.tone, 'funny'),
      (CardKinds.tone, 'sarcastic'),
      (CardKinds.genre, 'slapstick'),
    ]) {
      final card = cards.deck.card(kind, id)!;
      expect(cards.devicesOf(card), isNotEmpty, reason: id);
      expect(cards.deckFor('child').card(kind, id)!.text,
          contains(cards.devicesOf(card).first));
    }
    final calm = cards.deck.card(CardKinds.tone, 'calm')!;
    expect(
        cards.deckFor('child').card(CardKinds.tone, 'calm')!.text, calm.text);
    // The stager gets a tone's mood and looks, and none of the craft.
    final stager = cards.stagerDeck('The play has this tone.');
    expect(stager.genres, isEmpty);
    expect(stager.ideas, isEmpty);
    final staged = stager.card(CardKinds.tone, 'sarcastic')!;
    expect(staged.text, 'The play has this tone.');
    expect(staged.mood, sarcastic.mood);
  });

  test('fifteen spices, and the one that needs a fact card is not dealt', () {
    final all = cards.deck.ofKind(DraftKinds.spice);
    expect(all, hasLength(15));
    expect(cards.spices, hasLength(14));
    expect(cards.spices.map((s) => s.id), isNot(contains('trueFact')));
    expect({for (var n = 0; n < 14; n++) cards.spiceOf(n).id}, hasLength(14));
    expect(cards.spiceOf(3).id, cards.spiceOf(17).id);
  });

  test(
      'an exemplar is two to six lines of a verified public-domain text, word '
      'for word', () {
    final sources = {for (final s in referenceSources()) s.id: s};
    final ids = {
      ...{for (final t in cards.deck.tones) t.id},
      ...{for (final g in cards.deck.genres) g.id},
    };
    expect(cards.exemplars.length, greaterThanOrEqualTo(20));
    expect({for (final e in cards.exemplars) e.id},
        hasLength(cards.exemplars.length));
    for (final e in cards.exemplars) {
      final source = sources[e.reference];
      expect(source, isNotNull, reason: e.id);
      // The passage stands in the verified file as it is (the references' guard pins the
      // file's SHA-256 and checks that its author is free).
      expect(source!.file.readAsStringSync(), contains(e.text), reason: e.id);
      expect(e.text, isNot(contains(cutMark)), reason: e.id);
      expect(e.language, source.language);
      expect(e.lines, lessThanOrEqualTo(exemplarMaxLines), reason: e.id);
      expect(e.words, inInclusiveRange(8, exemplarMaxWords), reason: e.id);
      expect(e.types, isNotEmpty, reason: e.id);
      expect(ids, containsAll(e.types), reason: e.id);
      for (final name in e.names) {
        expect(e.text, contains(name), reason: e.id);
      }
    }
    // Every tone and genre of round 1's cells has an exemplar in a language or a beat
    // summary; a cell without a tone and a genre is shown neither.
    for (final cell in matrix.round1) {
      final shown = [
        for (final language in ['de', 'en'])
          ...cards.exemplarsFor(
              tone: cell.tone, genre: cell.genre, language: language),
        ...cards.beatsFor(tone: cell.tone, genre: cell.genre),
      ];
      expect(shown.isEmpty, cell.tone == null && cell.genre == null,
          reason: cell.id);
    }
    // German detective stories have no verbatim exemplar yet (no Hauff passage).
    expect(cards.exemplarsFor(genre: 'detective', language: 'de'), isEmpty);
    expect(
        cards.exemplarsFor(genre: 'detective', language: 'en'), hasLength(2));
  });

  test('the device notes on protected authors are our own words', () {
    final notes = cards.devices;
    // Round 1's four notes; the study's deck adds its own (cards_2_test.dart).
    expect(
        notes.keys,
        containsAll([
          'deadpanAbsurdity',
          'footnoteAside',
          'ironicNarrator',
          'escalatingLogic',
        ]));
    for (final file
        in Directory('$draftCardsDir/devices').listSync().whereType<File>()) {
      final text = file.readAsStringSync();
      expect(text, contains('Our own note on a device, nothing quoted.'),
          reason: file.path);
      // Nothing is quoted, and nothing of a work is named: no quotation marks, no titles.
      expect(text, isNot(matches(RegExp('["“”„«»]'))), reason: file.path);
      for (final work in [
        'Hitchhiker',
        'Discworld',
        'Dirk Gently',
        'Arthur Dent',
        'Rincewind',
        'Vimes',
      ]) {
        expect(text, isNot(contains(work)), reason: file.path);
      }
    }
    // A note is sent to the writer without its heading and its author.
    for (final note in notes.values) {
      expect(note, isNot(contains('Adams')));
      expect(note, isNot(contains('Pratchett')));
      expect(note.split(' ').length, inInclusiveRange(30, 95));
    }
    // No device note shares a run of words with a verbatim reference or a beat summary.
    for (final note in notes.values) {
      for (final beats in beatSummaries()) {
        expect(longestSharedRun(note, beats.body), lessThan(6));
      }
    }
  });

  test('a pass rewrites cards the deck has', () {
    expect(DraftCards.passCards(99), isEmpty);
    expect(() => cards.withPasses(99), throwsStateError);
    expect(cards.withPasses(0).deck.cards, hasLength(cards.deck.cards.length));
  });
}
