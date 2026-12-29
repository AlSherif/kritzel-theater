// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';

/// The guard of the fact list (plan fact-cards, T1): `facts.json` tells children things as
/// true, so its shape is checked here and its content in `docs/evaluations/fact-cards.md`.
/// 180 facts, unique ids, both texts within 140 characters, known subjects, exactly two
/// sources of different organisations, a check date, the groups' sizes, and no number more
/// precise than three digits unless a source's title carries it. Since the curation pass
/// (owner, 2026-12-27) every fact also names the tones and genres it suits (`fits`, card ids
/// of `cards.json`) and carries a one-line story hook; every tone and genre has its facts.
/// The reader, the match and the language check on the facts' words are tested in
/// `fact_deck_codec_test.dart` and `fact_match_test.dart` (T3).

const _asset = 'assets/stories/playwright/facts.json';
const _schema =
    'lib/features/stories/playwright/data/schema/story-facts.v1.schema.json';
const _cards = 'assets/stories/playwright/cards.json';

/// The fewest facts a tone or genre card must find among the fits.
const _fewestPerCard = 10;

/// The ids of the tone and genre cards, the vocabulary of a fact's `fits`.
Set<String> _tonesAndGenres() {
  final cards = (jsonDecode(File(_cards).readAsStringSync())
      as Map<String, Object?>)['cards']! as List;
  return {
    for (final card in cards.cast<Map<String, Object?>>())
      if (card['kind'] == 'tone' || card['kind'] == 'genre')
        card['id']! as String,
  };
}

/// The audiences a fact may name today (open ids; the fourth, `little`, comes with plan
/// story-audiences).
const _audiences = {'little', 'child', 'teen', 'adult'};

/// Country-code endings whose registered name has three labels (`rspb.org.uk`).
const _secondLevel = {'co', 'org', 'ac', 'gov', 'com', 'net', 'edu'};

Map<String, Object?> _file() =>
    jsonDecode(File(_asset).readAsStringSync()) as Map<String, Object?>;

List<Map<String, Object?>> _facts() =>
    (_file()['facts']! as List).cast<Map<String, Object?>>();

List<Map<String, Object?>> _sources(Map<String, Object?> fact) =>
    (fact['sources']! as List).cast<Map<String, Object?>>();

Map<String, String> _text(Map<String, Object?> fact) =>
    (fact['text']! as Map).cast<String, String>();

/// The organisation's name in a host: `animals.sandiegozoo.org` and `sandiegozoo.org` are one.
String _organisation(String url) {
  final labels = Uri.parse(url).host.split('.');
  final three = labels.length > 2 &&
      labels.last.length == 2 &&
      _secondLevel.contains(labels[labels.length - 2]);
  return labels.sublist(labels.length - (three ? 3 : 2)).join('.');
}

/// The numbers in a text, as written ("100,000", "2.3", "4800").
Iterable<String> _numbers(String text) => RegExp(r'\d+(?:[.,  ]\d+)*')
    .allMatches(text)
    .map((match) => match.group(0)!);

/// How precise a number is: its digits without the zeros around them.
int _significantDigits(String number) => number
    .replaceAll(RegExp(r'\D'), '')
    .replaceAll(RegExp(r'^0+|0+$'), '')
    .length;

void main() {
  test('the shipped fact list is valid against its schema', () {
    final schema = JsonSchema.create(
      jsonDecode(File(_schema).readAsStringSync()) as Map<String, Object?>,
      schemaVersion: SchemaVersion.draft2020_12,
    );
    final result = schema.validate(_file());
    expect(result.isValid, isTrue, reason: result.errors.join('\n'));
    expect(_file()['format'], 'kritzel-theater.story-facts');
    expect(_file()['version'], 1);
  });

  test('180 facts with unique ids (the owner: "make it 180")', () {
    final ids = [for (final fact in _facts()) fact['id']! as String];
    expect(ids, hasLength(180));
    expect(ids.toSet(), hasLength(180));
  });

  test('both texts are there, within 140 characters, and differ', () {
    for (final fact in _facts()) {
      final text = _text(fact);
      for (final language in ['de', 'en']) {
        final words = text[language];
        expect(words, isNotNull, reason: '${fact['id']} $language');
        expect(words!.trim(), words, reason: '${fact['id']} $language');
        expect(words.runes.length, inInclusiveRange(10, 140),
            reason: '${fact['id']} $language');
      }
      expect(text['de'], isNot(text['en']), reason: '${fact['id']}');
    }
    final german = {for (final fact in _facts()) _text(fact)['de']};
    final english = {for (final fact in _facts()) _text(fact)['en']};
    expect(german, hasLength(180));
    expect(english, hasLength(180));
  });

  test(
      'every fact names subjects of the synonym table, each with words in both languages',
      () {
    final subjects = (_file()['subjects']! as Map).cast<String, Object?>();
    final used = <String>{};
    for (final fact in _facts()) {
      final own = (fact['subjects']! as List).cast<String>();
      expect(own, isNotEmpty, reason: '${fact['id']}');
      expect(own.toSet(), hasLength(own.length), reason: '${fact['id']}');
      for (final subject in own) {
        expect(subjects, contains(subject), reason: '${fact['id']}');
      }
      used.addAll(own);
    }
    for (final entry in subjects.entries) {
      final subject = (entry.value! as Map).cast<String, Object?>();
      for (final language in ['de', 'en']) {
        final words = (subject[language]! as List).cast<String>();
        expect(words, isNotEmpty, reason: '${entry.key} $language');
        expect(words.toSet(), hasLength(words.length),
            reason: '${entry.key} $language');
      }
    }
    expect(subjects.keys.toSet().difference(used), isEmpty,
        reason: 'a subject no fact uses');
  });

  test('exactly two sources of different organisations, and a check date', () {
    for (final fact in _facts()) {
      final sources = _sources(fact);
      expect(sources, hasLength(2), reason: '${fact['id']}');
      final organisations = {
        for (final source in sources) _organisation(source['url']! as String),
      };
      expect(organisations, hasLength(2), reason: '${fact['id']}');
      for (final source in sources) {
        final uri = Uri.parse(source['url']! as String);
        expect(uri.hasScheme && uri.host.contains('.'), isTrue,
            reason: '${fact['id']}');
        expect(uri.host, isNot(contains('wikipedia')), reason: '${fact['id']}');
        expect((source['title']! as String).trim(), isNotEmpty,
            reason: '${fact['id']}');
      }
      final checked = DateTime.tryParse(fact['checked']! as String);
      expect(checked, isNotNull, reason: '${fact['id']}');
      expect(checked!.isAfter(DateTime(2026, 12, 25)), isTrue,
          reason: '${fact['id']}');
    }
  });

  test('every group has six to thirty facts', () {
    final sizes = <String, int>{};
    for (final fact in _facts()) {
      sizes.update(fact['group']! as String, (size) => size + 1,
          ifAbsent: () => 1);
    }
    expect(sizes.keys.toSet(), (_file()['groups']! as List).toSet());
    for (final entry in sizes.entries) {
      expect(entry.value, inInclusiveRange(6, 30), reason: entry.key);
    }
  });

  test(
      'every fact says which audiences it suits, and some suit the little ones',
      () {
    var little = 0;
    for (final fact in _facts()) {
      final audiences = (fact['audiences']! as List).cast<String>();
      expect(audiences, isNotEmpty, reason: '${fact['id']}');
      expect(_audiences.containsAll(audiences), isTrue,
          reason: '${fact['id']}');
      expect(audiences, contains('adult'), reason: '${fact['id']}');
      if (audiences.contains('little')) {
        little++;
        expect(audiences, contains('child'), reason: '${fact['id']}');
      }
    }
    expect(little, greaterThanOrEqualTo(30));
    expect(little, lessThan(90),
        reason: 'most facts are not for three-year-olds');
  });

  test('every fact names tones and genres it suits, and every card has facts',
      () {
    final known = _tonesAndGenres();
    expect(known, isNotEmpty);
    final perCard = {for (final id in known) id: 0};
    for (final fact in _facts()) {
      final fits = (fact['fits']! as List).cast<String>();
      expect(fits.length, inInclusiveRange(2, 4), reason: '${fact['id']}');
      expect(fits.toSet().length, fits.length, reason: '${fact['id']}');
      expect(known.containsAll(fits), isTrue, reason: '${fact['id']}: $fits');
      for (final id in fits) {
        perCard[id] = perCard[id]! + 1;
      }
    }
    for (final entry in perCard.entries) {
      expect(entry.value, greaterThanOrEqualTo(_fewestPerCard),
          reason: entry.key);
    }
  });

  test('every fact carries a story hook of its own, in one line', () {
    final hooks = <String>{};
    for (final fact in _facts()) {
      final hook = fact['hook']! as String;
      expect(hook.runes.length, inInclusiveRange(20, 120),
          reason: '${fact['id']}');
      expect(hook.contains('\n'), isFalse, reason: '${fact['id']}');
      expect(hook, isNot(anyOf(_text(fact).values.toList())),
          reason: '${fact['id']}: the hook is not the fact again');
      expect(hooks.add(hook), isTrue, reason: '${fact['id']}');
    }
  });

  test(
      'no number is more precise than three digits unless a source title carries it',
      () {
    for (final fact in _facts()) {
      final titles = _sources(fact).map((source) => source['title']! as String);
      for (final words in _text(fact).values) {
        for (final number in _numbers(words)) {
          if (_significantDigits(number) <= 3) continue;
          final digits = number.replaceAll(RegExp(r'\D'), '');
          expect(
            titles.any((title) =>
                title.replaceAll(RegExp(r'\D'), '').contains(digits)),
            isTrue,
            reason: '${fact['id']}: $number',
          );
        }
      }
    }
  });
}
