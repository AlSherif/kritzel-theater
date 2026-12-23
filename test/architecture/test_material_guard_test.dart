// SPDX-License-Identifier: AGPL-3.0-or-later

// The bulk delete of test material stays a developer tool (review "Lighting & looks", F4;
// isaqb G1): `SampleStories.removeMarked` is exported to every module allowed on `stories`,
// so this guard keeps its callers in lib/app/developer/ (ADR-0029: test material is the
// composition root's concern). Its declaration and implementation in `stories` don't call it.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The lines of [files] (paths from the repository root, with their text) outside
/// lib/app/developer/ that call `removeMarked`, comments left out.
List<String> removeMarkedCalls(Map<String, String> files) => [
      for (final MapEntry(key: path, value: text) in files.entries)
        if (!path.startsWith('lib/app/developer/'))
          for (final (i, line) in text.split('\n').indexed)
            if (!line.trimLeft().startsWith('//') && _call.hasMatch(line))
              '$path:${i + 1}',
    ];

/// A call through an object or a tear-off (`x.removeMarked(`, `x.removeMarked`), not the
/// declaration (`> removeMarked(SystemMark mark`).
final _call = RegExp(r'\.\s*removeMarked\b');

void main() {
  test('only the developer tools remove test material', () {
    final lib = {
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
    };
    expect(removeMarkedCalls(lib), isEmpty);
    // The developer installer is its caller (the guard would see a rename).
    expect(lib['lib/app/developer/test_pack_install.dart'],
        contains('.removeMarked('));
  });

  test('the guard finds a call outside lib/app/developer/', () {
    expect(
        removeMarkedCalls({
          'lib/app/home.dart':
              'await stories.removeMarked(mark, stageSetIdPrefix: "x");',
          'lib/features/x/y.dart':
              '  // stories.removeMarked(...) in a comment',
          'lib/features/stories/library/domain/sample_stories.dart':
              '  Future<int> removeMarked(SystemMark mark,',
          'lib/app/developer/test_pack_install.dart':
              'await stories.removeMarked(testMark, stageSetIdPrefix: "test-");',
        }),
        ['lib/app/home.dart:1']);
  });
}
