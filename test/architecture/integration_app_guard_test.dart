// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Architecture review E5 (plan review-fixes-one-tap-story): every integration test starts the
/// app wired as `lib/main.dart` wires it. Only `integration_test/support/start_app.dart` builds
/// `KritzelTheaterApp`, and it applies `appOverrides()`; a test that builds the app itself (in
/// a plain `ProviderScope`, an uncontrolled scope or its own container) fails here.
void main() {
  const helper = 'integration_test/support/start_app.dart';
  final builds = RegExp(r'\bKritzelTheaterApp\s*\(');

  /// [source] without `// …` comments (good enough here: no `//` in strings that matter).
  String code(String source) => [
        for (final line in source.split('\n'))
          line.contains('//') ? line.substring(0, line.indexOf('//')) : line,
      ].join('\n');

  final files = {
    for (final entity
        in Directory('integration_test').listSync(recursive: true))
      if (entity is File &&
          entity.path.endsWith('.dart') &&
          // Written by the CI's build-once step; it only imports the test files.
          !entity.path.endsWith('suite_entry.dart'))
        entity.path.replaceAll(r'\', '/'): code(entity.readAsStringSync()),
  };

  test('the helper builds the app with appOverrides()', () {
    expect(files[helper], isNotNull, reason: '$helper exists');
    expect(builds.hasMatch(files[helper]!), isTrue);
    expect(files[helper]!.contains('appOverrides('), isTrue);
  });

  test('no integration test builds the app without the helper', () {
    final offenders = [
      for (final MapEntry(key: path, value: source) in files.entries)
        if (path != helper && builds.hasMatch(source)) path,
    ];
    expect(offenders, isEmpty,
        reason: 'start the app with pumpKritzelApp, kritzelApp or '
            'kritzelAppContainer from $helper');
  });

  test('the check sees the tests that start the app', () {
    final users = [
      for (final MapEntry(key: path, value: source) in files.entries)
        if (source.contains("'support/start_app.dart'") ||
            source.contains("'start_app.dart'"))
          path,
    ];
    expect(users.length, greaterThanOrEqualTo(25));
  });
}
