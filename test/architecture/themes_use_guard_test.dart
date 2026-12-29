// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ADR-0031 (plan themes-module, Decision 3): the look is a matter of screens. Only
/// `presentation/` code and the app shell import the module `themes`; a module's `domain/` and
/// `data/` never do, nor `lib/core`. The domain's import closure is checked by
/// `scripts/check_boundaries.py` too; this test also covers `data/`.
void main() {
  test(
      'no domain/ or data/ file, and nothing in lib/core, imports the module themes',
      () {
    final offenders = <String>[];
    for (final file
        in Directory('lib').listSync(recursive: true).whereType<File>()) {
      final path = file.path.replaceAll(r'\', '/');
      final themesOwn = path.startsWith('lib/features/themes/');
      if (!path.endsWith('.dart') || themesOwn || !_bannedFrom(path)) continue;
      for (final target in themesImports(path, file.readAsStringSync())) {
        offenders.add('$path imports $target');
      }
    }
    expect(offenders, isEmpty,
        reason:
            'take the look in presentation/ code; domain/ and data/ carry no look');
  });

  // ADR-0031 ("The look and the AI audience are two settings", with its amendment of
  // 2026-12-27; plan look-setting): `themes` knows no story audience. The module imports no
  // other feature module, `ai_access` least of all; the shell's table pairs the two.
  test('themes imports no other feature module, so never ai_access', () {
    final offenders = <String>[];
    final feature = RegExp(r'features/([a-z_]+)/');
    for (final file in Directory('lib/features/themes')
        .listSync(recursive: true)
        .whereType<File>()) {
      final path = file.path.replaceAll(r'\', '/');
      if (!path.endsWith('.dart')) continue;
      for (final match in _directive.allMatches(file.readAsStringSync())) {
        final target = match.group(1)!;
        final module = feature.firstMatch(target)?.group(1);
        if (target.contains('ai_access') ||
            (module != null && module != 'themes')) {
          offenders.add('$path imports $target');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'the look never reads or writes the story audience; the shell '
            'offers the matching one (lib/app/look_offer.dart)');
  });

  test(
      'the guard sees package and relative imports, and leaves presentation/ alone',
      () {
    const text =
        "import 'package:kritzel_theater/features/themes/themes.dart';\n"
        "import '../../../themes/definitions/definitions.dart' show LookPreset;\n"
        "import '../../../../core/l10n/app_localizations.dart';\n";
    expect(themesImports('lib/features/stories/maker/data/x.dart', text), [
      'lib/features/themes/themes.dart',
      'lib/features/themes/definitions/definitions.dart',
    ]);
    expect(_bannedFrom('lib/features/stories/maker/data/x.dart'), isTrue);
    expect(_bannedFrom('lib/features/audio/domain/y.dart'), isTrue);
    expect(_bannedFrom('lib/core/widgets/z.dart'), isTrue);
    expect(
        _bannedFrom('lib/features/stories/maker/presentation/x.dart'), isFalse);
    expect(_bannedFrom('lib/app/app.dart'), isFalse);
  });
}

/// Whether a file at [path] (from the repository root) may not import `themes`.
bool _bannedFrom(String path) {
  if (path.startsWith('lib/core/')) return true;
  if (!path.startsWith('lib/features/')) return false;
  final parts = path.split('/');
  return parts.contains('domain') || parts.contains('data');
}

final _directive =
    RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''', multiLine: true);

/// The files under `lib/features/themes/` that [text] (the file at [path]) imports or exports.
List<String> themesImports(String path, String text) => [
      for (final m in _directive.allMatches(text))
        if (_resolve(path, m.group(1)!) case final target?
            when target.startsWith('lib/features/themes/'))
          target,
    ];

String? _resolve(String from, String uri) {
  const package = 'package:kritzel_theater/';
  if (uri.startsWith(package)) return 'lib/${uri.substring(package.length)}';
  if (uri.contains(':')) return null;
  return Uri(path: from).resolve(uri).path;
}
