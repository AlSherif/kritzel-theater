// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/safety/data/asset_word_lists.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';
import 'package:kritzel_theater/features/stories/playwright/data/bundled_fact_deck.dart';
import 'package:kritzel_theater/features/stories/playwright/data/fact_deck_codec.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show factDeckProvider;

import 'craft_deck_fixture.dart';

/// The fact file's reader (plan fact-cards, T3): the shipped file as the app reads it, what
/// the reader reports and what it refuses.
void main() {
  Map<String, Object?> file({Object? facts, Object? subjects}) => {
        'format': factDeckFormat,
        'version': 1,
        'subjects': subjects ??
            {
              'cat': {
                'en': ['cat'],
                'de': ['Katze'],
                'tags': ['kind:cat'],
              },
            },
        'facts': facts ??
            [
              {
                'id': 'catFact',
                'subjects': ['cat'],
                'text': {'de': 'Eins.', 'en': 'One.'},
              },
            ],
      };

  test('the shipped file reads whole: 180 facts, nothing unknown', () {
    final deck = shippedFactDeck;
    expect(deck.facts, hasLength(180));
    expect(deck.version, factDeckVersion);
    expect(deck.notes, isEmpty);
    for (final fact in deck.facts) {
      expect(fact.text('de'), isNotEmpty, reason: fact.id);
      expect(fact.text('en'), isNotEmpty, reason: fact.id);
      expect(fact.audiences, isNotEmpty, reason: fact.id);
      expect(fact.hook, isNotNull, reason: fact.id);
      expect(fact.hook, isNot(contains('\n')), reason: fact.id);
      for (final subject in fact.subjects) {
        expect(deck.subjects, contains(subject), reason: fact.id);
      }
    }
  });

  test('every subject is reachable by a word or a tag in both languages', () {
    for (final subject in shippedFactDeck.subjects.values) {
      for (final language in ['de', 'en']) {
        expect(subject.words[language], isNotEmpty,
            reason: '${subject.id}/$language');
      }
    }
  });

  test(
      'no fact holds a word the language check blocks for an audience it '
      'suits', () {
    // A play that uses a fact's words must pass the check its audience's answers get.
    String read(String name) =>
        File('${AssetWordLists.folder}/$name').readAsStringSync();
    final check = WordCheck(WordLists(lists: [
      for (final language in AssetWordLists.languages)
        parseWordList(language, read('$language.txt')),
    ], allow: parseAllowList(read('allow.txt'))));
    for (final fact in shippedFactDeck.facts) {
      for (final audience in AiAudience.known) {
        if (!fact.suits(audience.id)) continue;
        for (final text in [fact.text('de'), fact.text('en'), fact.hook!]) {
          expect(check.check(text, audience), isEmpty,
              reason: '${fact.id} for ${audience.id}: $text');
        }
      }
    }
  });

  test('the app reads the shipped file from its bundle', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final deck = await loadBundledFactDeck(_FileBundle());
    expect(deck.facts, hasLength(180));
    final container = ProviderContainer(overrides: [
      factDeckProvider.overrideWith((ref) => deck),
    ]);
    addTearDown(container.dispose);
    expect(await container.read(factDeckProvider.future), same(deck));
  });

  test('what the reader does not know is reported and kept out of nothing', () {
    final deck = decodeFactDeck(jsonEncode({
      ...file(facts: [
        {
          'id': 'catFact',
          'subjects': ['cat', 'ghost'],
          'text': {'de': 'Eins.', 'en': 'One.', 'fr': 'Un.'},
          'audiences': ['child', 'elder'],
          'fits': ['funny', 'noSuchCard'],
          'hook': 'A  cat\nplots.',
          'colour': 'red',
        },
      ], subjects: {
        'cat': {
          'en': ['cat'],
          'de': ['Katze'],
          'fr': ['chat'],
          'weight': 3,
        },
      }),
      'version': 2,
      'curator': 'someone',
    }));
    expect(deck.notes, [
      'version 2 is newer than 1; read as far as understood',
      'unknown key "curator"',
      'subject "cat": unknown key "weight"',
      'fact "catFact": unknown key "colour"',
      'fact "catFact": unknown subject "ghost"',
    ]);
    final fact = deck.facts.single;
    expect(fact.audiences, ['child', 'elder']);
    expect(fact.fits, ['funny', 'noSuchCard']);
    expect(fact.hook, 'A cat plots.');
    expect(fact.text('fr'), 'Un.');
    expect(deck.subjects['cat']!.words['fr'], ['chat']);
    expect(fact.suits('child'), isTrue);
    expect(fact.suits('teen'), isFalse);
  });

  test('a fact without audiences suits every audience from the child up', () {
    final fact = decodeFactDeck(jsonEncode(file())).facts.single;
    expect(fact.audiences, ['child', 'teen', 'adult']);
    expect(fact.fits, isEmpty);
    expect(fact.hook, isNull);
  });

  test('a broken file is refused whole', () {
    Map<String, Object?> fact([Map<String, Object?> more = const {}]) => {
          'id': 'catFact',
          'subjects': ['cat'],
          'text': {'de': 'Eins.', 'en': 'One.'},
          ...more,
        };
    for (final (text, reason) in [
      ('{', 'not JSON'),
      ('[]', 'not a fact file'),
      (jsonEncode({...file(), 'format': 'other'}), 'not a fact file'),
      (jsonEncode({...file(), 'version': '1'}), 'no version'),
      (jsonEncode(file()..remove('subjects')), 'no subject table'),
      (jsonEncode(file()..remove('facts')), 'no fact list'),
      (jsonEncode(file(facts: ['x'])), 'fact 1: not an object'),
      (jsonEncode(file(facts: [fact()..remove('id')])), 'fact 1: no id'),
      (
        jsonEncode(file(facts: [fact(), fact()])),
        'fact "catFact" is defined twice'
      ),
      (
        jsonEncode(file(facts: [
          fact({'subjects': <String>[]})
        ])),
        'fact "catFact": no subject'
      ),
      (
        jsonEncode(file(facts: [
          fact({'subjects': 'cat'})
        ])),
        'fact "catFact": "subjects" is no list of texts'
      ),
      (
        jsonEncode(file(facts: [
          fact({
            'text': {'en': 'One.'}
          })
        ])),
        'fact "catFact": no text in "de"'
      ),
      (
        jsonEncode(file(facts: [
          fact({
            'text': {'de': ' ', 'en': 'One.'}
          })
        ])),
        'fact "catFact": "text" is no text by language'
      ),
      (
        jsonEncode(file(facts: [
          fact({'hook': 3})
        ])),
        'fact "catFact": "hook" is no text'
      ),
      (
        jsonEncode(file(facts: [
          fact({
            'audiences': [1]
          })
        ])),
        'fact "catFact": "audiences" is no list of texts'
      ),
      (
        jsonEncode(file(subjects: {'cat': 'Katze'})),
        'subject "cat": not an object'
      ),
      (
        jsonEncode(file(subjects: {
          'cat': {'en': 'cat', 'de': <String>[]}
        })),
        'subject "cat": "en" is no list of words'
      ),
    ]) {
      expect(
          () => decodeFactDeck(text),
          throwsA(isA<FactDeckFormatException>()
              .having((e) => e.reason, 'reason', startsWith(reason))),
          reason: reason);
    }
  });
}

/// An asset bundle over the repository's files.
final class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}
