// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';
import 'package:kritzel_theater/features/stories/stories.dart' show LookIds;
import 'package:kritzel_theater/features/theater/effects/domain/effect_variants.dart';
import 'package:kritzel_theater/features/theater/effects/domain/scene_time.dart';
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart';
import 'package:kritzel_theater/features/theater/looks/domain/look_definition.dart';
import 'package:kritzel_theater/features/theater/looks/domain/look_values.dart';
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';

/// The theater's look definitions (plan scene-looks, T1; plan looks-spike's draft before):
/// every bundled file validates against `looks.v1.schema.json` and loads whole, every pick names
/// a known variant, every id the script's built-in fallbacks name exists, and the codec follows
/// ADR-0026 (unknown keys kept, newer files read, broken definitions skipped, unknown ids fall
/// back); sources merge with the bundled one authoritative.

const _schema = 'lib/features/theater/looks/data/schema/looks.v1.schema.json';

Map<String, String> _files() => {
      for (final f in lookFileNames)
        f: File('$lookAssetDir/$f').readAsStringSync(),
    };

String _file(int version, List<Object?> definitions) => jsonEncode({
      'format': lookFormat,
      'version': version,
      'definitions': definitions,
    });

Map<String, Object?> _mood(String id,
        [Map<String, Object?> extra = const {}]) =>
    {
      'id': id,
      'axis': 'mood',
      'labels': {'de': id, 'en': id},
      'writerHint': id,
      ...extra,
    };

final class _Source implements LookSource {
  _Source(this._files);

  final List<LookFile> _files;

  @override
  Future<List<LookFile>> files() async => _files;
}

void main() {
  test('every bundled file validates against the schema', () {
    final schema =
        JsonSchema.create(jsonDecode(File(_schema).readAsStringSync()));
    expect(schema.schemaVersion, SchemaVersion.draft2020_12);
    for (final MapEntry(:key, :value) in _files().entries) {
      final result = schema.validate(jsonDecode(value));
      expect(result.isValid, isTrue, reason: '$key: ${result.errors}');
    }
    // The schema refuses a broken definition (no labels) and a wrong colour.
    final bad = jsonDecode(_file(1, [
      {'id': 'x', 'axis': 'mood', 'writerHint': 'x'},
      _mood('y', {
        'grade': {'tint': 'red'}
      }),
    ]));
    expect(schema.validate(bad).errors, hasLength(greaterThanOrEqualTo(2)));
    // ADR-0026: an unknown key is no error.
    final extra = jsonDecode(_file(1, [
      _mood('z', {'sparkleOfTheFuture': 3})
    ]));
    expect(schema.validate(extra).isValid, isTrue);
  });

  test('the asset bundle serves the files (pubspec assets)', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final catalog = await loadLookCatalog([BundledLookSource(rootBundle)]);
    expect(catalog.notes, isEmpty);
    expect(catalog.ids(DefinitionAxis.weather), hasLength(8));
  });

  group('the bundled definitions', () {
    final catalog = lookCatalogOf(_files());

    test('load whole, without unknown keys or notes', () {
      expect(catalog.notes, isEmpty);
      expect(catalog.all.where((d) => d.unknownKeys.isNotEmpty), isEmpty);
      // Every time is a SceneTime (`darkRoom` since plan effects-round-2, T9).
      expect(catalog.ids(DefinitionAxis.time),
          [for (final t in SceneTime.values) t.name]);
      expect(catalog.ids(DefinitionAxis.season),
          ['none', 'winter', 'spring', 'summer', 'autumn']);
      expect(catalog.ids(DefinitionAxis.weather), hasLength(8));
      expect(catalog.ids(DefinitionAxis.mood), hasLength(9));
      // Every definition writes back as read.
      for (final name in lookFileNames) {
        final file = decodeLookFile(name, _files()[name]!)!;
        final again = decodeLookFile(name, encodeLookFile(file.definitions))!;
        expect([for (final d in again.definitions) d.json],
            [for (final d in file.definitions) d.json]);
      }
    });

    test('every id the script\'s fallbacks and migration name exists', () {
      for (final (axis, id) in [
        (DefinitionAxis.weather, LookIds.neutralWeather),
        (DefinitionAxis.weather, LookIds.sunny),
        (DefinitionAxis.weather, LookIds.clear),
        (DefinitionAxis.weather, LookIds.cloudy),
        (DefinitionAxis.weather, LookIds.rainy),
        (DefinitionAxis.weather, LookIds.snowy),
        (DefinitionAxis.weather, LookIds.foggy),
        (DefinitionAxis.season, LookIds.noSeason),
        (DefinitionAxis.time, LookIds.day),
        (DefinitionAxis.time, LookIds.night),
        (DefinitionAxis.mood, LookIds.noMood),
        (DefinitionAxis.mood, LookIds.cheerful),
        (DefinitionAxis.mood, LookIds.exciting),
        (DefinitionAxis.mood, LookIds.calm),
        (DefinitionAxis.mood, LookIds.spooky),
      ]) {
        expect(catalog.find(axis, id.id), isNotNull, reason: '$axis ${id.id}');
      }
      for (final MapEntry(key: axis, value: id) in neutralIds.entries) {
        expect(catalog.find(axis, id), isNotNull, reason: '$axis $id');
      }
      expect(catalog.find(DefinitionAxis.variant, 'glow.${LookIds.warm.id}'),
          isNotNull);
    });

    test('every pick names a variant of its renderer; one default each', () {
      for (final d in catalog.all) {
        final picks = (d.json['variants'] as Map?) ?? const {};
        for (final MapEntry(:key, :value) in picks.entries) {
          final v = catalog.find(DefinitionAxis.variant, value as String);
          expect(v, isNotNull, reason: '${d.id} picks $value');
          expect(v!.renderer, key, reason: '${d.id} picks $value for $key');
        }
      }
      for (final r in variantRenderers) {
        final defaults = [
          for (final id in catalog.variantIds(r))
            if (catalog.find(DefinitionAxis.variant, id)!.isDefault) id
        ];
        expect(defaults, hasLength(1), reason: r);
        for (final id in catalog.variantIds(r)) {
          expect(id, startsWith('$r.'));
        }
      }
      // The owner: "the default should look more diagonal and scary".
      expect(catalog.defaultVariant('lightning'), 'lightning.diagonal');
    });

    test('every scary variant names a gentle one of its renderer', () {
      final scary = [
        for (final d in catalog.all)
          if (d.scary) d
      ];
      expect(scary, isNotEmpty);
      for (final d in scary) {
        final gentle = catalog.find(DefinitionAxis.variant, d.gentle ?? '');
        expect(gentle, isNotNull, reason: d.id);
        expect(gentle!.scary, isFalse);
        expect(gentle.renderer, d.renderer);
      }
    });

    test('every glow hint has a glow variant', () {
      for (final hint in GlowHint.values) {
        expect(catalog.find(DefinitionAxis.variant, 'glow.${hint.name}'),
            isNotNull,
            reason: hint.name);
      }
    });

    test('every story tone has a mood look', () {
      final tones = {
        for (final id in catalog.ids(DefinitionAxis.mood))
          ...catalog.mood(id).tones
      };
      expect(tones, {
        'funny',
        'exciting',
        'calm',
        'spooky',
        'sadHopeful',
        'serious',
        'dreamy',
        'unbearablyBoring'
      });
    });

    test('the looks read as their types', () {
      expect(catalog.time('night').look.night, 1);
      expect(catalog.time('sunset').look.light.side, TimeLightSide.right);
      expect(catalog.mood('boring').style.glow.core, 1);
      expect(catalog.weather('stormy', night: false).thunder, isTrue);
      expect(catalog.weather('foggy', night: true).fog, 0.45);
      expect(
          catalog
              .lightningOf(
                  catalog.find(DefinitionAxis.variant, 'lightning.forked'))
              .branches,
          3);
      expect(catalog.wash('wash.sunsetSky')!.colours, hasLength(3));
      expect(
          catalog.particles('particles.spriteConfetti')!.shape.name, 'sprite');
    });

    test('a moon variant leaves the sun\'s glow alone', () {
      final b = skyBodiesOf([
        bodiesOf(catalog.find(DefinitionAxis.variant, 'sun.bright')),
        bodiesOf(catalog.find(DefinitionAxis.variant, 'moon.lame')),
      ]);
      expect(b.glowOf(sun: true), 1.15);
      expect(b.glowOf(sun: false), 0.5);
      final boring = skyBodiesOf([
        bodiesOf(catalog.find(DefinitionAxis.variant, 'sun.bright')),
        catalog.mood('boring').bodies,
      ]);
      expect(boring.glowOf(sun: true), closeTo(0.6 * 1.15, 1e-9));
    });

    test('an unknown id falls back to the axis\'s neutral entry', () {
      expect(
          catalog.resolve(DefinitionAxis.weather, 'volcanic')!.id, 'neutral');
      expect(catalog.resolve(DefinitionAxis.mood, 'grumpy')!.id, 'none');
      expect(catalog.time('midnightSun').look.night, 0);
      expect(
          catalog.variant('clouds', 'clouds.candyfloss')!.id, 'clouds.fluffy');
      expect(
          catalog.variant('clouds', 'lightning.forked')!.id, 'clouds.fluffy');
      expect(catalog.wash('wash.unknown'), isNull);
    });
  });

  group('ADR-0026', () {
    test('an unknown key is kept with its definition and noted', () {
      final catalog = lookCatalogOf({
        'moods.json': _file(1, [
          _mood('glittery', {'sparkleOfTheFuture': 3})
        ])
      });
      final d = catalog.find(DefinitionAxis.mood, 'glittery')!;
      expect(d.unknownKeys, ['sparkleOfTheFuture']);
      expect(d.json['sparkleOfTheFuture'], 3);
      expect(catalog.notes.single, contains('unknown keys'));
      expect(jsonDecode(encodeLookFile([d])),
          containsPair('definitions', [d.json]));
    });

    test(
        'a time that still carries the corner sky and the light\'s spread loads '
        'without a report (plan lights-quick-wins, Decision 5)', () {
      final catalog = lookCatalogOf({
        'times.json': _file(1, [
          {
            'id': 'sunset',
            'axis': 'time',
            'labels': {'de': 'Abend', 'en': 'Sunset'},
            'writerHint': 'sunset',
            'night': 0.2,
            'corner': {'sun': true, 'moon': false},
            'light': {'side': 'right', 'strength': 0.5, 'spreadDeg': 30},
          }
        ])
      });
      final d = catalog.find(DefinitionAxis.time, 'sunset')!;
      expect(d.unknownKeys, isEmpty);
      expect(catalog.notes, isEmpty);
      expect(d.json['corner'], {'sun': true, 'moon': false});
      final values = timeValues(d);
      expect(values.look.light.side, TimeLightSide.right);
      expect(values.look.light.strength, 0.5);
    });

    test('a newer file is read as far as understood', () {
      final catalog = lookCatalogOf({
        'moods.json': _file(3, [
          _mood('newer', {
            'grade': {'saturation': 1.2, 'hueShift': 20},
            'motion': 'dizzy',
          })
        ])
      });
      expect(catalog.mood('newer').style.grade.saturation, 1.2);
      // An unknown closed value takes its fallback (rule 5).
      expect(catalog.mood('newer').motion.name, 'cheerful');
      expect(catalog.notes.single, contains('newer'));
    });

    test('a broken definition is skipped, the rest load', () {
      final catalog = lookCatalogOf({
        'moods.json': _file(1, [
          {'id': 'noLabels', 'axis': 'mood', 'writerHint': 'x'},
          _mood('wrongType', {
            'grade': {'saturation': 'lots'}
          }),
          _mood('outOfRange', {
            'grade': {'tintAmount': 0.9}
          }),
          {
            'id': 'shader.fire',
            'axis': 'variant',
            'renderer': 'flamethrower',
            'labels': {'de': 'x', 'en': 'x'},
            'writerHint': 'x',
          },
          _mood('fine'),
          _mood('fine'),
        ]),
        'broken.json': '{not json',
        'other.json': '{"format": "something else", "version": 1}',
      });
      expect(catalog.ids(DefinitionAxis.mood), ['fine']);
      expect(catalog.ids(DefinitionAxis.variant), isEmpty);
      expect(catalog.notes, hasLength(7));
    });

    test('the first source is authoritative, later ones add ids', () async {
      LookFile file(String hint, List<String> ids) => decodeLookFile(
          'moods.json',
          _file(1, [
            for (final id in ids) {..._mood(id), 'writerHint': hint}
          ]))!;
      final catalog = await loadLookCatalog([
        _Source([
          file('built in', ['calm'])
        ]),
        _Source([
          file('uploaded', ['calm', 'sparkly'])
        ]),
      ]);
      expect(catalog.ids(DefinitionAxis.mood), ['calm', 'sparkly']);
      expect(catalog.find(DefinitionAxis.mood, 'calm')!.writerHint, 'built in');
      expect(catalog.notes.single, contains('not replaced'));
    });

    test('a failing source adds nothing but a note', () async {
      final catalog = await loadLookCatalog([_Failing()]);
      expect(catalog.all, isEmpty);
      expect(catalog.notes.single, contains('the source failed'));
      expect(catalog.time('night').look.night, 0); // the built-in neutral day
    });
  });
}

final class _Failing implements LookSource {
  @override
  Future<List<LookFile>> files() async => throw StateError('gone');
}
