// SPDX-License-Identifier: AGPL-3.0-or-later

// The store-build guard (plan ai-wishes-and-test-stories, Design 6.2; ADR-0029): no test
// material is an asset, the developer switch has one place and one use, the developer code is
// reached only from the hub's one line, and no tracked file sets the switch except the named
// developer scripts. With the bundle check (scripts/check_release_bundle.py) and the switch
// being a compile-time constant, a store build carries neither the developer code nor test
// material.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The pubspec's `flutter.assets` entries today; a new asset folder needs a deliberate edit.
const _assets = [
  'assets/ai_access/models.json',
  'assets/ai_access/providers.json',
  'assets/ai_access/kritzel_ai.json',
  'assets/ai_access/word_lists/',
  'assets/legal/',
  'assets/voices/voices.lock.json',
  'assets/voices/de-thorsten-medium/',
  'assets/voices/en-hifi-tts-92-medium/',
  'assets/cut_out/cut_out.lock.json',
  'assets/cut_out/efficientsam-s/',
  'assets/image_check/image_check.lock.json',
  'assets/image_check/marqo-nsfw-384/',
  'assets/samples/',
  'assets/samples/drawings/',
  'assets/samples/stories/',
  'assets/theater/looks/',
  'assets/stories/playwright/',
  'assets/stories/playwright/devices/',
  'assets/themes/themes.json',
  'assets/themes/media.json',
  'assets/themes/presets.json',
  'assets/themes/strokes/',
  'assets/themes/icons/',
  'assets/themes/logos.json',
  'assets/themes/sounds.json',
  'assets/themes/sounds/',
  'assets/themes/fonts/Chewy/LICENSE.txt',
  'assets/themes/fonts/Chewy/credits.txt',
  'assets/themes/fonts/Schoolbell/LICENSE.txt',
  'assets/themes/fonts/Schoolbell/credits.txt',
  'assets/themes/fonts/PermanentMarker/LICENSE.txt',
  'assets/themes/fonts/PermanentMarker/credits.txt',
  'assets/themes/fonts/ComingSoon/LICENSE.txt',
  'assets/themes/fonts/ComingSoon/credits.txt',
  'assets/themes/fonts/PlaypenSans/LICENSE.txt',
  'assets/themes/fonts/PlaypenSans/credits.txt',
];

/// The tracked files that may name a value for the switch (Markdown files may too).
const switchAllowlist = {
  'scripts/dev_build.py',
  'scripts/push_test_pack.py',
  'test/architecture/developer_build_guard_test.dart',
};

final _setsSwitch = RegExp(r'KRITZEL_DEV\s*[=:]|"KRITZEL_DEV"');

/// The `flutter.assets` entries of [pubspec].
List<String> assetsOf(String pubspec) {
  final out = <String>[];
  var inFlutter = false, inAssets = false;
  for (final line in pubspec.split('\n')) {
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    final indent = line.length - line.trimLeft().length;
    if (indent == 0) {
      inFlutter = line.startsWith('flutter:');
      inAssets = false;
    } else if (inFlutter && indent == 2) {
      inAssets = line.trim() == 'assets:';
    } else if (inAssets && line.trimLeft().startsWith('- ')) {
      out.add(line.trimLeft().substring(2).trim());
    }
  }
  return out;
}

/// The tracked files (of [files], paths from the repository root, with their text) that set the
/// switch, outside [switchAllowlist] and Markdown.
List<String> switchSetters(Map<String, String> files) => [
      for (final MapEntry(key: path, value: text) in files.entries)
        if (!switchAllowlist.contains(path) && !path.endsWith('.md'))
          for (final (i, line) in text.split('\n').indexed)
            if (_setsSwitch.hasMatch(line)) '$path:${i + 1}: ${line.trim()}',
    ];

Map<String, String> _dartFiles(String root) => {
      for (final f in Directory(root).listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
    };

bool _inDeveloper(String path) => path.startsWith('lib/app/developer/');

void main() {
  final lib = _dartFiles('lib');

  test('the assets are today\'s, and none is test material', () {
    final assets = assetsOf(File('pubspec.yaml').readAsStringSync());
    expect(assets, _assets,
        reason: 'a new asset folder needs a deliberate edit of this guard');
    for (final a in assets) {
      expect(a, startsWith('assets/'));
      expect(
          a,
          isNot(anyOf(
              startsWith('test/'),
              startsWith('build/'),
              startsWith('tool/'),
              contains('test_pack'),
              contains('test_stories'))));
    }
  });

  test('the switch is read once, in developer_build.dart', () {
    final reads = [
      for (final MapEntry(key: path, value: text) in lib.entries)
        if (text.contains("bool.fromEnvironment('KRITZEL_DEV')") ||
            text.contains('bool.fromEnvironment("KRITZEL_DEV")'))
          path,
    ];
    expect(reads, ['lib/app/developer/developer_build.dart']);
    expect(
        RegExp('fromEnvironment')
            .allMatches(lib['lib/app/developer/developer_build.dart']!),
        hasLength(1));
  });

  test('the developer code is reached only from the hub\'s one line', () {
    final importers = [
      for (final MapEntry(key: path, value: text) in lib.entries)
        if (!_inDeveloper(path) && text.contains('developer/')) path,
    ];
    expect(importers, ['lib/app/settings_screen.dart']);
    final uses = <String>[];
    for (final MapEntry(key: path, value: text) in lib.entries) {
      if (_inDeveloper(path)) continue;
      for (final (i, line) in text.split('\n').indexed) {
        if (line.contains('kritzelDev') ||
            line.contains('DeveloperEntry') ||
            line.contains('DeveloperScreen')) {
          uses.add('$path:${i + 1}: ${line.trim()}');
        }
      }
    }
    expect(uses, hasLength(1));
    expect(
        uses.single,
        endsWith(
            'settings_screen.dart:${_lineOf(lib, 'if (kritzelDev) const DeveloperEntry(),')}: if (kritzelDev) const DeveloperEntry(),'));
  });

  test('the marker and test material are named only in lib/app/developer/', () {
    // Comments may point at fixtures (e.g. the test photos' expectations); code may not.
    final offenders = [
      for (final MapEntry(key: path, value: text) in lib.entries)
        if (!_inDeveloper(path))
          for (final (i, line) in text.split('\n').indexed)
            if (!line.trimLeft().startsWith('//') &&
                (line.contains('developerMarker') ||
                    line.contains('kritzel-developer-tools') ||
                    line.contains('test/fixtures') ||
                    line.contains('test_stories') ||
                    line.contains('test_pack/')))
              '$path:${i + 1}',
    ];
    expect(offenders, isEmpty);
  });

  test('no tracked file sets the switch, except the developer scripts', () {
    final listed = Process.runSync('git', ['ls-files', '-z']);
    expect(listed.exitCode, 0, reason: '${listed.stderr}');
    final files = <String, String>{};
    for (final path in (listed.stdout as String).split('\x00')) {
      if (path.isEmpty) continue;
      final file = File(path);
      if (!file.existsSync()) continue;
      try {
        files[path] = file.readAsStringSync();
      } on FileSystemException {
        // Not text (an image, a model): nothing to set a define in.
      }
    }
    expect(files.length, greaterThan(100));
    expect(switchSetters(files), isEmpty,
        reason: 'only scripts/dev_build.py and scripts/push_test_pack.py may '
            'build with the developer switch');
  });

  group('the guard finds', () {
    test('a workflow, a Gradle file, an xcconfig and a define file', () {
      expect(
          switchSetters({
            '.github/workflows/x.yml':
                'run: flutter build apk --dart-define=KRITZEL_DEV=true',
            'android/gradle.properties': 'dart-defines=KRITZEL_DEV:true',
            'ios/Flutter/Release.xcconfig': 'DART_DEFINES=KRITZEL_DEV = true',
            'defines.json': '{"KRITZEL_DEV": "true"}',
            'scripts/dev_build.py': "DEFINE = '--dart-define=KRITZEL_DEV=true'",
            'docs/x.md': '--dart-define=KRITZEL_DEV=true',
            'lib/app/developer/developer_build.dart':
                "const bool kritzelDev = bool.fromEnvironment('KRITZEL_DEV');",
          }),
          hasLength(4));
    });

    test('a test folder among the assets', () {
      expect(
          assetsOf('name: x\nflutter:\n  assets:\n    - assets/a/\n'
              '    # note\n    - test/fixtures/test_stories/\n  shaders:\n'
              '    - s.frag\n'),
          ['assets/a/', 'test/fixtures/test_stories/']);
    });
  });
}

int _lineOf(Map<String, String> lib, String line) =>
    lib['lib/app/settings_screen.dart']!
        .split('\n')
        .indexWhere((l) => l.trim() == line) +
    1;
