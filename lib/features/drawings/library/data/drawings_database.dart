// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart';

import 'drawings_database.steps.dart';
import 'row_codec.dart';

part 'drawings_database.g.dart';

/// Cropped drawings. `origin` is `scanned`, `without_actors` (then `source_id` is set) or
/// `backdrop_image` (a saved backdrop's flat image, linked from `backdrops.flat_drawing_id`).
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

/// Figures cut out of a drawing; the box is in the drawing's pixels. `save_order` is the order
/// they were saved in (schema v13, plan review-fixes-one-tap-story; before, the rowid): each write
/// takes the next value, a review save gives every cut-out it saves a new one in the drafts' order
/// and updates a kept figure's row in place, so the rows linked to it stay. `default_role` is `fixed`, `movable` or `actor` with `makes_sounds`
/// (ADR-0015 as amended 2026-12-11; schema v2–v7 stored `suggested_role` `scenery`, `prop` or
/// `actor` with `speaks`, schema v1 `kind` with `character` and `can_speak`). `view` is `side`, `top`,
/// `front` or `none` with `heading_deg` in degrees (side: 0 or 180, top: 0..359, else null;
/// ADR-0012; schema v2 stored `facing` as `left` or `right`). `plate` is null for a cut-out, or
/// `all` (the drawing's automatic background plate) or `chosen` (a plate with the figures of
/// `plate_removed_json`, a JSON list of figure ids, painted out) for a background plate (schema
/// v7, ADR-0015; its sprite is a JPEG, it has no mask). `family_edited` lists the fields the
/// family set itself, comma-separated (`name`, `defaultRole`, `makesSounds`, `orientation`;
/// schema v9, plan ai-scan): the AI scan never overwrites them. `found_by_ai` marks a figure the
/// review's cut assist cut from the AI scan's box (schema v11, plan scan-follow-ups).
@DataClassName('FigureRow')
class Figures extends Table {
  TextColumn get id => text()();
  TextColumn get drawingId =>
      text().references(Drawings, #id, onDelete: KeyAction.cascade)();
  TextColumn get defaultRole => text()();
  TextColumn get name => text().nullable()();
  BoolColumn get makesSounds => boolean()();
  TextColumn get view => text()();
  IntColumn get headingDeg => integer().nullable()();
  IntColumn get boxX => integer()();
  IntColumn get boxY => integer()();
  IntColumn get boxW => integer()();
  IntColumn get boxH => integer()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get plate => text().nullable()();
  TextColumn get plateRemovedJson => text().nullable()();
  TextColumn get familyEdited => text().withDefault(const Constant(''))();
  BoolColumn get foundByAi => boolean().withDefault(const Constant(false))();
  IntColumn get saveOrder => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Saved backdrops (ADR-0013; schema v4 replaces `scenery_layouts`). Base and items are JSON
/// (one owner, small lists, no joins needed). `flat_drawing_id` is the flat image (a drawing with
/// origin `backdrop_image`), null until rendered; `source_drawing_id` is the drawing of a drawing
/// base, so the backdrop goes with it.
@DataClassName('BackdropRow')
class Backdrops extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().nullable()();
  TextColumn get baseJson => text()();
  TextColumn get itemsJson => text()();
  @ReferenceName('flatOfBackdrops')
  TextColumn get flatDrawingId => text()
      .nullable()
      .references(Drawings, #id, onDelete: KeyAction.setNull)();
  @ReferenceName('basedBackdrops')
  TextColumn get sourceDrawingId => text()
      .nullable()
      .references(Drawings, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The family's tags on figures (schema v5), normalized by the domain (`tags.dart`): unique per
/// figure case-insensitively, so the primary key only guards against exact duplicates.
@DataClassName('FigureTagRow')
class FigureTags extends Table {
  TextColumn get figureId =>
      text().references(Figures, #id, onDelete: KeyAction.cascade)();
  TextColumn get tag => text()();

  @override
  Set<Column> get primaryKey => {figureId, tag};
}

/// The family's tags on saved backdrops (schema v5), like [FigureTags].
@DataClassName('BackdropTagRow')
class BackdropTags extends Table {
  TextColumn get backdropId =>
      text().references(Backdrops, #id, onDelete: KeyAction.cascade)();
  TextColumn get tag => text()();

  @override
  Set<Column> get primaryKey => {backdropId, tag};
}

/// Metadata of figures (schema v6, ADR-0014): versioned JSON sections read by
/// `metadata_codec.dart`. `measured_json` is the measured look of rules version
/// `measured_version`; `description_json` (carrying its own version) comes from the M3 AI scan or
/// the family (`description_source`: `ai` or `family`). A row exists once a section is written.
@DataClassName('FigureMetadataRow')
class FigureMetadataEntries extends Table {
  @override
  String get tableName => 'figure_metadata';

  TextColumn get figureId =>
      text().references(Figures, #id, onDelete: KeyAction.cascade)();
  TextColumn get measuredJson => text().nullable()();
  IntColumn get measuredVersion => integer().nullable()();
  TextColumn get descriptionJson => text().nullable()();
  TextColumn get descriptionSource => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {figureId};
}

/// Metadata of drawings (schema v6, ADR-0014), like [FigureMetadataEntries].
@DataClassName('DrawingMetadataRow')
class DrawingMetadataEntries extends Table {
  @override
  String get tableName => 'drawing_metadata';

  TextColumn get drawingId =>
      text().references(Drawings, #id, onDelete: KeyAction.cascade)();
  TextColumn get measuredJson => text().nullable()();
  IntColumn get measuredVersion => integer().nullable()();
  TextColumn get descriptionJson => text().nullable()();
  TextColumn get descriptionSource => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {drawingId};
}

/// The AI scan record of a drawing (schema v9, ADR-0017 as amended by plan ai-scan): one row per
/// drawing, replaced when it is analysed again. `result_json` is the parsed answer (extras
/// included), `applied_json` what applying it changed (per field the value before and the AI's)
/// and the findings no figure matched; both read by `analysis_codec.dart`. Text only: no image
/// data, no prompt.
@DataClassName('DrawingAnalysisRow')
class DrawingAnalyses extends Table {
  TextColumn get drawingId =>
      text().references(Drawings, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get analysedAt => dateTime()();
  TextColumn get model => text()();
  IntColumn get formatVersion => integer()();
  TextColumn get language => text()();
  TextColumn get resultJson => text()();
  TextColumn get appliedJson => text()();

  @override
  Set<Column> get primaryKey => {drawingId};
}

/// The parts record of a figure (schema v10, plan figure-parts): one row per figure, replaced
/// when its parts are asked for again. `result_json` is the parsed answer (extras included),
/// `before_json` the figure's parts before it (for the undo); both read by
/// `parts_record_codec.dart`. Text only: no image data, no prompt.
@DataClassName('FigurePartAnalysisRow')
class FigurePartAnalyses extends Table {
  TextColumn get figureId =>
      text().references(Figures, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get analysedAt => dateTime()();
  TextColumn get model => text()();
  IntColumn get formatVersion => integer()();
  TextColumn get language => text()();
  TextColumn get resultJson => text()();
  TextColumn get beforeJson => text()();

  @override
  Set<Column> get primaryKey => {figureId};
}

/// The assessment record of a figure (schema v12, plan ask-the-ai-again): one row per figure,
/// the latest "Ask the AI again" answer, replaced when it is asked again. `result_json` is the
/// parsed answer (extras included), `applied_json` what applying it changed (per field the value
/// before and the AI's, for the undo); both read by `figure_assessment_codec.dart`. Text only: no
/// image data, no prompt.
@DataClassName('FigureAssessmentRow')
class FigureAssessments extends Table {
  TextColumn get figureId =>
      text().references(Figures, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get assessedAt => dateTime()();
  TextColumn get model => text()();
  IntColumn get formatVersion => integer()();
  TextColumn get language => text()();
  TextColumn get resultJson => text()();
  TextColumn get appliedJson => text()();

  @override
  Set<Column> get primaryKey => {figureId};
}

/// `drawings.sqlite`, owned by the drawings module (ADR-0004).
@DriftDatabase(tables: [
  Drawings,
  Figures,
  Backdrops,
  FigureTags,
  BackdropTags,
  FigureMetadataEntries,
  DrawingMetadataEntries,
  DrawingAnalyses,
  FigurePartAnalyses,
  FigureAssessments,
])
class DrawingsDatabase extends _$DrawingsDatabase {
  DrawingsDatabase(super.executor);

  /// Raise it with a new step in [migration], then run `dart run drift_dev make-migrations`
  /// (schema dump in `drift_schemas/drawings/`, helpers for the migration test).
  @override
  int get schemaVersion => 13;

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
    // v4 (ADR-0013): every scenery layout becomes a saved backdrop on paper with the same id,
    // name, items (each given a stable item id) and creation time; the old table goes.
    from3To4: (m, schema) async {
      await m.createTable(schema.backdrops);
      final layouts = await m.database
          .customSelect('SELECT id, name, fill_json, items_json, created_at '
              'FROM scenery_layouts ORDER BY rowid')
          .get();
      for (final row in layouts) {
        final createdAt = row.read<String>('created_at');
        await m.database.customInsert(
          'INSERT INTO backdrops (id, name, base_json, items_json, flat_drawing_id, '
          'source_drawing_id, created_at, updated_at) VALUES (?, ?, ?, ?, NULL, NULL, ?, ?)',
          variables: [
            Variable<String>(row.read<String>('id')),
            Variable<String>(row.readNullable<String>('name')),
            Variable<String>(
                paperBaseJsonFromLayoutFill(row.read<String>('fill_json'))),
            Variable<String>(itemsJsonWithIds(row.read<String>('items_json'))),
            Variable<String>(createdAt),
            Variable<String>(createdAt),
          ],
        );
      }
      await m.deleteTable('scenery_layouts');
    },
    // v5: the family's tags on figures and saved backdrops, in a join table per item type.
    from4To5: (m, schema) async {
      await m.createTable(schema.figureTags);
      await m.createTable(schema.backdropTags);
    },
    // v6 (ADR-0014): metadata of figures and drawings; the background backfill measures them.
    from5To6: (m, schema) async {
      await m.createTable(schema.figureMetadata);
      await m.createTable(schema.drawingMetadata);
    },
    // v7 (ADR-0015): background plates are figures; existing rows are cut-outs (null). The
    // backfill makes each scanned drawing's automatic plate.
    from6To7: (m, schema) async {
      await m.addColumn(schema.figures, schema.figures.plate);
      await m.addColumn(schema.figures, schema.figures.plateRemovedJson);
    },
    // v8 (ADR-0015 as amended 2026-12-11): the suggested role becomes the default role a figure
    // starts with in a stage set (scenery → fixed, prop → movable, actor → actor; an unknown
    // value read as an actor before, so it stays one), `speaks` becomes `makes_sounds`.
    from7To8: (m, schema) async {
      await m.alterTable(TableMigration(
        schema.figures,
        columnTransformer: {
          schema.figures.defaultRole: const CustomExpression<String>(
              "CASE suggested_role WHEN 'scenery' THEN 'fixed' "
              "WHEN 'prop' THEN 'movable' ELSE 'actor' END"),
          schema.figures.makesSounds: const CustomExpression<bool>('speaks'),
        },
        newColumns: [schema.figures.defaultRole, schema.figures.makesSounds],
      ));
    },
    // v9 (plan ai-scan): the AI scan's record per drawing, and the fields the family set on a
    // figure. Every stored name was typed by the family (no AI existed), so it is marked; roles,
    // "makes sounds" and orientation stay unmarked (they were set automatically).
    from8To9: (m, schema) async {
      await m.addColumn(schema.figures, schema.figures.familyEdited);
      await m.database.customStatement(
          "UPDATE figures SET family_edited = 'name' WHERE name IS NOT NULL");
      await m.createTable(schema.drawingAnalyses);
    },
    // v10 (plan figure-parts): the parts record per figure.
    from9To10: (m, schema) async {
      await m.createTable(schema.figurePartAnalyses);
    },
    // v11 (plan scan-follow-ups): the "found by the AI" mark. Existing figures stay unmarked:
    // which cut came from the AI's box can't be reconstructed.
    from10To11: (m, schema) async {
      await m.addColumn(schema.figures, schema.figures.foundByAi);
    },
    // v12 (plan ask-the-ai-again): the assessment record per figure.
    from11To12: (m, schema) async {
      await m.createTable(schema.figureAssessments);
    },
    // v13 (plan review-fixes-one-tap-story, review E3): the save order becomes a column, taken
    // from the rowid, so a review save can update kept figures in place (their linked rows
    // stay). The rebuild keeps every row and id; foreign keys are off, so nothing cascades.
    from12To13: (m, schema) async {
      await m.alterTable(TableMigration(
        schema.figures,
        columnTransformer: {
          schema.figures.saveOrder: const CustomExpression<int>('rowid'),
        },
        newColumns: [schema.figures.saveOrder],
      ));
    },
  );
}
