// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart';

part 'drawings_database.g.dart';

/// Cropped drawings. `origin` is `scanned` or `without_actors` (then `source_id` is set).
@DataClassName('DrawingRow')
class Drawings extends Table {
  TextColumn get id => text()();
  IntColumn get widthPx => integer()();
  IntColumn get heightPx => integer()();
  TextColumn get origin => text()();
  TextColumn get sourceId => text()
      .nullable()
      .references(Drawings, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Figures cut out of a drawing; the box is in the drawing's pixels. Row order (rowid) is the
/// order they were saved in.
@DataClassName('FigureRow')
class Figures extends Table {
  TextColumn get id => text()();
  TextColumn get drawingId =>
      text().references(Drawings, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => text()();
  TextColumn get name => text().nullable()();
  BoolColumn get canSpeak => boolean()();
  TextColumn get facing => text()();
  IntColumn get boxX => integer()();
  IntColumn get boxY => integer()();
  IntColumn get boxW => integer()();
  IntColumn get boxH => integer()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Composed backdrops. Fill and items are JSON (one owner, small lists, no joins needed).
@DataClassName('LayoutRow')
class SceneryLayouts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().nullable()();
  TextColumn get fillJson => text()();
  TextColumn get itemsJson => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// `drawings.sqlite`, owned by the drawings module (ADR-0004).
@DriftDatabase(tables: [Drawings, Figures, SceneryLayouts])
class DrawingsDatabase extends _$DrawingsDatabase {
  DrawingsDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
