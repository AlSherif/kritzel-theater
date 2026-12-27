// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';
import 'package:kritzel_theater/features/stories/stories.dart' show LookIds;
import 'package:kritzel_theater/features/theater/effects/domain/effect_variants.dart';
import 'package:kritzel_theater/features/theater/effects/domain/kelvin.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart';
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart';
import 'package:kritzel_theater/features/theater/looks/domain/look_definition.dart';
import 'package:kritzel_theater/features/theater/looks/domain/look_values.dart';
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';

/// The theater's look definitions (plan scene-looks, T1; plan looks-spike's draft before; plan
/// light-rig: version 2, times and weathers as rig definitions): every bundled file validates
/// against `looks.v2.schema.json` and loads whole, every pick names a known variant, every id the
/// script's built-in fallbacks name exists, a version 1 file loads through the mapping, and the
/// codec follows ADR-0026 (unknown keys kept, newer files read, broken definitions skipped,
/// unknown ids fall back); sources merge with the bundled one authoritative.

const _schema = 'lib/features/theater/looks/data/schema/looks.v2.schema.json';
const _schemaV1 = 'lib/features/theater/looks/data/schema/looks.v1.schema.json';

/// The bundled times and weathers as they were at version 1 (before plan light-rig).
Map<String, String> _v1Files() => {
      for (final f in ['times.json', 'weathers.json'])
        f: File('test/fixtures/looks/${f.replaceAll('.json', '.v1.json')}')
            .readAsStringSync(),
    };

double _ambient(LookCatalog c, String time) =>
    rigOf(c.time(time).look, WeatherLook.clear, strength: NightStrength.normal)
        .ambientLuminance;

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
    // A time needs its ambient (or an alias, or a version 1 night); a key's arc stays in range.
    final badTime = jsonDecode(_file(2, [
      {
        'id': 't',
        'axis': 'time',
        'labels': {'de': 't', 'en': 't'},
        'writerHint': 't',
        'key': {'kelvin': 5600, 'strength': 0.2, 'arc': 400},
      }
    ]));
    expect(schema.validate(badTime).errors, isNotEmpty);
  });

  test('the version 1 fixtures validate against the version 1 schema', () {
    final schema =
        JsonSchema.create(jsonDecode(File(_schemaV1).readAsStringSync()));
    for (final MapEntry(:key, :value) in _v1Files().entries) {
      final result = schema.validate(jsonDecode(value));
      expect(result.isValid, isTrue, reason: '$key: ${result.errors}');
    }
  });

  group('version 1 (plan light-rig, T2)', () {
    final v1 = lookCatalogOf(_v1Files());
    final v2 = lookCatalogOf(_files());

    test('a version 1 file loads through the mapping, with a note', () {
      expect(v1.ids(DefinitionAxis.time),
          ['day', 'sunrise', 'sunset', 'night', 'moonlitNight', 'darkRoom']);
      expect(v1.ids(DefinitionAxis.weather), hasLength(8));
      expect(v1.notes, isNotEmpty);
      expect(v1.notes.every((n) => n.contains('version 1 mapping')), isTrue);
      expect(v1.time('sunset').look.key.arc, greaterThan(150));
      expect(v1.time('sunrise').look.key.arc, lessThan(30));
      expect(v1.time('moonlitNight').look.key.moon, isTrue);
      expect(v1.time('night').look.isNight, isTrue);
      expect(v1.weather('foggy', night: false).rig.fogTop, greaterThan(0));
      expect(v1.weather('stormy', night: false).rig.keyMul, lessThan(0.5));
    });

    test(
        'the file\'s version decides the reading, not the keys: a version 2 '
        'weather with only fog and a time with only a key load as version 2',
        () {
      final catalog = lookCatalogOf({
        'weathers.json': _file(2, [
          {
            'id': 'misty',
            'axis': 'weather',
            'labels': {'de': 'Dunstig', 'en': 'Misty'},
            'writerHint': 'misty',
            'fog': {'top': 0.3, 'bottom': 0.1},
            'saturation': 0.8,
          }
        ]),
        'times.json': _file(2, [
          {
            'id': 'lateMorning',
            'axis': 'time',
            'labels': {'de': 'Später Morgen', 'en': 'Late morning'},
            'writerHint': 'late morning',
            'key': {'strength': 0.4, 'arc': 60},
          }
        ]),
      });
      expect(catalog.notes, isEmpty);
      final misty = catalog.weather('misty', night: false).rig;
      expect(misty.fogTop, 0.3);
      expect(misty.saturation, 0.8);
      final late = catalog.time('lateMorning').look;
      expect(late.key.arc, 60);
      expect(late.key.strength, 0.4);
    });

    test('each version 1 time\'s ambient is within 0.05 of version 2\'s', () {
      for (final id in v1.ids(DefinitionAxis.time)) {
        expect(_ambient(v1, id), closeTo(_ambient(v2, id), 0.05), reason: id);
      }
    });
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
      // The times of the rig (plan light-rig): the day's eleven, the dark room, the aliases.
      expect(catalog.ids(DefinitionAxis.time), [
        'day',
        'dawn',
        'sunrise',
        'morning',
        'noon',
        'afternoon',
        'goldenHour',
        'sunset',
        'blueHour',
        'dusk',
        'night',
        'moonlitNight',
        'darkRoom',
        'pitchBlack',
      ]);
      // The seven new times wait for plan 8's live check (Decision 9).
      expect([
        for (final d in catalog.definitions(DefinitionAxis.time))
          if (!d.offered) d.id
      ], [
        'dawn',
        'morning',
        'noon',
        'afternoon',
        'goldenHour',
        'blueHour',
        'dusk',
        'pitchBlack',
      ]);
      expect([
        for (final t in catalog.timesOfDay) t.id
      ], [
        'dawn',
        'morning',
        'noon',
        'afternoon',
        'goldenHour',
        'sunset',
        'blueHour',
        'dusk',
        'night',
      ]);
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
        // A scary time (pitch black, plan light-sources-and-shapes) names a gentle time.
        final gentle = catalog.find(d.axis, d.gentle ?? '');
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
      expect(catalog.time('night').look.isNight, isTrue);
      expect(catalog.time('sunset').look.key.arc, 175);
      expect(catalog.time('day').id, 'noon');
      expect(catalog.time('day').look.key, catalog.time('noon').look.key);
      expect(catalog.time('sunrise').id, 'dawn');
      expect(catalog.time('sunrise').look.key.arc, 6);
      expect(catalog.time('sunrise').look.sky, catalog.time('dawn').look.sky);
      expect(catalog.time('darkRoom').look.hasSky, isFalse);
      expect(catalog.mood('boring').style.glow.core, 1);
      expect(catalog.weather('stormy', night: false).thunder, isTrue);
      final foggy = catalog.weather('foggy', night: true).rig;
      expect(foggy.fogTop, 0.42);
      expect(foggy.fogBottom, 0.16);
      expect(foggy.shadows, RigShadows.none);
      expect(
          catalog.weather('snowy', night: false).rig.shadows, RigShadows.soft);
      expect(catalog.weather('sunny', night: false).rig.glow, 0xFFFFEFD0);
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
      expect(catalog.time('midnightSun').id, 'noon');
      expect(catalog.time('midnightSun').look.isNight, isFalse);
      expect(
          catalog.variant('clouds', 'clouds.candyfloss')!.id, 'clouds.fluffy');
      expect(
          catalog.variant('clouds', 'lightning.forked')!.id, 'clouds.fluffy');
      expect(catalog.wash('wash.unknown'), isNull);
    });
  });

  group('the tables of plan light-rig', () {
    final catalog = lookCatalogOf(_files());

    test('the eleven times', () {
      int? k(int? kelvin) => kelvin == null ? null : kelvinColour(kelvin * 1.0);
      final table = <String, (int, int, int?, double, double, int?, double?)>{
        'dawn': (0xFF8B9AD2, 0xFFF0C4BC, k(2400), 0.16, 3, 0xFFFFB59A, 0),
        'morning': (
          0xFFBFD3F2,
          0xFFF6EAD6,
          k(4000),
          0.30,
          28,
          0xFFFFE2B8,
          0.12
        ),
        'noon': (0xFFDDE6F5, 0xFFF0EEE6, k(5600), 0.16, 90, null, 0.25),
        'afternoon': (
          0xFFC9D8F0,
          0xFFF4E9D4,
          k(4800),
          0.30,
          142,
          0xFFFFE6C2,
          0.38
        ),
        'goldenHour': (
          0xFFA9B4E0,
          0xFFF2D6AE,
          k(3400),
          0.50,
          168,
          0xFFFFC98A,
          0.5
        ),
        'sunset': (
          0xFF7C78C2,
          0xFFEBA98A,
          k(2300),
          0.50,
          175,
          0xFFFFA15C,
          0.58
        ),
        'blueHour': (0xFF566FC0, 0xFF8B93D2, null, 0, 184, 0xFFF08C8C, 0.66),
        'dusk': (0xFF3D4C8C, 0xFF6C649E, null, 0, 190, null, 0.74),
        'night': (0xFF2B3870, 0xFF3A4A84, null, 0, 200, null, 0.86),
        'moonlitNight': (
          0xFF2F3F7A,
          0xFF40548F,
          0xFFC9D9FF,
          0.34,
          40,
          0xFFB9CCFF,
          0.86
        ),
        'darkRoom': (0xFF2A2733, 0xFF34303C, null, 0, 90, null, null),
      };
      for (final MapEntry(key: id, value: row) in table.entries) {
        final (sky, ground, colour, strength, arc, glow, order) = row;
        final t = catalog.time(id);
        expect(t.id, id);
        expect(t.look.sky, sky, reason: id);
        expect(t.look.ground, ground, reason: id);
        if (colour != null) expect(t.look.key.colour, colour, reason: id);
        expect(t.look.key.strength, strength, reason: id);
        expect(t.look.key.arc, arc, reason: id);
        expect(t.look.glow, glow, reason: id);
        expect(t.look.order, order, reason: id);
      }
      expect(catalog.time('moonlitNight').look.key.moon, isTrue);
      expect(catalog.time('darkRoom').look.hasSky, isFalse);
      for (final id in ['night', 'moonlitNight', 'darkRoom']) {
        expect(catalog.time(id).look.isNight, isTrue, reason: id);
      }
    });

    test('the eight weathers', () {
      final table =
          <String, (int, double, double, double, RigShadows, double, double)>{
        'clear': (0xFFFFFFFF, 1, 1, 1, RigShadows.real, 0, 0),
        'sunny': (0xFFFFFFFF, 1.15, 1.1, 1.04, RigShadows.real, 0, 0),
        'cloudy': (0xFFD3D9E1, 0.15, 0.78, 0.92, RigShadows.none, 0, 0.15),
        'foggy': (0xFFE3E6EA, 0.3, 0.62, 0.8, RigShadows.none, 0.42, 0),
        'rainy': (0xFFB2BCCB, 0, 0.7, 0.95, RigShadows.none, 0, 0.25),
        'stormy': (0xFF7C879C, 0, 0.6, 1.05, RigShadows.none, 0, 0.5),
        'snowy': (0xFFEAF0F8, 0.6, 0.85, 0.95, RigShadows.soft, 0, 0.08),
      };
      for (final MapEntry(key: id, value: row) in table.entries) {
        final (ambient, key, saturation, contrast, shadows, fog, band) = row;
        final w = catalog.weather(id, night: false);
        expect(w.neutral, isFalse, reason: id);
        expect(w.rig.ambientMul, ambient, reason: id);
        expect(w.rig.keyMul, key, reason: id);
        expect(w.rig.saturation, saturation, reason: id);
        expect(w.rig.contrast, contrast, reason: id);
        expect(w.rig.shadows, shadows, reason: id);
        expect(w.rig.fogTop, fog, reason: id);
        expect(w.rig.skyBand, band, reason: id);
      }
      expect(catalog.weather('snowy', night: false).rig.groundMul, 1.06);
      expect(catalog.weather('foggy', night: false).rig.fog, 0xFFDADFE4);
      expect(catalog.weather('neutral', night: false).neutral, isTrue);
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
      // Only the note that version 1 is read through the mapping (plan light-rig).
      expect(catalog.notes.single, contains('version 1 mapping'));
      expect(d.json['corner'], {'sun': true, 'moon': false});
      final values = timeValues(d);
      expect(values.look.key.arc, greaterThan(150), reason: 'from the right');
      expect(values.look.key.strength, greaterThan(0));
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
      expect(catalog.time('night').look.isNight,
          isFalse); // the built-in neutral day
    });
  });
}

final class _Failing implements LookSource {
  @override
  Future<List<LookFile>> files() async => throw StateError('gone');
}
