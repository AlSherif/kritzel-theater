// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Architecture review A11 (plan library-polish): every table of `drawings.sqlite` belongs to one
/// drift accessor, which alone queries it. Fails when a table is in no accessor or in two, when
/// a hand-written file in `drawings` queries a table outside its accessor (`select(…)`,
/// `into(…)`, `update(…)`, `delete(…)`, `insertAll(…)`), or when raw SQL shows up outside the
/// database's migrations.
void main() {
  const drawingsDir = 'lib/features/drawings/';
  const database = '${drawingsDir}library/data/drawings_database.dart';
  final accessorTables =
      RegExp(r'@DriftAccessor\(\s*tables:\s*\[([^\]]*)\]', multiLine: true);
  final databaseTables =
      RegExp(r'@DriftDatabase\(\s*tables:\s*\[([^\]]*)\]', multiLine: true);
  final rawSql = RegExp(r'\bcustom(Select|Statement|Insert|Update|Write)\s*\(');

  List<String> names(String list) => [
        for (final name in list.split(','))
          if (name.trim().isNotEmpty) name.trim(),
      ];

  /// The getter drift generates for table class [table] (`FigureTags` → `figureTags`).
  String getter(String table) => table[0].toLowerCase() + table.substring(1);

  /// [source] without `// …` comments (good enough for this code: no `//` in strings).
  String code(String source) => [
        for (final line in source.split('\n'))
          line.contains('//') ? line.substring(0, line.indexOf('//')) : line,
      ].join('\n');

  RegExp queryOf(String table) => RegExp(
      r'\b(select|selectOnly|into|update|delete|insertAll|insertAllOnConflictUpdate)\(\s*'
      '(?:\\w+\\.)?${getter(table)}\\b');

  final sources = <String, String>{
    for (final entity in Directory(drawingsDir).listSync(recursive: true))
      if (entity is File &&
          entity.path.endsWith('.dart') &&
          !entity.path.endsWith('.g.dart') &&
          !entity.path.endsWith('.steps.dart'))
        entity.path.replaceAll(r'\', '/'): code(entity.readAsStringSync()),
  };

  final tables = names(databaseTables.firstMatch(sources[database]!)![1]!);
  final owners = <String, List<String>>{};
  for (final MapEntry(key: path, value: source) in sources.entries) {
    for (final match in accessorTables.allMatches(source)) {
      for (final table in names(match[1]!)) {
        (owners[table] ??= []).add(path);
      }
    }
  }

  test('the database has the tables the accessors split', () {
    expect(tables, hasLength(10));
  });

  test('every table belongs to exactly one accessor', () {
    for (final table in tables) {
      expect(owners[table], hasLength(1),
          reason: '$table: owned by ${owners[table] ?? 'no accessor'}');
    }
    expect(owners.keys.toSet(), tables.toSet(),
        reason: 'an accessor lists a table the database lacks');
  });

  test('each accessor queries its own tables', () {
    // The check below is meaningful only if the pattern finds the owners' own queries.
    for (final table in tables) {
      final owner = owners[table]!.single;
      expect(queryOf(table).hasMatch(sources[owner]!), isTrue,
          reason: '$owner never queries $table');
    }
  });

  test('no file queries a table outside its accessor', () {
    final offenders = <String>[];
    for (final MapEntry(key: path, value: source) in sources.entries) {
      for (final table in tables) {
        if (path == owners[table]!.single) continue;
        for (final match in queryOf(table).allMatches(source)) {
          offenders.add('$path: ${match[0]}');
        }
      }
    }
    expect(offenders, isEmpty);
  });

  test('raw SQL only in the database migrations', () {
    final offenders = [
      for (final MapEntry(key: path, value: source) in sources.entries)
        if (path != database && rawSql.hasMatch(source)) path,
    ];
    expect(offenders, isEmpty);
  });
}
