// SPDX-License-Identifier: AGPL-3.0-or-later

// The repository is public: the six real children's drawings and everything made from them
// left it (plan replace-real-drawings, Decision 8, Design 7). This guard fails when a tracked
// file outside the dated records names one of the six photos or an id of the first sample pack
// (built on them), or when a tracked path lies in the git-ignored `samples/` folder, where the
// real material is kept on the owner's machine. It reads `git ls-files`, like
// developer_build_guard_test.dart. This file holds the names and is allowlisted.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The six real photos' names (their file names without the extension).
const realPhotoNames = [
  'family-on-meadow-sideways',
  'cat-by-tree-sideways',
  'painted-owl-on-branch',
  'pencil-princesses-sideways',
  'animals-in-enclosures',
  'girl-in-her-room',
];

/// The first sample pack's ids (its drawings, figures, plates, stage sets and stories start
/// with these), matched as whole ids: `sample-cat` and `sample-cat-0`, never `sample-catalog`.
final packOneIds = [
  for (final drawing in _packOneDrawings) ...[
    'sample-$drawing',
    'sample-set-$drawing',
    'sample-story-$drawing',
  ],
  'sample-set-journey',
  'sample-story-journey',
  'sample-story-magic',
  'sample-story-own-lines',
];

/// The first sample pack's six drawings (one per real photo).
const _packOneDrawings = [
  'meadow',
  'cat',
  'owl',
  'princesses',
  'animals',
  'room',
];

/// The dated records that keep the names as labels (Decision 8), and this guard.
bool allowedRecord(String path) =>
    path.startsWith('docs/plans/') ||
    path == 'docs/log.md' ||
    path == 'TASKS.md' ||
    path == 'FIRST_DRAFT.md' ||
    RegExp(r'^docs/evaluations/[^/]+\.md$').hasMatch(path) ||
    path == 'test/architecture/no_real_drawings_guard_test.dart';

final _pattern = RegExp([
  for (final name in realPhotoNames) RegExp.escape(name),
  for (final id in packOneIds)
    '(?<![A-Za-z0-9_-])${RegExp.escape(id)}(?![A-Za-z0-9_])',
].join('|'));

/// Every offence in [files] (tracked path → text, null when it isn't text): `path: name` for a
/// name outside the records, `path: in samples/` for a tracked path in the local folder.
List<String> realDrawingOffences(Map<String, String?> files) => [
      for (final MapEntry(key: path, value: text) in files.entries) ...[
        if (path.startsWith('samples/')) '$path: in samples/',
        if (text != null && !allowedRecord(path))
          for (final name in {
            for (final m in _pattern.allMatches(text)) m[0]!,
          })
            '$path: $name',
      ],
    ];

void main() {
  test('the guard finds what it is meant to find', () {
    expect(
        realDrawingOffences({
          'lib/a.dart': "const id = 'sample-cat-0';",
          'test/b.dart': 'girl-in-her-room.jpg',
          'tool/c.dart': 'sample-catalog sample-knights sample-story-voyage',
          'tool/d.json': '"sample-set-cat" sample-story-owl-en sample-set-way',
          'docs/evaluations/ai-scan.md': 'sample-owl, girl-in-her-room',
          'docs/evaluations/ai-scan/raw.md': 'sample-owl',
          'docs/plans/x.md': 'sample-meadow',
          'samples/real-set/expected.json': null,
          'assets/x.png': null,
        }),
        [
          'lib/a.dart: sample-cat',
          'test/b.dart: girl-in-her-room',
          'tool/d.json: sample-set-cat',
          'tool/d.json: sample-story-owl',
          'docs/evaluations/ai-scan/raw.md: sample-owl',
          'samples/real-set/expected.json: in samples/',
        ]);
  });

  test('no tracked file names a real drawing; nothing tracked in samples/', () {
    final listed = Process.runSync('git', ['ls-files', '-z']);
    expect(listed.exitCode, 0, reason: '${listed.stderr}');
    final files = <String, String?>{};
    for (final path in (listed.stdout as String).split('\x00')) {
      if (path.isEmpty) continue;
      final file = File(path);
      if (!file.existsSync()) {
        files[path] = null;
        continue;
      }
      try {
        files[path] = file.readAsStringSync();
      } on FileSystemException {
        files[path] = null; // not text (an image, a model)
      }
    }
    expect(files.length, greaterThan(100));
    expect(realDrawingOffences(files), isEmpty,
        reason: 'the real drawings stay on the owner\'s machine '
            '(samples/README.md there; plan replace-real-drawings)');
  });
}
