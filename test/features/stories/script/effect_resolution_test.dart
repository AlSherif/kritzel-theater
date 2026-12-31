// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

/// A small made-up vocabulary in the shape of the theater's definitions (ADR-0030).
final _tint = EffectSettingSpec(values: const [
  'warm',
  'cold',
  'red',
  'neutral'
], words: const {
  'rot': 'red',
  'kalt': 'cold',
});
final _vocabulary = EffectVocabulary(categories: [
  EffectCategory('weather', defaultId: const EffectId('weather:clouds')),
  EffectCategory('light', defaultId: const EffectId('light'), aliases: const {
    'en': ['lights'],
  }),
  EffectCategory('transition',
      defaultId: const EffectId('transition:day-to-night'),
      aliases: const {
        'en': ['transitions'],
      }),
  EffectCategory('time', defaultId: const EffectId('time:day')),
], entries: [
  EffectEntry(const EffectId('weather')),
  EffectEntry(const EffectId('weather:clouds')),
  EffectEntry(const EffectId('weather:rain'), aliases: const {
    'en': ['rain', 'rain starts'],
    'de': ['regen'],
  }, details: {
    'downpour':
        EffectDetail(strength: 0.9, variant: const LookId('rain.heavy')),
    'puddles': EffectDetail(variant: const LookId('rain.puddles')),
  }),
  EffectEntry(const EffectId('weather:storm'), aliases: const {
    'en': ['storm', 'gale'],
    'de': ['sturm'],
  }),
  EffectEntry(const EffectId('weather:storm:rain'), aliases: const {
    'en': ['rainstorm', 'weather:rainstorm'],
  }, details: {
    'lightning': EffectDetail(settings: const {'lightning': 'on'}),
  }),
  EffectEntry(const EffectId('weather:storm:thunder'), aliases: const {
    'en': ['thunderstorm', 'lightning'],
    'de': ['gewitter'],
  }),
  EffectEntry(const EffectId('light'), aliases: const {
    'en': ['light'],
  }, settings: {
    'tint': _tint,
    'source': EffectSettingSpec(),
    'shape': EffectSettingSpec(values: const ['wash', 'pool', 'glow', 'beam']),
    'flicker': EffectSettingSpec(
        values: const ['none', 'soft', 'normal', 'strong', 'stutter'],
        words: const {'flickering': 'normal', 'failing': 'stutter'}),
    'size': EffectSettingSpec(min: 0, max: 1),
  }),
  EffectEntry(const EffectId('light:lamp'), aliases: const {
    'de': ['lampe'],
  }),
  EffectEntry(const EffectId('light:candle')),
  EffectEntry(const EffectId('transition:day-to-night'), aliases: const {
    'en': ['night falls'],
    'de': ['es wird nacht'],
  }),
  EffectEntry(const EffectId('transition:sunset')),
  EffectEntry(const EffectId('time:day'), state: const LookId('day')),
  EffectEntry(const EffectId('time:evening'),
      state: const LookId('sunset'),
      aliases: const {
        'en': ['evening'],
        'de': ['abend'],
      }),
]);

ResolvedEffect _resolve(String text) => resolveEffect(text, _vocabulary)!;

void main() {
  test('an exact id', () {
    final r = _resolve('weather:storm:rain');
    expect(r.entry!.id, const EffectId('weather:storm:rain'));
    expect(r.how, ResolvedHow.exact);
    expect(r.unknownTail, isEmpty);
    expect(r.settings.isEmpty, isTrue);
  });

  test('a one-segment id is the category\'s own definition', () {
    final r = _resolve('light');
    expect(r.entry!.id, const EffectId('light'));
    expect(r.how, ResolvedHow.exact);
  });

  test('a child by its alias', () {
    final r = _resolve('weather:storm:lightning');
    expect(r.entry!.id, const EffectId('weather:storm:thunder'));
    expect(r.how, ResolvedHow.alias);
    expect(r.id, const EffectId('weather:storm:lightning'));
  });

  test('trimmed with a detail', () {
    final r = _resolve('weather:storm:rain:lightning');
    expect(r.entry!.id, const EffectId('weather:storm:rain'));
    expect(r.how, ResolvedHow.trimmed);
    expect(r.settings.values, {'lightning': 'on'});
    expect(r.unknownTail, isEmpty);
  });

  test('a detail of an ancestor sets a variant', () {
    final r = _resolve('weather:rain:downpour');
    expect(r.entry!.id, const EffectId('weather:rain'));
    expect(r.variant, const LookId('rain.heavy'));
    expect(r.strength, 0.9);
    expect(r.settings.values, isEmpty);
  });

  test('a strength word wins over a detail\'s strength, wherever it stands',
      () {
    expect(_resolve('weather:rain downpour soft').strength, 0.3);
    expect(_resolve('weather:rain soft downpour').strength, 0.3);
    expect(_resolve('weather:rain soft downpour').variant,
        const LookId('rain.heavy'));
  });

  test('a detail without a strength names none', () {
    final r = _resolve('weather:rain puddles');
    expect(r.variant, const LookId('rain.puddles'));
    expect(r.strength, isNull);
  });

  test('a setting value in the tail', () {
    final r = _resolve('light:lamp:cold');
    expect(r.entry!.id, const EffectId('light:lamp'));
    expect(r.how, ResolvedHow.trimmed);
    expect(r.settings.values, {'tint': 'cold'});
  });

  test('name:value and lightsource:<word> after the id', () {
    final r = _resolve('light:candle shape:pool flicker:soft lightsource:lamp');
    expect(r.entry!.id, const EffectId('light:candle'));
    expect(r.how, ResolvedHow.exact);
    expect(r.settings.values,
        {'shape': 'pool', 'flicker': 'soft', 'source': 'lamp'});
  });

  test('a number after lightsource:<word> is its place (the request\'s form)',
      () {
    final r = _resolve('light:lamp warm lightsource:lamp 2 1');
    expect(
        r.settings.values, {'tint': 'warm', 'source': 'lamp 2', 'more': '1'});
    expect(r.unknownTail, ['1']);
  });

  test('a setting\'s name before its value reads as name:value (round 3)', () {
    final r = _resolve('light:lamp tint cold source moon 2 flicker failing');
    expect(r.settings.values,
        {'tint': 'cold', 'source': 'moon 2', 'flicker': 'stutter'});
    expect(r.unknownTail, isEmpty);
    // Not before a word that is no value of it: the name stays an unknown word.
    final odd = _resolve('light:lamp flicker warm');
    expect(odd.settings.word('tint'), 'warm');
    expect(odd.unknownTail, ['flicker']);
  });

  test('a colon word that names no effect is no id beside an alias phrase', () {
    final r = _resolve('rain strength:strong');
    expect(r.entry!.id, const EffectId('weather:rain'));
    expect(r.unknownTail, ['strength:strong']);
    // Alone it stays an unknown category, kept and reported.
    expect(_resolve('sound:bell').how, ResolvedHow.unknownCategory);
  });

  test('a camel-case id reads as kebab case', () {
    final r = _resolve('transition:dayToNight');
    expect(r.entry!.id, const EffectId('transition:day-to-night'));
    expect(r.how, ResolvedHow.exact);
    expect(_resolve('Weather:Rain').entry!.id, const EffectId('weather:rain'));
  });

  test('settings before the id are no id', () {
    final r = _resolve('shape:pool light:lamp');
    expect(r.entry!.id, const EffectId('light:lamp'));
    expect(r.settings.values, {'shape': 'pool'});
  });

  test('plain words of one setting, through its words', () {
    final r = _resolve('light:lamp rot flickering');
    expect(r.settings.values, {'tint': 'red', 'flicker': 'normal'});
  });

  test('a strength word stays a strength unless a setting names it as a word',
      () {
    final r = _resolve('light:lamp strong');
    expect(r.strength, 0.9);
    expect(r.settings.isEmpty, isTrue);
  });

  test('a number setting reads numbers; a bad one is unknown', () {
    expect(_resolve('light size:0.4').settings.number('size'), 0.4);
    final bad = _resolve('light size:big');
    expect(bad.settings.number('size'), isNull);
    expect(bad.unknownTail, ['size:big']);
  });

  test('a category alias', () {
    final r = _resolve('transitions:sunset');
    expect(r.entry!.id, const EffectId('transition:sunset'));
    expect(r.how, ResolvedHow.alias);
    expect(r.id, const EffectId('transition:sunset'));
  });

  test('a repaired category', () {
    final r = _resolve('storm:rain:lightning');
    expect(r.entry!.id, const EffectId('weather:storm:rain'));
    expect(r.how, ResolvedHow.categoryRepaired);
    expect(r.id, const EffectId('weather:storm:rain:lightning'));
    expect(r.settings.values, {'lightning': 'on'});
  });

  test('a stem inside an unknown segment', () {
    final r = _resolve('weather:sandstorm');
    expect(r.entry!.id, const EffectId('weather:storm'));
    expect(r.how, ResolvedHow.stem);
    expect(r.unknownTail, ['sandstorm']);
    expect(r.settings.word('more'), 'sandstorm');
  });

  test('the category default', () {
    final r = _resolve('weather:mist');
    expect(r.entry!.id, const EffectId('weather:clouds'));
    expect(r.how, ResolvedHow.categoryDefault);
    expect(r.unknownTail, ['mist']);
    expect(_resolve('weather').how, ResolvedHow.categoryDefault);
    expect(_resolve('weather soft').strength, 0.3);
  });

  test('an unknown category is kept, not played', () {
    final r = _resolve('sound:bell loud');
    expect(r.entry, isNull);
    expect(r.plays, isFalse);
    expect(r.how, ResolvedHow.unknownCategory);
    expect(r.id, const EffectId('sound:bell'));
    expect(r.unknownTail, ['loud']);
  });

  test('an unknown tail is kept in more', () {
    final r = _resolve('weather:rain sideways purple-ish');
    expect(r.entry!.id, const EffectId('weather:rain'));
    expect(r.unknownTail, ['sideways', 'purple-ish']);
    expect(r.settings.word('more'), 'sideways purple-ish');
  });

  test('name:value of an undeclared setting is unknown', () {
    final r = _resolve('weather:rain colour:red');
    expect(r.unknownTail, ['colour:red']);
  });

  test('precedence: an explicit name:value beats a plain word', () {
    expect(_resolve('light tint:red cold').settings.word('tint'), 'red');
    expect(_resolve('light cold tint:red').settings.word('tint'), 'red');
    expect(_resolve('light cold red').settings.word('tint'), 'red');
  });

  test('five segments at most: the rest is read as tail words', () {
    final r = _resolve('weather:storm:rain:lightning:x:y');
    expect(r.id.segments, hasLength(5));
    expect(r.id.wellFormed, isTrue);
    expect(r.entry!.id, const EffectId('weather:storm:rain'));
    expect(r.unknownTail, ['x', 'y']);
  });

  test('alias phrases without an id, with strength, speed and place words', () {
    final night = _resolve('Night falls slowly.');
    expect(night.entry!.id, const EffectId('transition:day-to-night'));
    expect(night.how, ResolvedHow.alias);
    expect(night.speed, 2.0);
    final rain = _resolve('soft rain starts on the left');
    expect(rain.entry!.id, const EffectId('weather:rain'));
    expect(rain.strength, 0.3);
    expect(rain.place, 'left');
    expect(rain.unknownTail, isEmpty);
    expect(_resolve('Es wird Nacht').entry!.id,
        const EffectId('transition:day-to-night'));
    expect(_resolve('ein Gewitter').entry!.id,
        const EffectId('weather:storm:thunder'));
  });

  test('an old flat id as an alias', () {
    final r = _resolve('weather:rainstorm');
    expect(r.entry!.id, const EffectId('weather:storm:rain'));
    expect(r.how, ResolvedHow.alias);
  });

  test('a state', () {
    final r = _resolve('time:evening');
    expect(r.entry!.state, const LookId('sunset'));
    expect(_resolve('Abend').entry!.id, const EffectId('time:evening'));
  });

  test('nothing that names an effect', () {
    expect(resolveEffect('the fox laughs', _vocabulary), isNull);
    expect(resolveEffect('', _vocabulary), isNull);
    expect(
        resolveEffect('weather:rain', EffectVocabulary.empty)!.plays, isFalse);
  });

  test('the vocabulary\'s lookups', () {
    expect(
        _vocabulary.children(const EffectId('weather:storm')).map((e) => e.id),
        [
          const EffectId('weather:storm:rain'),
          const EffectId('weather:storm:thunder')
        ]);
    expect(
        _vocabulary
            .lineage(const EffectId('weather:storm:rain:lightning'))
            .map((e) => e.id.id),
        ['weather:storm:rain', 'weather:storm', 'weather']);
    expect(_vocabulary.categoryOf('lights'), 'light');
  });
}
