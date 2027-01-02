// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    show EffectId, EffectIds, EffectVocabulary, StageEffectStep, resolveEffect;
import 'package:kritzel_theater/features/stories/writing/domain/effect_menu_text.dart';
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';

/// The effect materials and their forms (plan effect-forms, T1): two lists in `effects.json`,
/// crossed into one definition per pair.
LookCatalog _catalog() => lookCatalogOf({
      for (final f in lookFileNames)
        f: File('$lookAssetDir/$f').readAsStringSync(),
    });

/// The pairs that had an effect before the lists: its id stays.
const _written = {
  'lasting:fire': 'fire',
  'burst:fire': 'fire:burst',
  'trail:fire': 'trail:fire',
  'lasting:smoke': 'smoke',
  'impact:smoke': 'impact:smoke',
  'trail:smoke': 'trail:smoke',
  'burst:sparks': 'sparks',
  'impact:sparks': 'impact:sparks',
  'trail:sparks': 'trail:sparks',
  'burst:dust': 'dust',
  'impact:dust': 'impact:dust',
  'trail:dust': 'trail:dust',
  'once:hearts': 'magic:hearts',
  'lasting:stars': 'magic:rising-stars',
  'once:sparkles': 'magic:sparkle',
  'burst:paper': 'magic:confetti',
  'impact:paper': 'impact:paper',
};

void main() {
  final catalog = _catalog();
  final vocabulary = catalog.effects;
  final pairs = [
    for (final f in catalog.effectForms)
      for (final m in catalog.effectMaterials) (f, m),
  ];
  String? idOf(String text, [EffectVocabulary? words]) =>
      resolveEffect(text, words ?? vocabulary)?.entry?.id.id;

  test('twelve materials in five forms make sixty pairs, 17 of them written',
      () {
    expect(catalog.notes, isEmpty);
    expect(catalog.effectForms.map((f) => f.id),
        ['lasting', 'once', 'burst', 'impact', 'trail']);
    expect(catalog.effectMaterials.map((m) => m.id), [
      'fire', 'smoke', 'sparks', 'dust', 'hearts', 'stars', //
      'sparkles', 'paper', 'leaves', 'water', 'snow', 'bubbles',
    ]);
    expect(pairs, hasLength(60));
    final ids = {for (final (f, m) in pairs) idOf('${f.id}:${m.id}')};
    expect(ids, hasLength(60));
    for (final (f, m) in pairs) {
      final pair = '${f.id}:${m.id}';
      expect(idOf(pair), _written[pair] ?? pair);
    }
  });

  test('each pair resolves in both orders and from a phrase a language', () {
    const phrases = {
      'lasting': ('lasting {en}', 'anhaltend {de}'),
      'once': ('{en} once', 'einmal {de}'),
      'burst': ('burst of {en}', 'Schwall {de}'),
      'impact': ('an impact with {en}', 'Aufprall mit {de}n'),
      'trail': ('trail of {en}', 'Spur aus {de}n'),
    };
    const words = {
      'fire': ('fire', 'Feuer'),
      'smoke': ('smoke', 'Rauch'),
      'sparks': ('sparks', 'Funken'),
      'dust': ('dust', 'Staub'),
      'hearts': ('hearts', 'Herzen'),
      'stars': ('stars', 'Sterne'),
      'sparkles': ('sparkles', 'Glitzer'),
      'paper': ('paper scraps', 'Papierschnipsel'),
      'leaves': ('leaves', 'Blätter'),
      'water': ('water', 'Wasser'),
      'snow': ('snow', 'Schnee'),
      'bubbles': ('bubbles', 'Seifenblasen'),
    };
    for (final (f, m) in pairs) {
      final pair = '${f.id}:${m.id}';
      final id = _written[pair] ?? pair;
      final (en, de) = words[m.id]!;
      final (english, german) = phrases[f.id]!;
      // „mit Sternen", „aus Blättern": only these three take an n.
      final dative = const {'stars', 'paper', 'leaves'}.contains(m.id);
      expect(idOf('${m.id}:${f.id}'), id, reason: pair);
      expect(idOf(english.replaceAll('{en}', en)), id, reason: '$pair en');
      expect(
          idOf(german
              .replaceAll('{de}n', dative ? '${de}n' : de)
              .replaceAll('{de}', de)),
          id,
          reason: '$pair de');
    }
  });

  test('the script knows how long a pair takes in both orders of its words',
      () {
    for (final (f, m) in pairs) {
      // Fire's burst has a length of its own.
      if (f.id == 'burst' && m.id == 'fire') continue;
      final turned = StageEffectStep(EffectId('${m.id}:${f.id}'));
      final pair = StageEffectStep(EffectId('${f.id}:${m.id}'));
      expect(turned.isBurst, pair.isBurst, reason: turned.effect.id);
      expect(turned.stepDuration, pair.stepDuration, reason: turned.effect.id);
    }
    // A category that is no material stays what it is, whatever its tail says.
    final known = {
      for (final f in catalog.effectForms) f.id,
      for (final m in catalog.effectMaterials) m.id,
    };
    for (final c in vocabulary.categories) {
      if (known.contains(c.id)) continue;
      expect(StageEffectStep.isBurstEffect(EffectId('${c.id}:burst')), isFalse,
          reason: c.id);
    }
  });

  test('a pair has words of its own', () {
    for (final (words, id) in [
      ('snowball', 'impact:snow'),
      ('Schneeballtreffer', 'impact:snow'),
      ('splash', 'impact:water'),
      ('platsch', 'impact:water'),
      ('fountain', 'lasting:water'),
      ('Springbrunnen', 'lasting:water'),
      ('soap bubbles', 'lasting:bubbles'),
      ('Seifenblasen', 'lasting:bubbles'),
      ('wisp of smoke', 'once:smoke'),
      ('etwas Staub', 'once:dust'),
      ('a few bubbles', 'once:bubbles'),
      ('ein paar Blätter', 'once:leaves'),
      ('sees stars', 'impact:stars'),
      ('wunderkerze', 'lasting:sparks'),
      ('Feenstaub', 'trail:sparkles'),
      ('Herzspur', 'trail:hearts'),
      // The bare word keeps what it named before the forms.
      ('burst', 'fire:burst'),
      ('burst:goo', 'burst'),
      ('lasting', 'lasting'),
      ('once', 'once'),
    ]) {
      expect(idOf(words), id, reason: words);
    }
  });

  test('what a word named before the lists, it names now', () {
    // Recorded before the lists came in: every alias and id of the vocabulary, the effect ids of
    // the fixtures and the sample stories, and the writer's menu.
    final saved = jsonDecode(
            File('test/fixtures/looks/effect_words.json').readAsStringSync())
        as Map<String, Object?>;
    for (final (key, words) in [
      ('stage', vocabulary),
      ('writer', catalog.writerEffects),
    ]) {
      final before =
          (saved[key]! as Map<String, Object?>).cast<String, String>();
      expect(before.length, greaterThan(700));
      for (final MapEntry(key: word, value: id) in before.entries) {
        expect(idOf(word, words) ?? '-', id, reason: '$key: $word');
      }
    }
    expect(describeEffectMenu(catalog.writerEffects), saved['menu']);
  });

  test('the writer learns no word of a pair yet', () {
    final writer = catalog.writerEffects;
    for (final (f, m) in pairs) {
      expect(writer.aliasIndex['${f.id}:${m.id}'], isNull);
      expect(writer.aliasIndex['${m.id}:${f.id}'], isNull);
    }
    expect(
        writer.categories
            .map((c) => c.id)
            .toSet()
            .intersection({for (final f in catalog.effectForms) f.id}),
        isEmpty);
  });

  test('a pair plays its material in its form, with the settings it takes', () {
    for (final (f, m) in pairs) {
      final id = EffectId(idOf('${f.id}:${m.id}')!);
      final parts = catalog.effectPartsOf(id);
      expect(parts, hasLength(1), reason: id.id);
      if (!_written.containsKey('${f.id}:${m.id}')) {
        expect(parts.single, {
          'renderer': 'material',
          'material': m.id,
          'form': f.id,
        });
        final entry = vocabulary.entry(id)!;
        expect(entry.settings.keys, contains('size'), reason: id.id);
        expect(
            entry.settings.containsKey('tint'),
            const {
              'hearts', 'stars', 'sparkles', 'paper', 'leaves', 'bubbles', //
            }.contains(m.id),
            reason: id.id);
        expect(StageEffectStep.isBurstEffect(id),
            const {'once', 'burst', 'impact'}.contains(f.id));
      }
    }
    expect(EffectIds.comesOnce.id, 'once');
    expect(EffectIds.aBurst.id, 'burst');
  });

  test('a broken list entry is left out with a note, the rest stays', () {
    final catalog = lookCatalogOf({
      'effects.json': jsonEncode({
        'format': lookFormat,
        'version': lookVersion,
        'categories': <Object>[],
        'definitions': <Object>[],
        'forms': [
          {'id': 'Burst!'},
          {
            'id': 'burst',
            'default': 'goo',
            'labels': {'de': 'Schwall', 'en': 'Burst'},
            'writerHint': 'blows outward once',
            'lasting': false,
          },
        ],
        'materials': [
          7,
          {
            'id': 'slime',
            'labels': {'de': 'Schleim', 'en': 'Slime'},
            'writerHint': 'a swamp',
            'cells': {
              'burst': {'is': 'swamp:burst'}
            },
          },
        ],
      }),
    });
    expect(catalog.effectForms.single.id, 'burst');
    expect(catalog.effectMaterials.single.id, 'slime');
    expect(
        catalog.notes,
        containsAll([
          'effects.json: form 0 is broken, skipped',
          'effects.json: material 0 is broken, skipped',
          'form burst: no material goo',
          'material slime: burst:slime is swamp:burst, which is not defined',
        ]));
    expect(catalog.definitions(DefinitionAxis.effect), isEmpty);
  });
}
