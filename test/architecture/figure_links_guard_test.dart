// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';

/// Architecture review E3 (plan review-fixes-one-tap-story): a review save (`saveFigures`) never
/// loses a row linked to a figure it keeps. The tables are found in SQLite itself (every table
/// with a foreign key to `figures`), so a table a later plan adds is checked without anyone
/// remembering this test: each gets a row for a kept and a removed figure, the save keeps the
/// first unchanged and the cascade takes only the second. The one change on purpose: a kept
/// figure's measured look is its new cut's (`figure_metadata`'s measured columns).
const _text = '2026-12-21T10:00:00.000Z';

void main() {
  const changedOnPurpose = {
    'figure_metadata': {'measured_json', 'measured_version', 'updated_at'},
  };

  late Directory temp;
  late DrawingsDatabase db;
  late DriftDrawingLibrary library;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('figure_links_guard');
    db = DrawingsDatabase(NativeDatabase.memory());
    library = DriftDrawingLibrary(
      db,
      DrawingFiles(() async => Directory('${temp.path}/drawings')),
      inspect: (_) async =>
          (width: 400, height: 300, thumbnail: Uint8List.fromList([7])),
    );
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  FigureDraft draft(int sprite, {FigureId? id, String? name, int x = 10}) =>
      FigureDraft(
        id: id,
        spritePng: Uint8List.fromList([sprite]),
        maskPng: Uint8List.fromList([sprite]),
        box: PixelBox(x: x, y: 20, width: 30, height: 40),
        defaultRole: DefaultRole.actor,
        name: name,
      );

  /// Every table with a foreign key to `figures`, with the key's column.
  Future<Map<String, String>> linkedTables() async {
    final linked = <String, String>{};
    final tables = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name NOT LIKE 'sqlite_%'")
        .get();
    for (final table in tables) {
      final name = table.read<String>('name');
      for (final key
          in await db.customSelect('PRAGMA foreign_key_list("$name")').get()) {
        if (key.read<String>('table') == 'figures') {
          linked[name] = key.read<String>('from');
        }
      }
    }
    return linked;
  }

  /// A row of [table] for figure [id] (in [column]), each other column filled by its type (text
  /// as an ISO time, which the date columns need and every other text column takes).
  Future<void> insertRow(String table, String column, String id) async {
    final columns = await db.customSelect('PRAGMA table_info("$table")').get();
    final names = <String>[];
    final values = <Variable<Object>>[];
    for (final c in columns) {
      final name = c.read<String>('name');
      final type = c.read<String>('type').toUpperCase();
      names.add('"$name"');
      values.add(name == column
          ? Variable<String>(id)
          : type.contains('INT')
              ? Variable<int>(1)
              : type.contains('REAL')
                  ? Variable<double>(1.5)
                  : Variable<String>(_text));
    }
    await db.customStatement(
        'INSERT INTO "$table" (${names.join(', ')}) '
        'VALUES (${List.filled(names.length, '?').join(', ')})',
        [for (final v in values) v.value]);
  }

  Future<List<Map<String, Object?>>> rowsOf(
          String table, String column, String id) async =>
      [
        for (final row in await db.customSelect(
            'SELECT * FROM "$table" WHERE "$column" = ?',
            variables: [Variable<String>(id)]).get())
          row.data,
      ];

  test('a review save keeps every row linked to a kept figure', () async {
    final drawing =
        await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]));
    final [kept, removed] = await library
        .saveFigures(drawing.id, [draft(1, name: 'Fox'), draft(2, x: 200)]);

    final linked = await linkedTables();
    expect(
        linked.keys,
        containsAll([
          'figure_tags',
          'figure_metadata',
          'figure_part_analyses',
          'figure_assessments',
        ]),
        reason: 'the lookup finds the known tables');

    final before = <String, List<Map<String, Object?>>>{};
    for (final MapEntry(key: table, value: column) in linked.entries) {
      for (final id in [kept.id.value, removed.id.value]) {
        if ((await rowsOf(table, column, id)).isEmpty) {
          await insertRow(table, column, id);
        }
      }
      before[table] = await rowsOf(table, column, kept.id.value);
    }

    // Re-cut and renamed, after a new figure; the other figure removed.
    await library.saveFigures(drawing.id, [
      draft(3, x: 300),
      draft(4, id: kept.id, name: 'Fred', x: 12),
    ]);

    for (final MapEntry(key: table, value: column) in linked.entries) {
      final skip = changedOnPurpose[table] ?? const <String>{};
      Map<String, Object?> compared(Map<String, Object?> row) =>
          {...row}..removeWhere((key, _) => skip.contains(key));
      final after = await rowsOf(table, column, kept.id.value);
      expect([
        for (final r in after) compared(r)
      ], [
        for (final r in before[table]!) compared(r)
      ], reason: '$table keeps the kept figure\'s rows');
      expect(await rowsOf(table, column, removed.id.value), isEmpty,
          reason: '$table loses the removed figure\'s rows by cascade');
    }
    expect((await library.figure(kept.id))!.name, 'Fred');
  });
}
