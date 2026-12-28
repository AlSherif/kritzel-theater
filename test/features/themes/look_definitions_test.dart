// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';
import 'package:kritzel_theater/features/themes/definitions/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

const _dir = 'assets/themes';
const _schema =
    'lib/features/themes/definitions/data/schema/themes.v1.schema.json';

Map<String, String> _bundledTexts() => {
      for (final name in ['themes.json', 'media.json', 'presets.json'])
        name: File('$_dir/$name').readAsStringSync(),
    };

/// [texts] with the definitions of [file] changed by [change].
Map<String, String> _edit(Map<String, String> texts, String file,
    void Function(List<Map<String, Object?>> definitions) change) {
  final json = jsonDecode(texts[file]!) as Map<String, Object?>;
  final defs = [
    for (final d in json['definitions']! as List)
      Map<String, Object?>.from(d as Map)
  ];
  change(defs);
  return {
    ...texts,
    file: jsonEncode({...json, 'definitions': defs})
  };
}

void main() {
  test(
      'the bundled files load: four presets, three themes, five media, no problem',
      () {
    final catalog = lookCatalogOf(_bundledTexts());
    expect(catalog.problems, isEmpty);
    expect(catalog.presets.map((p) => p.id), [
      PresetId.little,
      PresetId.kids,
      PresetId.teens,
      PresetId.grown,
    ]);
    expect(catalog.themes.map((t) => t.id),
        ['zeichenblock', 'bilderbuch', 'nachtmarker']);
    expect(catalog.media.map((m) => m.id), [
      'fingerPaint',
      'colouredPencil',
      'graphiteLine',
      'graphiteShaded',
      'neon'
    ]);
    final kids = catalog.presetOrDefault(PresetId.kids);
    expect(kids.ground, 0xFFFBF8EF);
    expect(kids.palette.first, 0xFFD9432F);
    expect(kids.twoPasses, isTrue);
    expect(catalog.theme(kids.theme)!.shapes, ThemeShapes.paperStrips);
    expect(
        catalog.medium(kids.medium)!.renderer, MediumRenderer.colouredPencil);
    final grown = catalog.presetOrDefault(PresetId.grown);
    expect(grown.shadedMedium, 'graphiteShaded');
    expect(grown.readingFontFallbacks, ['ComingSoon']);
    expect(catalog.presetOrDefault(PresetId.teens).dark, isTrue);
    expect(catalog.theme('nachtmarker')!.settings['stickerRim'], 0.03);
  });

  test('the bundled kids preset is the built-in one', () {
    final kids = lookCatalogOf(_bundledTexts()).presetOrDefault(PresetId.kids);
    const b = builtInKidsPreset;
    expect([
      kids.names,
      kids.theme,
      kids.medium,
      kids.readingFont,
      kids.penFont,
      kids.iconForm
    ], [
      b.names,
      b.theme,
      b.medium,
      b.readingFont,
      b.penFont,
      b.iconForm
    ]);
    expect([
      kids.ground,
      kids.ink,
      kids.palette,
      kids.penWidth,
      kids.iconPace,
      kids.twoPasses
    ], [
      b.ground,
      b.ink,
      b.palette,
      b.penWidth,
      b.iconPace,
      b.twoPasses
    ]);
  });

  test('the bundled files follow the schema', () {
    final schema =
        JsonSchema.create(jsonDecode(File(_schema).readAsStringSync()));
    for (final MapEntry(:key, :value) in _bundledTexts().entries) {
      final result = schema.validate(jsonDecode(value));
      expect(result.isValid, isTrue, reason: '$key: ${result.errors}');
    }
  });

  test('BundledLookSource reads the same files from the asset bundle',
      () async {
    final catalog = await BundledLookSource(_FileBundle()).load();
    expect(catalog.problems, isEmpty);
    expect(catalog.presets, hasLength(4));
  });

  test('a missing file is a problem, and kids still stands', () async {
    final catalog =
        await BundledLookSource(_FileBundle(missing: 'presets.json')).load();
    expect(catalog.problems.first.file, 'presets.json');
    expect(catalog.presetOrDefault(PresetId.teens).id, PresetId.kids);
  });

  test('an unknown key is kept and ignored', () {
    final texts = _edit(_bundledTexts(), 'presets.json', (d) {
      d[2]['sparkles'] = {'count': 3};
    });
    final texts2 =
        _edit(texts, 'media.json', (d) => d[0]['future'] = 'wet-on-wet');
    final catalog = lookCatalogOf(texts2);
    expect(catalog.problems, isEmpty);
    expect(catalog.presetOrDefault(PresetId.teens).extras, {
      'sparkles': {'count': 3}
    });
    expect(catalog.medium('fingerPaint')!.extras, {'future': 'wet-on-wet'});
  });

  test(
      'a medium with an unknown renderer is skipped and reported, the rest load',
      () {
    final texts = _edit(_bundledTexts(), 'media.json', (d) {
      d.add({
        'id': 'watercolour',
        'names': {'en': 'Watercolour'},
        'renderer': 'watercolour',
      });
    });
    final catalog = lookCatalogOf(texts);
    expect(catalog.medium('watercolour'), isNull);
    expect(catalog.media, hasLength(5));
    expect(catalog.problems.single.toString(),
        'media.json (watercolour): unknown renderer "watercolour"; skipped');
  });

  test('a theme with an unknown shape language is skipped and reported', () {
    final texts = _edit(_bundledTexts(), 'themes.json', (d) {
      d.add({
        'id': 'chalkboard',
        'names': {'en': 'Chalkboard'},
        'shapes': 'chalkMarks',
        'ground': 'slate',
        'figureEdge': 'shadow',
        'screenChange': 'wipe',
      });
    });
    final catalog = lookCatalogOf(texts);
    expect(catalog.theme('chalkboard'), isNull);
    expect(catalog.problems.single.message, contains('unknown shape language'));
  });

  test(
      'a definition with a broken value is skipped and reported, the rest load',
      () {
    final texts = _edit(_bundledTexts(), 'presets.json', (d) {
      d[0]['ground'] = 'beige';
      d[2]['penWidth'] = -1;
    });
    final catalog = lookCatalogOf(texts);
    expect(catalog.presets.map((p) => p.id), [PresetId.kids, PresetId.grown]);
    expect(catalog.problems.map((p) => p.toString()), [
      'presets.json (little): "beige" is not a colour; skipped',
      'presets.json (teens): "penWidth" is not a positive number (-1); skipped',
    ]);
    expect(catalog.presetOrDefault(PresetId.little).id, PresetId.kids);
  });

  for (final (what, change) in [
    ('theme', (Map<String, Object?> p) => p['theme'] = 'chalkboard'),
    ('medium', (Map<String, Object?> p) => p['medium'] = 'watercolour'),
    (
      'shaded medium',
      (Map<String, Object?> p) => p['shadedMedium'] = 'charcoal'
    ),
    (
      'reading font',
      (Map<String, Object?> p) => p['readingFont'] = 'Comic Sans'
    ),
    ('pen font', (Map<String, Object?> p) => p['penFont'] = 'futura'),
  ]) {
    test('a preset that names a missing $what falls back to kids', () {
      final texts = _edit(_bundledTexts(), 'presets.json', (d) => change(d[3]));
      final catalog = lookCatalogOf(texts);
      expect(catalog.has(PresetId.grown), isFalse);
      expect(catalog.presetOrDefault(PresetId.grown).id, PresetId.kids);
      expect(catalog.problems.single.id, 'grown');
      expect(catalog.problems.single.message, contains('names a missing'));
    });
  }

  test('an unknown fallback reading font is left out and reported', () {
    final texts = _edit(_bundledTexts(), 'presets.json',
        (d) => d[3]['readingFontFallbacks'] = ['Gone', 'ComingSoon']);
    final catalog = lookCatalogOf(texts);
    expect(catalog.presetOrDefault(PresetId.grown).readingFontFallbacks,
        ['ComingSoon']);
    expect(catalog.problems.single.message, contains('"Gone"'));
  });

  test('a missing kids preset is replaced by the built-in one', () {
    final texts = _edit(_bundledTexts(), 'presets.json', (d) => d.removeAt(1));
    final catalog = lookCatalogOf(texts);
    expect(catalog.presetOrDefault(PresetId('gone')), same(builtInKidsPreset));
    expect(
        catalog.problems.single.message, contains('default preset is missing'));
  });

  test('nothing readable at all still gives the built-in kids look', () {
    final catalog = lookCatalogOf({
      'themes.json': 'not json',
      'media.json':
          '{"format": "something else", "version": 1, "definitions": []}',
      'presets.json': '{"format": "kritzel-theater.themes", "definitions": []}',
    });
    final kids = catalog.presetOrDefault(PresetId.kids);
    expect(kids, same(builtInKidsPreset));
    expect(catalog.theme(kids.theme), isNotNull);
    expect(catalog.medium(kids.medium), isNotNull);
    expect(catalog.problems.map((p) => p.file),
        ['themes.json', 'media.json', 'presets.json', 'presets.json']);
  });

  test('a newer version is read as far as it goes, with a note', () {
    final json =
        jsonDecode(_bundledTexts()['media.json']!) as Map<String, Object?>;
    final catalog = lookCatalogOf({
      ..._bundledTexts(),
      'media.json': jsonEncode({...json, 'version': 2})
    });
    expect(catalog.media, hasLength(5));
    expect(catalog.problems.single.message, contains('version 2 is newer'));
  });

  test('a second definition of an id is skipped and reported', () {
    final texts =
        _edit(_bundledTexts(), 'themes.json', (d) => d.add(Map.of(d[0])));
    final catalog = lookCatalogOf(texts);
    expect(catalog.themes, hasLength(3));
    expect(catalog.problems.single.message, contains('second definition'));
  });

  test('a name falls back to English, then to any', () {
    final kids = lookCatalogOf(_bundledTexts()).presetOrDefault(PresetId.kids);
    expect(kids.nameFor('de'), 'Für Kinder');
    expect(kids.nameFor('fr'), 'For kids');
  });

  test('a source of its own is read each time, not the cached one', () async {
    Future<LookCatalog> read(LookSource source) async {
      final container = ProviderContainer(
          overrides: [lookSourceProvider.overrideWithValue(source)]);
      addTearDown(container.dispose);
      return container.read(lookCatalogProvider.future);
    }

    expect((await read(BundledLookSource(_FileBundle()))).problems, isEmpty);
    final missing =
        await read(BundledLookSource(_FileBundle(missing: 'presets.json')));
    expect(missing.problems.first.file, 'presets.json');
  });
}

/// The repository's files as an asset bundle.
class _FileBundle extends CachingAssetBundle {
  _FileBundle({this.missing});

  final String? missing;

  @override
  Future<ByteData> load(String key) async {
    if (missing != null && key.endsWith(missing!)) {
      throw StateError('missing $key');
    }
    final bytes = File(key).readAsBytesSync();
    return ByteData.sublistView(bytes);
  }
}
