// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';
import 'package:kritzel_theater/features/stories/playwright/data/bundled_craft_deck.dart';
import 'package:kritzel_theater/features/stories/playwright/data/craft_deck_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'craft_deck_fixture.dart';

/// The card file's codec and loader (plan craft-cards, T1; ADR-0026): the shipped file is valid
/// against its schema and reads whole; an unknown key, an unknown card kind and a newer
/// version load, are kept and reported; a broken file is refused whole.

const _schema =
    'lib/features/stories/playwright/data/schema/story-craft.v1.schema.json';

Map<String, Object?> _shipped() =>
    jsonDecode(File(craftDeckAsset).readAsStringSync()) as Map<String, Object?>;

Map<String, Object?> _file(List<Object?> cards,
        {int version = 1, Map<String, Object?> more = const {}}) =>
    {'format': craftDeckFormat, 'version': version, 'cards': cards, ...more};

Map<String, Object?> _tone({Map<String, Object?> more = const {}}) => {
      'kind': 'tone',
      'id': 'funny',
      'labels': {'en': 'Funny', 'de': 'Lustig'},
      'text': 'Make it funny.',
      'mood': 'cheerful',
      'looks': {
        'mood': 'cheerful',
        'weather': 'sunny',
        'time': 'day',
        'variants': ['sun.bright'],
      },
      ...more,
    };

CraftDeck _read(Object? json) => decodeCraftDeck(jsonEncode(json));

Matcher _refused(String why) => throwsA(isA<CraftDeckFormatException>()
    .having((e) => e.reason, 'reason', contains(why)));

final class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final text = files[key];
    if (text == null) throw StateError('no asset $key');
    return ByteData.sublistView(utf8.encode(text));
  }
}

void main() {
  final schema =
      JsonSchema.create(jsonDecode(File(_schema).readAsStringSync()));

  test('the shipped file is valid against its schema', () {
    expect(schema.schemaVersion, SchemaVersion.draft2020_12);
    final result = schema.validate(_shipped());
    expect(result.isValid, isTrue, reason: '${result.errors}');
    expect(_shipped()['format'], craftDeckFormat);
    expect(_shipped()['version'], craftDeckVersion);
  });

  test('the schema refuses broken cards and accepts what it doesn\'t know', () {
    bool valid(Object? json) => schema.validate(json).isValid;
    expect(valid(_file([_tone()])), isTrue);
    // No labels, one label, an empty text, a bad id, a bad look id.
    expect(valid(_file([_tone()..remove('labels')])), isFalse);
    expect(
        valid(_file([
          _tone(more: {
            'labels': {'en': 'Funny'}
          })
        ])),
        isFalse);
    expect(
        valid(_file([
          _tone(more: {'text': ' '})
        ])),
        isFalse);
    expect(
        valid(_file([
          _tone(more: {'id': 'Funny one'})
        ])),
        isFalse);
    expect(
        valid(_file([
          _tone(more: {
            'looks': {'mood': 'Cheerful!', 'weather': 'sunny'}
          })
        ])),
        isFalse);
    expect(valid({'format': 'another', 'version': 1, 'cards': []}), isFalse);
    expect(valid({'format': craftDeckFormat, 'cards': []}), isFalse);
    // ADR-0026: an unknown key, an unknown kind (with only a kind and an id), a newer version.
    expect(
        valid(_file([
          _tone(more: {'textByAudience': {}})
        ])),
        isTrue);
    expect(
        valid(_file(
            [
              {'kind': 'spice', 'id': 'runningGag'}
            ],
            version: 2,
            more: {'decks': []})),
        isTrue);
    expect(
        valid(_file([
          {'kind': 'spice'}
        ])),
        isFalse);
  });

  test('the shipped file reads whole and is written back as it is', () {
    final deck = decodeCraftDeck(File(craftDeckAsset).readAsStringSync());
    expect(deck.notes, isEmpty);
    expect(deck.extras, isEmpty);
    expect(deck.cards, hasLength((_shipped()['cards'] as List).length));
    expect(encodeCraftDeck(deck), _shipped()..remove('description'));
  });

  test('a tone reads with its mood and looks; the time defaults to day', () {
    final tone = _read(_file([
      _tone(more: {
        'looks': {
          'mood': 'cheerful',
          'weather': 'sunny',
          'variants': ['sun.bright']
        }
      })
    ])).tones.single;
    expect(tone.id, 'funny');
    expect(tone.labels, {'en': 'Funny', 'de': 'Lustig'});
    expect(tone.text, 'Make it funny.');
    expect(tone.mood, StoryMood.cheerful);
    expect(tone.looks!.mood, const LookId('cheerful'));
    expect(tone.looks!.weather, const LookId('sunny'));
    expect(tone.looks!.time, const LookId('day'));
    expect(tone.looks!.note, isNull);
    expect(tone.looks!.variants, [const LookId('sun.bright')]);
  });

  test('unknown keys are kept, reported and written back (ADR-0026)', () {
    final json = _file([
      _tone(more: {
        'textByAudience': {'teen': 'Make it dry.'},
        'looks': {
          'mood': 'cheerful',
          'weather': 'sunny',
          'time': 'day',
          'variants': <Object?>[],
          'season': 'summer',
        },
      }),
    ], more: {
      'decks': ['bedtime']
    });
    final deck = _read(json);
    expect(deck.extras, {
      'decks': ['bedtime']
    });
    final tone = deck.tones.single;
    expect(tone.extras['textByAudience'], {'teen': 'Make it dry.'});
    expect(tone.extras['looks'], {'season': 'summer'});
    expect(tone.looks!.weather, const LookId('sunny'));
    expect(
        deck.notes,
        unorderedEquals([
          'unknown key "decks", kept',
          'tone funny: unknown key "textByAudience", kept',
          'tone funny: unknown key "looks.season", kept',
        ]));
    expect(encodeCraftDeck(deck), json);
    expect(() => tone.extras['x'] = 1, throwsUnsupportedError);
  });

  test('a card of an unknown kind is kept with all it carries, and not dealt',
      () {
    final spice = {
      'kind': 'spice',
      'id': 'runningGag',
      'labels': {'en': 'A running gag'},
      'weight': 2,
    };
    final bare = {'kind': 'exemplar', 'id': 'e1'};
    final json = _file([_tone(), spice, bare]);
    final deck = _read(json);
    expect(deck.cards.map((c) => c.kind), ['tone', 'spice', 'exemplar']);
    expect(deck.tones, hasLength(1));
    expect(deck.genres, isEmpty);
    expect(deck.ideas, isEmpty);
    final kept = deck.ofKind('spice').single;
    expect(kept.label('de'), 'A running gag');
    expect(kept.text, isEmpty);
    expect(kept.extras, {'weight': 2});
    expect(deck.ofKind('exemplar').single.label('en'), 'e1');
    expect(
        deck.notes,
        containsAll([
          'spice runningGag: unknown kind, kept and not dealt',
          'spice runningGag: unknown key "weight", kept',
          'exemplar e1: unknown kind, kept and not dealt',
        ]));
    expect(dealCards(const CardPicks(idea: 'runningGag'), deck).idea, isNull);
    expect(encodeCraftDeck(deck), json);
  });

  test('a mood this version doesn\'t know is kept; the writer picks the mood',
      () {
    final json = _file([
      _tone(more: {'mood': 'wistful'})
    ]);
    final deck = _read(json);
    expect(deck.tones.single.mood, isNull);
    expect(deck.tones.single.extras, {'mood': 'wistful'});
    expect(deck.notes, ['tone funny: unknown mood "wistful", kept']);
    expect(encodeCraftDeck(deck), json);
  });

  test('a file of a newer version is read as far as understood', () {
    final deck = _read(_file([_tone()], version: 3));
    expect(deck.version, 3);
    expect(deck.tones.single.id, 'funny');
    expect(deck.notes.single, contains('version 3 is newer than 1'));
    expect(encodeCraftDeck(deck)['version'], 3);
  });

  test('a broken file is refused whole', () {
    expect(() => decodeCraftDeck('{"format": '), _refused('not JSON'));
    expect(() => decodeCraftDeck('[]'), _refused('not a card file'));
    expect(() => _read({'format': 'kritzel-theater.looks', 'version': 1}),
        _refused('not a card file'));
    expect(() => _read({'format': craftDeckFormat, 'cards': []}),
        _refused('no version'));
    expect(() => _read({'format': craftDeckFormat, 'version': '1'}),
        _refused('no version'));
    expect(() => _read({'format': craftDeckFormat, 'version': 1}),
        _refused('no card list'));
    Map<String, Object?> without(String key) => _tone()..remove(key);
    for (final (card, why) in <(Object?, String)>[
      ('funny', 'not an object'),
      (without('kind'), 'no kind'),
      (without('id'), 'no id'),
      (_tone(more: {'id': 'Funny one'}), 'no id'),
      (without('labels'), 'no labels'),
      (
        _tone(more: {
          'labels': {'en': 'Funny'}
        }),
        'no label in "de"'
      ),
      (
        _tone(more: {
          'labels': {'en': 'Funny', 'de': 7}
        }),
        'the label "de" is no text'
      ),
      (without('text'), 'no text'),
      (_tone(more: {'text': '  '}), 'no text'),
      (_tone(more: {'text': 7}), 'no text'),
      (_tone(more: {'mood': 7}), 'the mood is no text'),
      (_tone(more: {'looks': 'sunny'}), 'the looks are no object'),
      (
        _tone(more: {
          'looks': {'weather': 'sunny'}
        }),
        "the looks' mood is no look id"
      ),
      (
        _tone(more: {
          'looks': {'mood': 'cheerful', 'weather': 'Very Sunny'}
        }),
        "the looks' weather is no look id"
      ),
      (
        _tone(more: {
          'looks': {'mood': 'cheerful', 'weather': 'sunny', 'note': 7}
        }),
        "the looks' note is no text"
      ),
      (
        _tone(more: {
          'looks': {
            'mood': 'cheerful',
            'weather': 'sunny',
            'variants': ['sun.bright', 7]
          }
        }),
        'a variant of the looks is no look id'
      ),
      (
        {
          'kind': 'spice',
          'id': 'runningGag',
          'labels': ['x']
        },
        'no labels'
      ),
    ]) {
      expect(
          () => _read(_file([
                _tone(more: {'id': 'other'}),
                card
              ])),
          _refused('card 1 is broken: $why'),
          reason: why);
    }
    // One card, good or not, never loads beside a broken one; a card twice is broken too.
    expect(() => _read(_file([_tone(), _tone()])),
        _refused('tone funny is defined twice'));
    // The same id in two kinds is two cards.
    expect(
        _read(_file([
          _tone(),
          {
            'kind': 'genre',
            'id': 'funny',
            'labels': {'en': 'Funny', 'de': 'Lustig'},
            'text': 'A funny kind.'
          }
        ])).cards,
        hasLength(2));
  });

  group('the loader', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('reads the card file from a bundle', () async {
      final deck = await loadBundledCraftDeck(_Bundle({
        craftDeckAsset: jsonEncode(_file([_tone()]))
      }));
      expect(deck.tones.single.id, 'funny');
    });

    test('a missing or broken file fails the load', () async {
      await expectLater(loadBundledCraftDeck(_Bundle({})), throwsA(anything));
      await expectLater(
          loadBundledCraftDeck(_Bundle({craftDeckAsset: '{"format": 1}'})),
          _refused('not a card file'));
    });

    test('the app\'s bundle holds the shipped file, and the provider reads it',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final deck = await container.read(craftDeckProvider.future);
      expect(deck.cards.map((c) => (c.kind, c.id)),
          shippedCraftDeck.cards.map((c) => (c.kind, c.id)));
      expect(deck.cards.map((c) => c.text),
          shippedCraftDeck.cards.map((c) => c.text));
    });
  });
}
