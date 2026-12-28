// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import '../writing/writing_fixtures.dart';
import 'craft_deck_fixture.dart';
import 'old_story_modifiers.dart' as old;

/// The proof that moving the tones, genres and story ideas into the card file changes no
/// story (plan craft-cards, Decision 4): every card is the old Dart constant word for word,
/// and the writer's request for each of the 40 cards is byte-identical to before.
///
/// Two expected values, both made from the code before the move (7f9c6d31): the old constants
/// (`old_story_modifiers.dart`) and the SHA-256 of the whole request text per card, language
/// and a few combinations (`test/fixtures/stories/playwright/request_goldens.json`, written
/// once by the old `buildStoryRequest` over the meadow fixture). The hashes were written again
/// by plan writer-lights, whose new lights and times grew the request's effect menu (the cards
/// are still checked word for word by the first two tests): a plan that changes the request's
/// text on purpose writes them again with `KRITZEL_UPDATE_REQUEST_GOLDENS=1`.

const _goldens = 'test/fixtures/stories/playwright/request_goldens.json';

String _hash(String text) => sha256.convert(utf8.encode(text)).toString();

String _wish(String what, old.StoryModifier m) =>
    '$what: ${m.en}. ${m.instruction}\n';

void main() {
  final deck = shippedCraftDeck;

  test('every card is the old constant, word for word and in its order', () {
    for (final (kind, olds) in [
      (CardKinds.tone, old.storyTones),
      (CardKinds.genre, old.storyGenres),
      (CardKinds.idea, old.storySeeds),
    ]) {
      final cards = deck.ofKind(kind);
      expect(cards.map((c) => c.id), olds.map((m) => m.id), reason: kind);
      for (final (i, m) in olds.indexed) {
        final card = cards[i];
        expect(card.label('en'), m.en, reason: m.id);
        expect(card.label('de'), m.de, reason: m.id);
        expect(card.label('fr'), m.label('fr'), reason: m.id);
        expect(card.text, m.instruction, reason: m.id);
      }
    }
    // The other cards are the playwright's prompts (plan writer-pipeline).
    expect(deck.cards.where((c) => !CardKinds.prompt.contains(c.kind)),
        hasLength(deck.tones.length + deck.genres.length + deck.ideas.length));
    expect(deck.tones.length + deck.genres.length + deck.ideas.length, 40);
  });

  test('every tone has the old mood and the old start looks', () {
    expect(old.toneMoods.keys, deck.tones.map((t) => t.id));
    expect(old.toneLooks.keys, deck.tones.map((t) => t.id));
    for (final tone in deck.tones) {
      final looks = tone.looks!;
      final was = old.toneLooks[tone.id]!;
      expect(tone.mood, old.toneMoods[tone.id], reason: tone.id);
      expect(looks.mood, was.mood, reason: tone.id);
      expect(looks.weather, was.weather, reason: tone.id);
      expect(looks.time, was.time, reason: tone.id);
      expect(looks.note, was.note, reason: tone.id);
      expect(looks.variants, was.variants, reason: tone.id);
    }
    expect(moodLooks, old.moodLooks);
  });

  test('the request names each card as the old constants did', () {
    for (final language in ['de', 'en']) {
      for (final m in old.storyTones) {
        final request =
            meadowRequest(brief: meadowBrief(tone: m.id), language: language);
        final looks = old.toneLooks[m.id]!;
        expect(
            request.inputText,
            contains('${_wish('Tone (how the story feels)', m)}'
                'Mood: ${old.toneMoods[m.id]!.name}.\n'
                'Looks to start from (the tone\'s; change them per scene '
                'where the story asks): mood look ${looks.mood.id}; weather '
                '${looks.weather.id}; time ${looks.time.id}'
                '${looks.note == null ? '' : ' (${looks.note})'}; the look '
                'picks the variants '
                '${looks.variants.map((v) => v.id).join(', ')}.\n'),
            reason: m.id);
      }
      for (final m in old.storyGenres) {
        expect(
            meadowRequest(brief: meadowBrief(genre: m.id), language: language)
                .inputText,
            contains(_wish('Genre (what kind of story)', m)),
            reason: m.id);
      }
      for (final m in old.storySeeds) {
        expect(
            meadowRequest(
                    brief: meadowBrief(prompt: null, seed: m.id),
                    language: language)
                .inputText,
            contains(_wish('Story idea', m)),
            reason: m.id);
      }
    }
  });

  test('the whole request text is byte-identical to before, per card', () {
    final goldens = (jsonDecode(File(_goldens).readAsStringSync()) as Map)
        .cast<String, String>();
    final now = <String, String>{};
    String text(StoryBrief? brief, String language) =>
        _hash(meadowRequest(brief: brief, language: language).inputText);
    for (final language in ['de', 'en']) {
      for (final m in deck.tones) {
        now['tone/${m.id}/$language'] = text(meadowBrief(tone: m.id), language);
      }
      for (final m in deck.genres) {
        now['genre/${m.id}/$language'] =
            text(meadowBrief(genre: m.id), language);
      }
      for (final m in deck.ideas) {
        now['idea/${m.id}/$language'] =
            text(meadowBrief(prompt: null, seed: m.id), language);
      }
      for (final (i, t) in deck.tones.indexed) {
        final g = deck.genres[i % deck.genres.length];
        final s = deck.ideas[(i * 3) % deck.ideas.length];
        now['all/${t.id}+${g.id}+${s.id}/$language'] =
            text(meadowBrief(tone: t.id, genre: g.id, seed: s.id), language);
      }
      now['none/$language'] = text(null, language);
      now['unknown/$language'] = text(
          meadowBrief(tone: 'gone', genre: 'gone', seed: 'gone'), language);
    }
    // 40 cards and 8 combinations, a request without a card and one with unknown ids, in
    // two languages.
    if (Platform.environment['KRITZEL_UPDATE_REQUEST_GOLDENS'] == '1') {
      File(_goldens).writeAsStringSync(
          '${const JsonEncoder.withIndent('  ').convert(now)}\n');
      return;
    }
    expect(goldens, hasLength(100));
    expect(now.keys, unorderedEquals(goldens.keys));
    for (final MapEntry(:key, :value) in goldens.entries) {
      expect(now[key], value, reason: key);
    }
    // The hashes tell the cards apart: a request with a card differs from one without.
    expect(goldens.values.toSet(), hasLength(98));
  });
}
