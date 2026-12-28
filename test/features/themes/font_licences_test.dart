// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/definitions/data/bundled_fonts.dart';
import 'package:kritzel_theater/features/themes/definitions/presentation/theme_licences.dart';

/// Design system section 13 (plan themes-module, T3): every font file and stroke file sits beside
/// its licence text and its credit, and the app's licences page lists each. The licence script
/// (`scripts/check_licenses.sh`) covers Dart packages only, so this test is the fonts' guard.
void main() {
  test('every font and stroke file has its licence text and credit beside it',
      () {
    expect(missingLicences(Directory('assets/themes')), isEmpty);
  });

  test('the guard fires for a font or a stroke file without them', () {
    final temp = Directory.systemTemp.createTempSync('font_licences');
    addTearDown(() => temp.deleteSync(recursive: true));
    File('${temp.path}/fonts/Lonely/Lonely-Regular.ttf')
      ..createSync(recursive: true)
      ..writeAsBytesSync([0]);
    File('${temp.path}/fonts/Half/Half.otf')
      ..createSync(recursive: true)
      ..writeAsBytesSync([0]);
    File('${temp.path}/fonts/Half/LICENSE.txt').writeAsStringSync('OFL');
    File('${temp.path}/strokes/pen.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('{}');
    File('${temp.path}/strokes/pen.LICENSE.txt').writeAsStringSync('OFL');
    expect(missingLicences(temp)..sort(), [
      'fonts/Half/Half.otf: no credits.txt beside it',
      'fonts/Lonely/Lonely-Regular.ttf: no LICENSE.txt beside it',
      'fonts/Lonely/Lonely-Regular.ttf: no credits.txt beside it',
      'strokes/pen.json: no pen.credits.txt beside it',
    ]);
  });

  test('the bundled fonts are the declared ones, and every licence is allowed',
      () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final declared =
        RegExp(r'^\s+- asset: (assets/themes/fonts/\S+)$', multiLine: true)
            .allMatches(pubspec)
            .map((m) => m.group(1))
            .toList();
    expect(declared, [for (final f in bundledReadingFonts) f.path]);
    for (final font in bundledReadingFonts) {
      expect(pubspec, contains('- family: ${font.family}\n'));
      expect(File(font.path).existsSync(), isTrue, reason: font.path);
      final licence = File('${font.folder}/LICENSE.txt').readAsStringSync();
      final apache =
          licence.contains('Apache License') && licence.contains('Version 2.0');
      final ofl =
          licence.toUpperCase().contains('SIL OPEN FONT LICENSE VERSION 1.1');
      expect(apache || ofl, isTrue,
          reason: '${font.family}: only Apache-2.0 and OFL-1.1');
    }
    final sources =
        jsonDecode(File('assets/themes/fonts/sources.json').readAsStringSync())
            as Map<String, Object?>;
    expect([for (final f in sources['files']! as List) (f as Map)['path']],
        containsAll([for (final f in bundledReadingFonts) f.path]));
  });

  test('the stroke files are the pen fonts, each with its licence named', () {
    final files = Directory(strokesAssetDir)
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((n) => n.endsWith('.json') && n != 'extra.json')
        .toList()
      ..sort();
    expect(files, [
      for (final id in [...bundledPenFonts]..sort()) '$id.json'
    ]);
    for (final id in bundledPenFonts) {
      final json =
          jsonDecode(File('$strokesAssetDir/$id.json').readAsStringSync())
              as Map<String, Object?>;
      expect(json['format'], 'kritzel-theater.themes.strokes');
      expect(json['id'], id);
      final licence =
          File('$strokesAssetDir/$id.LICENSE.txt').readAsStringSync();
      if (json['licence'] == 'OFL-1.1') {
        expect(licence.toUpperCase(),
            contains('SIL OPEN FONT LICENSE VERSION 1.1'),
            reason: id);
      } else {
        expect(json['licence'], 'Hershey',
            reason: '$id: OFL-1.1 or, for Hershey Sans, its terms');
        expect(licence, contains('originally created by Dr.'));
      }
      expect((json['glyphs']! as Map).keys,
          containsAll(['a', 'A', 'ä', 'Ü', 'ß', '?']));
    }
  });

  test('the extra glyphs are the project\'s own, under the app\'s licence', () {
    final json =
        jsonDecode(File('$strokesAssetDir/extra.json').readAsStringSync())
            as Map<String, Object?>;
    expect(json['format'], 'kritzel-theater.themes.strokes.extra');
    expect(json['licence'], 'AGPL-3.0-or-later');
    expect((json['fonts']! as Map).keys.toSet(),
        everyElement(isIn(bundledPenFonts)));
    expect(File('$strokesAssetDir/extra.credits.txt').readAsStringSync(),
        contains('the project\'s own work'));
    expect(File('$strokesAssetDir/extra.LICENSE.txt').readAsStringSync(),
        contains('GNU Affero General Public License'));
  });

  test('the licences page lists each font and stroke file', () async {
    final entries = await themeLicenceEntries(_FileBundle()).toList();
    expect(entries.map((e) => e.packages.single), [
      for (final f in bundledReadingFonts) 'Font: ${f.family}',
      for (final id in bundledPenFonts) 'Pen strokes: $id',
    ]);
    for (final e in entries) {
      final text = e.paragraphs.map((p) => p.text).join('\n');
      expect(
          text,
          anyOf(contains('Licence: OFL-1.1'), contains('Licence: Apache-2.0'),
              contains('Hershey fonts')));
    }
  });

  test('registerThemeLicences puts them on the licences page', () async {
    registerThemeLicences(_FileBundle());
    final packages = <String>{};
    await for (final e in LicenseRegistry.licenses) {
      packages.addAll(e.packages);
    }
    expect(packages, containsAll(['Font: PlaypenSans', 'Pen strokes: relief']));
  });

  test('the app shell registers the font licences', () {
    expect(File('lib/app/run_kritzel_theater.dart').readAsStringSync(),
        contains('registerThemeLicences();'));
  });
}

/// The problems of the font and stroke files under [root] (`fonts/<family>/` with `LICENSE.txt`
/// and `credits.txt`; `strokes/<id>.json` with `<id>.LICENSE.txt` and `<id>.credits.txt`), as
/// paths relative to [root].
List<String> missingLicences(Directory root) {
  final problems = <String>[];
  String rel(File f) =>
      f.path.substring(root.path.length + 1).replaceAll(r'\', '/');
  bool present(String path) {
    final f = File(path);
    return f.existsSync() && f.readAsStringSync().trim().isNotEmpty;
  }

  for (final file in root.listSync(recursive: true).whereType<File>()) {
    final path = rel(file);
    final dir = file.parent.path;
    if (path.startsWith('fonts/') && RegExp(r'\.(ttf|otf)$').hasMatch(path)) {
      for (final name in ['LICENSE.txt', 'credits.txt']) {
        if (!present('$dir/$name')) problems.add('$path: no $name beside it');
      }
    } else if (path.startsWith('strokes/') && path.endsWith('.json')) {
      final id =
          file.uri.pathSegments.last.replaceFirst(RegExp(r'\.json$'), '');
      for (final name in ['$id.LICENSE.txt', '$id.credits.txt']) {
        if (!present('$dir/$name')) problems.add('$path: no $name beside it');
      }
    }
  }
  return problems;
}

/// The repository's files as an asset bundle.
class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}
