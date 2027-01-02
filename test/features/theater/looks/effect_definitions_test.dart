// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    show EffectId, LookId, resolveEffect, ResolvedHow, StageEffectStep;
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart';
import 'package:kritzel_theater/features/theater/looks/domain/effect_definitions.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';

/// The effect definitions (plan effects-round-2, T7; ADR-0030): `effects.json` and the times'
/// state tags load without notes and form one vocabulary: ids well formed and unique, every
/// parent and category there, every alias naming one id per language, each category's default
/// defined, every state naming a time, every declared setting read by a renderer of its parts,
/// every detail naming a declared setting or a variant, the tint rules covering every preset.
LookCatalog _catalog() => lookCatalogOf({
      for (final f in lookFileNames)
        f: File('$lookAssetDir/$f').readAsStringSync(),
    });

void main() {
  final catalog = _catalog();
  final vocabulary = catalog.effects;
  final effects = catalog.definitions(DefinitionAxis.effect);

  test('the shipped files load without notes', () {
    expect(catalog.notes, isEmpty);
    expect(effects, isNotEmpty);
    expect(catalog.effectCategories.map((c) => c.id), [
      'weather',
      'light',
      'transition',
      'magic',
      'figure',
      'shadow',
      'time',
      'dark',
      'fire',
      'dust',
      'smoke',
      'sparks',
      'impact',
      'trail',
      'lasting',
      'once',
      'burst',
    ]);
  });

  test('every id is well formed and unique, its parent and category there', () {
    final ids = [for (final e in vocabulary.entries) e.id.id];
    expect(ids.toSet(), hasLength(ids.length));
    for (final e in vocabulary.entries) {
      expect(e.id.wellFormed, isTrue, reason: e.id.id);
      expect(vocabulary.category(e.id.category), isNotNull, reason: e.id.id);
      final parent = e.id.parent;
      if (parent != null &&
          !catalog.effectCategories
              .firstWhere((c) => c.id == e.id.category)
              .states) {
        expect(vocabulary.entry(parent), isNotNull, reason: e.id.id);
      }
    }
  });

  test('every alias names one id per language', () {
    for (final lang in ['en', 'de']) {
      final named = <String, String>{};
      for (final e in vocabulary.entries) {
        for (final alias in e.aliases[lang] ?? const <String>[]) {
          final before = named[alias];
          expect(before == null || before == e.id.id, isTrue,
              reason: '"$alias" ($lang) names $before and ${e.id.id}');
          named[alias] = e.id.id;
        }
      }
    }
  });

  test('a burst here is a burst for the script, with the same length', () {
    // The pure timeline knows the bursts by id (StageEffectStep.burstLengths).
    for (final e in vocabulary.entries) {
      final d = catalog.find(DefinitionAxis.effect, e.id.id);
      if (d == null || e.id.category == 'figure') continue;
      if (catalog
          .effectPartsOf(e.id)
          .any((p) => p['renderer'] == 'timeChange')) {
        continue;
      }
      final step = StageEffectStep(e.id);
      expect(StageEffectStep.isBurstEffect(e.id), d.json['lasting'] == false,
          reason: e.id.id);
      if (d.json['lasting'] == false) {
        expect(step.stepDuration.inMilliseconds,
            ((d.json['seconds'] as num) * 1000).round(),
            reason: e.id.id);
      }
    }
  });

  test(
      'fire, dust, smoke, sparks, impacts and trails resolve by their words '
      '(plan effect-looks)', () {
    String? idOf(String text) => resolveEffect(text, vocabulary)?.entry?.id.id;
    for (final (words, id) in [
      ('fire', 'fire'),
      ('burning', 'fire'),
      ('in flammen', 'fire'),
      ('breathes fire', 'fire:breath'),
      ('Feueratem', 'fire:breath'),
      ('drachenfeuer', 'fire:breath'),
      ('fireball', 'fire:burst'),
      ('stichflamme', 'fire:burst'),
      ('staubwolke', 'dust'),
      ('dust cloud', 'dust'),
      ('rauchwolke', 'smoke'),
      ('smoke rises', 'smoke'),
      ('funkenregen', 'sparks'),
      ('crash', 'impact'),
      ('zusammenstoß', 'impact'),
      ('swords clash', 'impact:sparks'),
      ('trail of dust', 'trail:dust'),
      ('Funkenspur', 'trail:sparks'),
      ('rauchfahne', 'trail:smoke'),
      ('rocket flames', 'trail:fire'),
      // What a light is called stays a light.
      ('campfire', 'light:fire'),
      ('lagerfeuer', 'light:fire'),
    ]) {
      expect(idOf(words), id, reason: words);
    }
    final big = resolveEffect('fire big sparks smoke', vocabulary)!;
    expect(big.entry!.id.id, 'fire');
    expect(big.settings.word('size'), 'big');
    expect(big.settings.word('sparks'), 'on');
    expect(big.settings.word('smoke'), 'on');
    expect(resolveEffect('fire:breath left', vocabulary)!.settings.word('to'),
        'left');
  });

  test('the writer is not offered them yet: its words mean what they meant',
      () {
    final offered = catalog.writerEffects;
    const fresh = {
      'fire', 'dust', 'smoke', 'sparks', 'impact', 'trail', //
      'lasting', 'once', 'burst',
    };
    expect(offered.categories.map((c) => c.id).toSet().intersection(fresh),
        isEmpty);
    expect(
        offered.entries.map((e) => e.id.category).toSet().intersection(fresh),
        isEmpty);
    for (final word in ['fire', 'feuer', 'campfire']) {
      expect(resolveEffect(word, offered)!.entry!.id.id, 'light:fire',
          reason: word);
    }
  });

  test('each category has a default that exists', () {
    for (final c in vocabulary.categories) {
      expect(vocabulary.entry(c.defaultId), isNotNull, reason: c.id);
    }
  });

  test('every state names a time that exists; the times carry their tags', () {
    final states = [
      for (final e in vocabulary.entries)
        if (e.isState) e
    ];
    expect(
        states.map((e) => e.id.id),
        containsAll([
          'time:day',
          'time:morning',
          'time:evening',
          'time:night',
          'time:moonlit-night',
          'dark:night',
          'dark:room',
        ]));
    for (final e in states) {
      expect(catalog.find(DefinitionAxis.time, e.state!.id), isNotNull,
          reason: e.id.id);
    }
    expect(vocabulary.entry(const EffectId('dark:room'))!.state,
        const LookId('darkRoom'));
    expect(vocabulary.entry(const EffectId('time:evening'))!.state,
        const LookId('sunset'));
    // The words of a state resolve to it.
    expect(resolveEffect('dunkler Keller', vocabulary)!.entry!.id,
        const EffectId('dark:room'));
    expect(resolveEffect('evening', vocabulary)!.entry!.id,
        const EffectId('time:evening'));
  });

  test('every declared setting is read by a renderer of its parts', () {
    for (final d in effects) {
      final parts = catalog.effectPartsOf(EffectId(d.id));
      final read = {
        for (final part in parts) ...effectRenderers[part['renderer']]!,
      };
      final declared = (d.json['settings'] as Map?)?.keys ?? const [];
      for (final name in declared) {
        expect(read, contains(name), reason: '${d.id} declares $name');
      }
    }
  });

  test('every effect plays something; figure effects move a figure', () {
    for (final d in effects) {
      final parts = catalog.effectPartsOf(EffectId(d.id));
      expect(parts, isNotEmpty, reason: d.id);
      for (final part in parts) {
        final variant = part['variant'];
        if (variant is String) {
          expect(catalog.find(DefinitionAxis.variant, variant), isNotNull,
              reason: '${d.id}: $variant');
        }
        final preset = part['preset'];
        if (preset is String) {
          expect(catalog.particles(preset), isNotNull,
              reason: '${d.id}: $preset');
        }
      }
    }
  });

  test('every detail names a declared setting value or a variant', () {
    for (final e in vocabulary.entries) {
      final specs = {
        for (final a in vocabulary.lineage(e.id).reversed) ...a.settings,
      };
      for (final MapEntry(key: word, value: detail) in e.details.entries) {
        expect(
            detail.settings.isNotEmpty ||
                detail.variant != null ||
                detail.strength != null,
            isTrue,
            reason: '${e.id.id}: $word');
        if (detail.variant case final v?) {
          expect(catalog.find(DefinitionAxis.variant, v.id), isNotNull,
              reason: '${e.id.id}: $word → $v');
        }
        for (final MapEntry(:key, :value) in detail.settings.entries) {
          if (effectStepFields.contains(key)) continue;
          expect(specs[key], isNotNull, reason: '${e.id.id}: $word → $key');
          if (specs[key]!.values.isNotEmpty) {
            expect(specs[key]!.values, contains(value),
                reason: '${e.id.id}: $word → $key:$value');
          }
        }
      }
    }
  });

  test('the tint rules cover every preset and have no warm default', () {
    final rules = catalog.tintRules;
    expect(rules, isNotEmpty);
    // Plan light-sources-and-shapes: a light no rule fits plays a bare light's neutral white.
    expect(rules.where((r) => (r['when'] as Map).isEmpty), isEmpty,
        reason: 'no rule that always fits');
    final light = vocabulary.entry(const EffectId('light'))!;
    final tints = {...light.settings['tint']!.values, 'glow'};
    for (final rule in rules) {
      expect(tints, contains(rule['tint']), reason: '$rule');
    }
    final presets = {
      for (final rule in rules)
        if ((rule['when'] as Map)['preset'] case final String p) p,
    };
    // A preset with a source in the source table plays its Kelvin (plan
    // light-sources-and-shapes); the others need a rule.
    for (final e in vocabulary.children(const EffectId('light'))) {
      if (e.id.id == 'light:warm') continue;
      final word = e.id.segments[1];
      if (word != 'sun' &&
          word != 'magic' &&
          catalog.lightSources.containsKey(word)) {
        continue;
      }
      expect(presets, contains(e.id.id), reason: e.id.id);
    }
  });

  test('the new variants and particle presets are there', () {
    for (final id in [
      'glow.yellow',
      'glow.orange',
      'glow.colourful',
      'glow.cold',
      'rain.hail',
    ]) {
      expect(catalog.find(DefinitionAxis.variant, id), isNotNull, reason: id);
    }
    for (final id in [
      'particles.fireflies',
      'particles.confetti',
      'particles.risingStars',
    ]) {
      expect(catalog.particles(id), isNotNull, reason: id);
    }
    expect(catalog.find(DefinitionAxis.time, 'darkRoom'), isNotNull);
  });

  test('a storm and its children resolve; a sandstorm plays as a storm', () {
    expect(resolveEffect('weather:storm:rain:lightning', vocabulary)!.entry!.id,
        const EffectId('weather:storm:rain'));
    final sand = resolveEffect('weather:sandstorm', vocabulary)!;
    expect(sand.entry!.id, const EffectId('weather:storm'));
    expect(sand.how, isNot(ResolvedHow.unknownCategory));
    expect(
        catalog
            .effectPartsOf(const EffectId('weather:storm:thunder'))
            .map((p) => p['renderer']),
        containsAll(['wind', 'clouds', 'rain', 'thunder']));
  });

  test('the shadows resolve by their words (plan shadows)', () {
    EffectId idOf(String text) => resolveEffect(text, vocabulary)!.entry!.id;
    expect(idOf('a big shadow of the cat on the wall'),
        const EffectId('shadow:looming'));
    final bird = resolveEffect('shadow:passing bird', vocabulary)!;
    expect(bird.entry!.id, const EffectId('shadow:passing'));
    expect(bird.settings.word('shape'), 'bird');
    expect(idOf('Schatten huscht vorbei'), const EffectId('shadow:passing'));
    expect(idOf('the vampire has no shadow'), const EffectId('shadow:none'));
    expect(idOf('ohne Schatten'), const EffectId('shadow:none'));
    final huge = resolveEffect('shadow:looming:huge', vocabulary)!;
    expect(huge.entry!.id, const EffectId('shadow:looming'));
    expect(huge.settings.word('size'), 'huge');
    final long = resolveEffect('long shadows', vocabulary)!;
    expect(long.entry!.id, const EffectId('shadow:cast'));
    expect(
        resolveEffect('shadow:cast long', vocabulary)!.settings.word('length'),
        'long');
    expect(idOf('Schattenriss'), const EffectId('shadow:looming'));
    // The category's default stays the shadow area; passing is a burst.
    expect(idOf('shadow'), const EffectId('shadow:area'));
    expect(
        catalog.find(DefinitionAxis.effect, 'shadow:passing')!.json['lasting'],
        isFalse);
    expect(catalog.effectPartsOf(const EffectId('shadow:none')).single['off'],
        isTrue);
  });

  test('the codec skips an unknown renderer and notes a missing parent', () {
    final text = jsonEncode({
      'format': lookFormat,
      'version': 1,
      'categories': [
        {
          'id': 'magic',
          'labels': {'de': 'Zauber', 'en': 'Magic'},
          'default': 'magic:glitter',
        },
        {'id': 'Broken', 'labels': {}, 'default': 'x'},
      ],
      'definitions': [
        {
          'id': 'magic:glitter',
          'axis': 'effect',
          'labels': {'de': 'Glitzer', 'en': 'Glitter'},
          'writerHint': 'Glitter.',
          'plays': [
            {'renderer': 'hologram'}
          ],
        },
        {
          'id': 'magic:dust:gold',
          'axis': 'effect',
          'labels': {'de': 'Goldstaub', 'en': 'Gold dust'},
          'writerHint': 'Gold dust.',
          'plays': [
            {'renderer': 'sparkle'}
          ],
        },
      ],
    });
    final notes = <String>[];
    final file = decodeLookFile('effects.json', text, notes: notes)!;
    expect(file.categories.map((c) => c.id), ['magic']);
    expect(file.definitions.map((d) => d.id), ['magic:dust:gold']);
    expect(file.notes.join('\n'), contains('hologram'));
    expect(file.notes.join('\n'), contains('category 1 is broken'));
    final merged = LookCatalog.merge([
      [file]
    ]);
    expect(merged.notes.join('\n'),
        contains('effect magic:dust:gold: its parent magic:dust'));
  });
}
