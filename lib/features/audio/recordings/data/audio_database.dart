// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

part 'audio_database.g.dart';

/// The family's recordings (plan record-in-place, schema 1; ADR-0019): one row per recording,
/// its file `<id>.m4a` in `<app documents>/audio/`. Durations and trim points in milliseconds;
/// `kind` a `RecordingKind` name, `format` a `ClipFormat` name, `origin` a `ResourceOrigin` name.
@DataClassName('RecordingRow')
class Recordings extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();

  /// What is said in it; null until transcripts come (M5).
  TextColumn get transcript => text().nullable()();
  TextColumn get kind => text()();
  IntColumn get durationMs => integer()();
  TextColumn get format => text()();
  IntColumn get trimStartMs => integer().withDefault(const Constant(0))();

  /// Null: plays to the file's end.
  IntColumn get trimEndMs => integer().nullable()();
  TextColumn get origin => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The family's tags on recordings, normalized by the domain (`normalizeTags` of `resources`).
@DataClassName('RecordingTagRow')
class RecordingTags extends Table {
  TextColumn get recordingId =>
      text().references(Recordings, #id, onDelete: KeyAction.cascade)();
  TextColumn get tag => text()();

  @override
  Set<Column> get primaryKey => {recordingId, tag};
}

/// `audio.sqlite`, owned by the audio module (ADR-0004, ADR-0019); its tables belong to the part
/// `recordings`.
@DriftDatabase(tables: [Recordings, RecordingTags])
class AudioDatabase extends _$AudioDatabase {
  AudioDatabase(super.executor);

  /// The database in the app's documents folder (`audio.sqlite`), opened on first use.
  factory AudioDatabase.onDevice() => AudioDatabase(LazyDatabase(() async {
        final dir = await getApplicationDocumentsDirectory();
        return NativeDatabase.createInBackground(
          File('${dir.path}/audio.sqlite'),
          // The system temp folder may be out of reach in the app sandbox (Android).
          setup: (db) => db.execute('PRAGMA temp_store = MEMORY'),
        );
      }));

  /// Raise it with a migration step, then run `dart run drift_dev make-migrations` (schema dump
  /// in `drift_schemas/audio/`, helpers for the migration test).
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
