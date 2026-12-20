// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Table ownership inside `stories` (review C8, plan script-author Decision 9): the one
/// database `stories.sqlite` sits in the part `stage_sets`, but each part reads and writes only
/// its own tables. A table's getter on the database (`_db.stories`), its companion
/// (`StoriesCompanion`) and its row class (`StoryRow`) appear only in the owning part's `data/`,
/// besides the database's own files and the data entry that exports them. A later part adds its
/// line here with its first table.
const tableOwners = <String, ({List<String> tables, List<String> rows})>{
  'lib/features/stories/library/data/': (
    tables: ['stories', 'storyUses'],
    rows: ['StoryRow', 'StoryUseRow'],
  ),
  'lib/features/stories/stage_sets/data/': (
    tables: [
      'stageSets',
      'stageSetTags',
      'stageSetFlatEntries',
      'stageSetDescriptions',
    ],
    rows: [
      'StageSetRow',
      'StageSetTagRow',
      'StageSetFlatRow',
      'StageSetDescriptionRow',
    ],
  ),
};

/// The database's own files and its data entry: they name every table.
const databaseFiles = [
  'lib/features/stories/stage_sets/data/stories_database.dart',
  'lib/features/stories/stage_sets/data/stories_database.g.dart',
  'lib/features/stories/stage_sets/data/stories_database.steps.dart',
  'lib/features/stories/stage_sets/stage_sets_data.dart',
];

String _companion(String table) =>
    '${table[0].toUpperCase()}${table.substring(1)}Companion';

/// Every use of a table outside its owner's `data/` under [root] (paths as `lib/…`).
List<String> misplacedTableUses(Directory root, {String prefix = 'lib/'}) {
  final offenders = <String>[];
  for (final entity in root.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final path = prefix +
        entity.path.replaceAll(r'\', '/').substring(root.path.length + 1);
    if (databaseFiles.contains(path)) continue;
    final lines = entity.readAsLinesSync();
    for (final MapEntry(key: owner, value: (:tables, :rows))
        in tableOwners.entries) {
      if (path.startsWith(owner)) continue;
      final use = RegExp(
          [
            for (final t in tables) r'\b\w*db\.' '$t' r'\b',
            for (final t in tables) '\\b${_companion(t)}\\b',
            for (final r in rows) '\\b$r\\b',
          ].join('|'),
          caseSensitive: false);
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        for (final match in use.allMatches(line)) {
          offenders.add('$path:${i + 1}: ${match[0]}');
        }
      }
    }
  }
  return offenders;
}

void main() {
  test('each part of stories uses only its own tables', () {
    expect(misplacedTableUses(Directory('lib')), isEmpty,
        reason: 'a table belongs to one part of stories (review C8); use the '
            'owning part\'s entry instead of its table');
  });

  group('the guard finds', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('tables'));
    tearDown(() => root.deleteSync(recursive: true));

    void plant(String path, String code) => File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(code);

    test('a table, companion or row used by another part', () {
      plant('features/stories/writing/data/a.dart',
          'final q = _db.select(_db.stories);');
      plant('features/stories/library/data/b.dart',
          'final c = StageSetsCompanion();');
      plant(
          'features/stories/stage_sets/presentation/c.dart', 'StoryRow? row;');
      plant('features/stories/library/data/ok.dart',
          'final q = _db.select(_db.storyUses); StoryUseRow? r;');
      plant('features/stories/stage_sets/data/ok.dart',
          'final q = _db.select(_db.stageSetTags);');
      plant('features/stories/library/domain/ok.dart',
          'Future<List<StorySummary>> stories(); final stageSets = [];');
      plant('features/stories/stage_sets/data/stories_database.dart',
          'class Stories extends Table {} StoriesCompanion? c;');
      final found = misplacedTableUses(root);
      expect(found, hasLength(3));
      expect(found.join('\n'), contains('writing/data/a.dart:1: _db.stories'));
      expect(found.join('\n'), contains('StageSetsCompanion'));
      expect(found.join('\n'), contains('presentation/c.dart:1: StoryRow'));
    });
  });
}
