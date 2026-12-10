// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart';

import 'drawings_database.steps.dart';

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
/// order they were saved in. `suggested_role` is `actor`, `prop` or `scenery` (ADR-0011; schema
/// v1 called the column `kind` and stored `character` for an actor). `view` is `side`, `top`,
/// `front` or `none` with `heading_deg` in degrees (side: 0 or 180, top: 0..359, else null;
/// ADR-0012; schema v2 stored `facing` as `left` or `right`).
@DataClassName('FigureRow')
class Figures extends Table {
  TextColumn get id => text()();
  TextColumn get drawingId =>
      text().references(Drawings, #id, onDelete: KeyAction.cascade)();
  TextColumn get suggestedRole => text()();
  TextColumn get name => text().nullable()();
  BoolColumn get speaks => boolean()();
  TextColumn get view => text()();
  IntColumn get headingDeg => integer().nullable()();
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

  /// Raise it with a new step in [migration], then run `dart run drift_dev make-migrations`
  /// (schema dump in `drift_schemas/drawings/`, helpers for the migration test).
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          // Table rebuilds must not trigger cascades; `beforeOpen` turns the checks back on.
          await customStatement('PRAGMA foreign_keys = OFF');
          await transaction(() => _upgrade(m, from, to));
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  static final _upgrade = stepByStep(
    // v2 (ADR-0011): `kind` becomes `suggested_role` (`character` → `actor`), `can_speak`
    // becomes `speaks`.
    from1To2: (m, schema) async {
      await m.alterTable(TableMigration(
        schema.figures,
        columnTransformer: {
          schema.figures.suggestedRole: const CustomExpression<String>(
              "CASE kind WHEN 'character' THEN 'actor' ELSE kind END"),
          schema.figures.speaks: const CustomExpression<bool>('can_speak'),
        },
      ));
    },
    // v3 (ADR-0012): `facing` becomes `view` + `heading_deg` (`right` → side/0, `left` →
    // side/180).
    from2To3: (m, schema) async {
      await m.alterTable(TableMigration(
        schema.figures,
        columnTransformer: {
          schema.figures.view: const CustomExpression<String>("'side'"),
          schema.figures.headingDeg: const CustomExpression<int>(
              "CASE facing WHEN 'left' THEN 180 ELSE 0 END"),
        },
        newColumns: [schema.figures.view, schema.figures.headingDeg],
      ));
    },
  );
}
