// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

import 'stories_database.steps.dart';

part 'stories_database.g.dart';

/// Stage sets (ADR-0015). The screens are versioned JSON (`stage_set_codec.dart`; one owner,
/// small lists, no joins needed); `screens_version` is the version they were written in.
@DataClassName('StageSetRow')
class StageSets extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().nullable()();
  TextColumn get setting => text().nullable()();
  TextColumn get screensJson => text()();
  IntColumn get screensVersion => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The family's tags on stage sets, normalized by the domain (`normalizeTags` of `resources`): unique per
/// stage set case-insensitively, so the primary key only guards against exact duplicates.
@DataClassName('StageSetTagRow')
class StageSetTags extends Table {
  TextColumn get stageSetId =>
      text().references(StageSets, #id, onDelete: KeyAction.cascade)();
  TextColumn get tag => text()();

  @override
  Set<Column> get primaryKey => {stageSetId, tag};
}

/// Flat images of a stage set's screens: one per screen and slot (`screen` or `tile-0` …
/// `tile-2`), rendered from `recipe_json` (canonical JSON, `stage_set_flats.dart`). The JPEG is
/// `flats/<id>.jpg` in the stories folder.
@DataClassName('StageSetFlatRow')
class StageSetFlatEntries extends Table {
  @override
  String get tableName => 'stage_set_flats';

  TextColumn get id => text()();
  TextColumn get stageSetId =>
      text().references(StageSets, #id, onDelete: KeyAction.cascade)();
  TextColumn get screenId => text()();
  TextColumn get slot => text()();
  TextColumn get recipeJson => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
        {stageSetId, screenId, slot},
      ];
}

/// A stage set's description and its last AI analysis (plan stage-set-drafts, Decision 5; schema
/// 2): one row per stage set, apart from the stage set format, which stays unchanged.
/// `description_json` (version `version`, `stage_set_description_codec.dart`) holds the summary,
/// the tags and the whole analysis as the AI answered it; `family_edited` the fields the family
/// set (comma-separated); `applied_json` the values before and after the last analysis.
@DataClassName('StageSetDescriptionRow')
class StageSetDescriptions extends Table {
  TextColumn get stageSetId =>
      text().references(StageSets, #id, onDelete: KeyAction.cascade)();
  TextColumn get descriptionJson => text()();
  IntColumn get version => integer()();

  /// Who wrote it first: `ai` or `family`.
  TextColumn get source => text()();
  TextColumn get familyEdited => text().withDefault(const Constant(''))();
  DateTimeColumn get analysedAt => dateTime().nullable()();
  TextColumn get model => text().nullable()();
  TextColumn get appliedJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {stageSetId};
}

/// The family's stories (plan story-store, schema 3; owned by the `library` part, ADR-0018): one
/// row per story, the whole story in the storage format (`story_storage_codec.dart`, ADR-0006)
/// in `document_json`, written in version `format_version`. Title, language and dates are
/// copies for the list, so a story of a newer format still shows.
@DataClassName('StoryRow')
class Stories extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get language => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get documentJson => text()();
  IntColumn get formatVersion => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// What each story uses (plan story-store, schema 3; owned by the `library` part): one row per
/// story and resource (`kind` a `ResourceKind` name, `ref` its owner's id; a screen
/// `<stageSetId>/<screenId>`), written with the story in one transaction and gone with it. The
/// index answers "where is this used".
@DataClassName('StoryUseRow')
@TableIndex(name: 'story_uses_by_ref', columns: {#kind, #ref})
class StoryUses extends Table {
  TextColumn get storyId =>
      text().references(Stories, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => text()();
  TextColumn get ref => text()();

  @override
  Set<Column> get primaryKey => {storyId, kind, ref};
}

/// `stories.sqlite`, owned by the stories module (ADR-0004, ADR-0015); each table belongs to one
/// part (ADR-0018): the stage set tables to `stage_sets`, [Stories] and [StoryUses] to `library`.
@DriftDatabase(tables: [
  StageSets,
  StageSetTags,
  StageSetFlatEntries,
  StageSetDescriptions,
  Stories,
  StoryUses,
])
class StoriesDatabase extends _$StoriesDatabase {
  StoriesDatabase(super.executor);

  /// The database in the app's documents folder (`stories.sqlite`), opened on first use. The app
  /// opens it once and shares it between the parts (`storiesDatabaseProvider`).
  factory StoriesDatabase.onDevice() => StoriesDatabase(LazyDatabase(() async {
        final dir = await getApplicationDocumentsDirectory();
        return NativeDatabase.createInBackground(
          File('${dir.path}/stories.sqlite'),
          // The system temp folder may be out of reach in the app sandbox (Android).
          setup: (db) => db.execute('PRAGMA temp_store = MEMORY'),
        );
      }));

  /// Raise it with a new step in [migration], then run `dart run drift_dev make-migrations`
  /// (schema dump in `drift_schemas/stories/`, helpers for the migration test).
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          await transaction(() => _upgrade(m, from, to));
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  static final _upgrade = stepByStep(
    // v2 (plan stage-set-drafts): stage set descriptions and their AI analysis, additive.
    from1To2: (m, schema) async {
      await m.createTable(schema.stageSetDescriptions);
    },
    // v3 (plan story-store): the story store and what each story uses, additive.
    from2To3: (m, schema) async {
      await m.createTable(schema.stories);
      await m.createTable(schema.storyUses);
      await m.createIndex(schema.storyUsesByRef);
    },
  );
}
