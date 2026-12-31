// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags;
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show screenRefOf;
import 'package:kritzel_theater/features/stories/stories.dart';

import '../writing/writing_fixtures.dart';
import 'craft_deck_fixture.dart';
import 'old_story_modifiers.dart' as old;

/// The shipped cards against the deck of plan craft-cards (the old Dart constants,
/// `old_story_modifiers.dart`, made from the code before the cards became data, 7f9c6d31):
/// every tone, genre and idea of it is still there by id, label, mood and start looks, in its
/// order, so a brief that stores an old id still works and the chips stand where they stood;
/// the texts are the study's since plan new-cards (voices, forms and open premises). And the
/// SHA-256 of the single-call writer's whole request text per card, language and a few
/// combinations (`test/fixtures/stories/playwright/request_goldens.json`, over the meadow
/// fixture): a plan that changes the request's text on purpose writes them again with
/// `KRITZEL_UPDATE_REQUEST_GOLDENS=1` (plan writer-lights for the effect menu, plan new-cards
/// for the cards' texts).

const _goldens = 'test/fixtures/stories/playwright/request_goldens.json';

String _hash(String text) => sha256.convert(utf8.encode(text)).toString();

void main() {
  final deck = shippedCraftDeck;

  test(
      'every card of plan craft-cards\' deck is still there by id and label, '
      'in its order; the new ones come last', () {
    for (final (kind, olds, added) in [
      (CardKinds.tone, old.storyTones, ['sarcastic']),
      (CardKinds.genre, old.storyGenres, ['narrated']),
      (CardKinds.idea, old.storySeeds, <String>[]),
    ]) {
      final cards = deck.ofKind(kind);
      expect(cards.map((c) => c.id), [...olds.map((m) => m.id), ...added],
          reason: kind);
      for (final (i, m) in olds.indexed) {
        final card = cards[i];
        expect(card.label('en'), m.en, reason: m.id);
        expect(card.label('de'), m.de, reason: m.id);
        expect(card.label('fr'), m.label('fr'), reason: m.id);
      }
    }
    // The other cards are the playwright's prompts (plan writer-pipeline).
    expect(deck.cards.where((c) => !CardKinds.prompt.contains(c.kind)),
        hasLength(deck.tones.length + deck.genres.length + deck.ideas.length));
    expect(deck.tones.length + deck.genres.length + deck.ideas.length, 42);
  });

  test('every old tone has the old mood and the old start looks', () {
    for (final tone in deck.tones.where((t) => t.id != 'sarcastic')) {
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

  test('the single-call request names each card with its label and its text',
      () {
    String wish(String what, CraftCard card) =>
        '$what: ${card.label('en')}. ${card.text}\n';
    for (final language in ['de', 'en']) {
      for (final card in deck.tones) {
        final request = meadowRequest(
            brief: meadowBrief(tone: card.id), language: language);
        final looks = card.looks!;
        expect(
            request.inputText,
            contains('${wish('Tone (how the story feels)', card)}'
                'Mood: ${card.mood!.name}.\n'
                'Looks to start from (the tone\'s; change them per scene '
                'where the story asks): mood look ${looks.mood.id}; weather '
                '${looks.weather.id}; time ${looks.time.id}'
                '${looks.note == null ? '' : ' (${looks.note})'}; the look '
                'picks the variants '
                '${looks.variants.map((v) => v.id).join(', ')}.\n'),
            reason: card.id);
      }
      for (final card in deck.genres) {
        expect(
            meadowRequest(
                    brief: meadowBrief(genre: card.id), language: language)
                .inputText,
            contains(wish('Genre (what kind of story)', card)),
            reason: card.id);
      }
      for (final card in deck.ideas) {
        expect(
            meadowRequest(
                    brief: meadowBrief(prompt: null, seed: card.id),
                    language: language)
                .inputText,
            contains(wish('Story idea', card)),
            reason: card.id);
      }
    }
  });

  test('the whole request text is as recorded, per card', () {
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
      // A place whose picture shows a moon and stars: the night note (owner, 2026-12-31).
      final night = meadowRequest(language: language, lights: {
        screenRefOf(const StageSetId('set1'), const ScreenId('a')): [
          LightTags('moon'),
          LightTags('star'),
        ],
      }).inputText;
      expect(
          night,
          contains('Its lights (name one as "kind" or "kind N", N counting '
              'that kind from 1): moon; star. Drawn moon or stars: a night '
              'scene, unless the play wants another time.\n'));
      now['night-sky/$language'] = _hash(night);
      now['unknown/$language'] = text(
          meadowBrief(tone: 'gone', genre: 'gone', seed: 'gone'), language);
    }
    // 42 cards and 9 combinations, a request without a card, one with unknown ids and one
    // with a night sky, in two languages.
    if (Platform.environment['KRITZEL_UPDATE_REQUEST_GOLDENS'] == '1') {
      File(_goldens).writeAsStringSync(
          '${const JsonEncoder.withIndent('  ').convert(now)}\n');
      return;
    }
    expect(goldens, hasLength(108));
    expect(now.keys, unorderedEquals(goldens.keys));
    for (final MapEntry(:key, :value) in goldens.entries) {
      expect(now[key], value, reason: key);
    }
    // The hashes tell the cards apart: a request with a card differs from one without.
    expect(goldens.values.toSet(), hasLength(106));
  });
}
