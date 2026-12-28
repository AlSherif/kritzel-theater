// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/components/data/bundled_icons.dart';
import 'package:kritzel_theater/features/themes/components/data/icon_codec.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/look.dart';
import '../../../support/media.dart';

/// The icon set (plan theme-components, T3; design system section 9): one id per meaning, the
/// preset's form, the common form, a plain glyph.
void main() {
  test('the bundled icon files read without a problem', () {
    expect(testIcons.problems, isEmpty);
    expect(testIcons.forms.map((f) => f.form).toSet(),
        {'pencil', 'streetArt', 'blobs', 'sketch', 'common'});
    expect(bundledIconFiles.toSet(), {
      'kids.json',
      'teens.json',
      'little.json',
      'grown.json',
      'common.json'
    });
    for (final file in bundledIconFiles) {
      expect(File('$iconsAssetDir/$file').existsSync(), isTrue, reason: file);
    }
    expect(File(logosAsset).existsSync(), isTrue);
  });

  test('every icon id has at least the common form or a Material glyph', () {
    expect(KIcons.all.map((i) => i.id).toSet(), hasLength(KIcons.all.length));
    for (final id in KIcons.all) {
      expect(testIcons.draws(id) || hasMaterialGlyph(id), isTrue,
          reason: id.id);
    }
    // today the common form draws every id
    final common = testIcons.form(IconLibrary.commonForm)!;
    expect([
      for (final id in KIcons.all)
        if (!common.icons.containsKey(id.id)) id.id,
    ], isEmpty);
  });

  test(
      'every preset draws the look check\'s twenty ids in its own form, the '
      'same ids in each (the other own forms are plan audience-icons-logos\')',
      () {
    Set<String>? ids;
    for (final preset in testPresets) {
      final form = testCatalog.presetOrDefault(PresetId(preset)).iconForm;
      final own = testIcons.form(form);
      expect(own, isNotNull, reason: '$preset: $form');
      expect(own!.icons, hasLength(20), reason: preset);
      ids ??= own.icons.keys.toSet();
      expect(own.icons.keys.toSet(), ids, reason: preset);
    }
    // the home screen's and the library tabs' ids among them
    expect(
        ids,
        containsAll([
          for (final id in [
            KIcons.storyPlay, KIcons.storyCreate, KIcons.scan,
            KIcons.library, //
            KIcons.settings, KIcons.figures, KIcons.stageSets, KIcons.pictures,
            KIcons.sounds,
          ])
            id.id,
        ]));
  });

  test('no file names an id the app doesn\'t know', () {
    final known = {for (final id in KIcons.all) id.id};
    expect(testIcons.drawnIds.difference(known), isEmpty);
  });

  test('every drawing and logo reads without a skipped part', () {
    for (final form in testIcons.forms) {
      for (final icon in form.icons.entries) {
        final reading = readIconPath(icon.value);
        expect(reading.problems, isEmpty, reason: '${form.form}: ${icon.key}');
        expect(reading.drawable.parts, isNotEmpty,
            reason: '${form.form}: ${icon.key}');
      }
    }
    for (final logo in testIcons.logos.entries) {
      final reading = readIconPath(logo.value.path, logo: true);
      expect(reading.problems, isEmpty, reason: logo.key);
    }
    for (final preset in testPresets) {
      expect(testLook(preset).logo, isNotNull, reason: preset);
    }
  });

  test(
      'find: the form\'s own drawing, else the common one in the form\'s '
      'colours, else nothing', () {
    final own = testIcons.find(KIcons.storyPlay, 'pencil')!;
    expect(own.common, isFalse);
    final common = testIcons.find(KIcons.warning, 'pencil')!;
    expect(common.common, isTrue);
    expect(common.palette, testIcons.form('pencil')!.palette);
    expect(common.looseLine, testIcons.form('pencil')!.looseLine);
    // a form this version doesn't know: the common drawing
    expect(testIcons.find(KIcons.storyPlay, 'chalk')!.common, isTrue);
    expect(testIcons.find(const IconId('not.there'), 'pencil'), isNull);
    expect(IconLibrary.empty.find(KIcons.storyPlay, 'pencil'), isNull);
  });

  group('the reader keeps what it can (ADR-0026)', () {
    String form(Map<String, Object?> more) => jsonEncode({
          'format': 'kritzel-theater.themes.icons',
          'version': 1,
          'form': 'pencil',
          'icons': {'scan': 's0 M2 2 L40 40'},
          ...more,
        });

    test('unknown keys and ids are kept, a broken drawing is skipped and named',
        () {
      final reading = decodeIconForm(
          'x.json',
          form({
            'later': true,
            'icons': {
              'scan': 's0 M2 2 L40 40',
              'new.one': 's0 M1 1 L2 2',
              'bad': 7
            },
            'palette': ['#112233', 'red'],
          }));
      final read = reading.form!;
      expect(read.icons.keys, ['scan', 'new.one']);
      expect(read.palette, [0xFF112233]);
      expect(reading.problems, hasLength(2));
    });

    test('a file of another format, without a version or no JSON gives no form',
        () {
      for (final text in [
        'no json',
        '[]',
        jsonEncode({'format': 'other', 'version': 1}),
        jsonEncode({'format': 'kritzel-theater.themes.icons'}),
      ]) {
        final reading = decodeIconForm('x.json', text);
        expect(reading.form, isNull, reason: text);
        expect(reading.problems, hasLength(1), reason: text);
      }
    });

    test('a newer version is read as far as it is understood, and named', () {
      final reading = decodeIconForm('x.json', form({'version': 2}));
      expect(reading.form!.icons.keys, ['scan']);
      expect(reading.problems.single, contains('newer'));
    });

    test('a library from what could be read; the problems are kept', () {
      final library = iconLibraryOf({'a.json': form({}), 'b.json': '{'},
          logos: jsonEncode({
            'format': 'kritzel-theater.themes.logos',
            'version': 1,
            'logos': {
              'owl': {'form': 'pencil', 'path': 's0 M2 2 L9 9'},
              'half': {'form': 'pencil'},
            },
          }));
      expect(library.form('pencil'), isNotNull);
      expect(library.logos.keys, ['owl']);
      expect(library.problems, hasLength(2));
    });
  });

  testWidgets(
      'an id the form doesn\'t draw shows the common form; an id nothing draws '
      'a Material glyph in the ink; nothing while the icons still load',
      (tester) async {
    final media = await loadTestMedia(tester);
    final preset = testCatalog.presetOrDefault(PresetId.kids);
    final onlyKids = iconLibraryOf({
      'kids.json': File('assets/themes/icons/kids.json').readAsStringSync(),
    });
    // in the kids' form: drawn
    await tester.pumpWidget(lookTestApp(media,
        look: testLook('kids', icons: onlyKids),
        child: const DrawnIcon(KIcons.storyPlay)));
    await tester.pump();
    expect(find.byType(DrawnBox), findsOneWidget);
    expect(find.byType(Icon), findsNothing);
    // only in the common form: drawn too, with the full library
    await tester.pumpWidget(lookTestApp(media,
        child: const DrawnIcon(KIcons.warning, key: ValueKey('common'))));
    await tester.pump();
    expect(find.byType(DrawnBox), findsOneWidget);
    // nothing draws it: the glyph, in the preset's ink
    await tester.pumpWidget(lookTestApp(media,
        look: testLook('kids', icons: onlyKids),
        child: const DrawnIcon(KIcons.warning, key: ValueKey('glyph'))));
    await tester.pump();
    expect(find.byType(DrawnBox), findsNothing);
    final glyph = tester.widget<Icon>(find.byType(Icon));
    expect(glyph.icon, materialGlyphFor(KIcons.warning));
    expect(glyph.color, Color(preset.ink));
    // an id this version doesn't know at all: the unknown glyph
    await tester.pumpWidget(lookTestApp(media,
        child: const DrawnIcon(IconId('from.later'), key: ValueKey('later'))));
    await tester.pump();
    expect(tester.widget<Icon>(find.byType(Icon)).icon, unknownGlyph);
    // still loading: an empty place of the icon's size, no glyph flashing
    await tester.pumpWidget(lookTestApp(media,
        look: KritzelLook.of(testCatalog, preset, iconsLoaded: false),
        child: const DrawnIcon(KIcons.warning, key: ValueKey('loading'))));
    await tester.pump();
    expect(find.byType(Icon), findsNothing);
    expect(tester.getSize(find.byType(DrawnIcon)), const Size.square(32));
  });
}
