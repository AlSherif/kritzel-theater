// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/stage_set.dart';
import '../domain/stage_set_library.dart';
import '../domain/stage_set_tags.dart';
import 'stage_set_codec.dart';
import 'stories_database.dart';

/// [StageSetLibrary] on a drift database (`stories.sqlite`) plus a file folder (ADR-0004,
/// ADR-0015): flat images are `flats/<flatId>.jpg` under the root.
///
/// Files are written before the rows that point to them and deleted after the rows are gone, so
/// a crash leaves at most an unreferenced file, never a row pointing to a half file. Rows are
/// written with upserts, never replaced: a replace would delete the child rows by cascade.
class DriftStageSetLibrary implements StageSetLibrary {
  DriftStageSetLibrary(
    this._db,
    Future<Directory> Function() root, {
    Random? random,
    DateTime Function() clock = DateTime.now,
  })  : _root = root,
        _random = random ?? Random.secure(),
        _clock = clock;

  /// The library in the app's documents folder: `stories.sqlite` and `stories/`.
  factory DriftStageSetLibrary.onDevice() {
    final documents = getApplicationDocumentsDirectory;
    return DriftStageSetLibrary(
      StoriesDatabase(LazyDatabase(() async {
        final dir = await documents();
        return NativeDatabase.createInBackground(
          File('${dir.path}/stories.sqlite'),
          // The system temp folder may be out of reach in the app sandbox (Android).
          setup: (db) => db.execute('PRAGMA temp_store = MEMORY'),
        );
      })),
      () async => Directory('${(await documents()).path}/stories'),
    );
  }

  final StoriesDatabase _db;
  final Future<Directory> Function() _root;
  Future<Directory>? _resolvedRoot;
  final Random _random;
  final DateTime Function() _clock;
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  DateTime _now() => _clock().toUtc();

  void _changed() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// Closes the database and the [changes] stream.
  Future<void> close() async {
    await _changes.close();
    await _db.close();
  }

  Future<Directory> get _rootDir => _resolvedRoot ??= _root();

  Future<File> _flatFile(String flatId) async =>
      File('${(await _rootDir).path}/flats/$flatId.jpg');

  Future<void> _deleteFlatFiles(Iterable<String> flatIds) async {
    for (final id in flatIds) {
      try {
        await (await _flatFile(id)).delete();
      } on PathNotFoundException {
        // Already gone.
      }
    }
  }

  @override
  Future<List<StageSet>> stageSets() async {
    final rows = await (_db.select(_db.stageSets)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .get();
    final tags = await _tags(null);
    return [
      for (final row in rows)
        if (_fromRow(row, tags[row.id] ?? const []) case final set?) set
    ];
  }

  @override
  Future<bool> showsFigure(String figureId) async {
    for (final row in await _db.select(_db.stageSets).get()) {
      final set = _fromRow(row, const []);
      if (set == null
          ? row.screensJson.contains(figureId)
          : set.usedFigures.contains(figureId)) {
        return true;
      }
    }
    return false;
  }

  @override
  Future<StageSet?> stageSet(StageSetId id) async {
    final row = await (_db.select(_db.stageSets)
          ..where((t) => t.id.equals(id.value)))
        .getSingleOrNull();
    if (row == null) return null;
    return _fromRow(row, (await _tags([row.id]))[row.id] ?? const []);
  }

  Future<Map<String, List<String>>> _tags(List<String>? ids) async {
    final query = _db.select(_db.stageSetTags);
    if (ids != null) query.where((t) => t.stageSetId.isIn(ids));
    final tags = <String, List<String>>{};
    for (final row in await query.get()) {
      (tags[row.stageSetId] ??= []).add(row.tag);
    }
    return tags;
  }

  /// The stage set of [row]; null if its screens can't be read (written by a newer app
  /// version, or damaged), so one such row hides only itself.
  StageSet? _fromRow(StageSetRow row, List<String> tags) {
    try {
      return StageSet(
        id: StageSetId(row.id),
        title: row.title,
        setting: row.setting,
        screens: decodeScreens(row.screensJson, row.screensVersion),
        tags: tags,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  @override
  Future<StageSet> save(StageSet set) async {
    var oldFlats = <String>[];
    final saved = await _db.transaction(() async {
      final previous = await stageSet(set.id);
      final now = _now();
      final saved = set.withChanges(
        createdAt: previous?.createdAt ?? set.createdAt.toUtc(),
        updatedAt: previous == null || now.isAfter(previous.updatedAt)
            ? now
            : previous.updatedAt.add(const Duration(milliseconds: 1)),
      );
      await _db.into(_db.stageSets).insertOnConflictUpdate(StageSetsCompanion(
            id: Value(saved.id.value),
            title: Value(saved.title),
            setting: Value(saved.setting),
            screensJson: Value(encodeScreens(saved.screens)),
            screensVersion: const Value(screensFormatVersion),
            createdAt: Value(saved.createdAt),
            updatedAt: Value(saved.updatedAt),
          ));
      await _writeTags(saved.id, saved.tags);
      // Flat images of screens that are gone go too.
      final screens = [for (final s in saved.screens) s.id.value];
      final gone = _db.select(_db.stageSetFlatEntries)
        ..where((t) =>
            t.stageSetId.equals(saved.id.value) & t.screenId.isNotIn(screens));
      oldFlats = await gone.map((row) => row.id).get();
      if (oldFlats.isNotEmpty) {
        await (_db.delete(_db.stageSetFlatEntries)
              ..where((t) => t.id.isIn(oldFlats)))
            .go();
      }
      return saved;
    });
    await _deleteFlatFiles(oldFlats);
    _changed();
    return saved;
  }

  Future<void> _writeTags(StageSetId id, List<String> tags) async {
    await (_db.delete(_db.stageSetTags)
          ..where((t) => t.stageSetId.equals(id.value)))
        .go();
    await _db.batch((batch) => batch.insertAll(_db.stageSetTags, [
          for (final tag in tags)
            StageSetTagsCompanion.insert(stageSetId: id.value, tag: tag),
        ]));
  }

  @override
  Future<StageSet> setTags(StageSetId id, List<String> tags) async {
    final updated = await _db.transaction(() async {
      final current = await stageSet(id);
      if (current == null) {
        throw ArgumentError('Unknown stage set: ${id.value}');
      }
      final updated = current.withChanges(tags: tags);
      await _writeTags(id, updated.tags);
      return updated;
    });
    _changed();
    return updated;
  }

  @override
  Future<void> delete(StageSetId id) async {
    final flats = await _db.transaction(() async {
      final flats = await (_db.select(_db.stageSetFlatEntries)
            ..where((t) => t.stageSetId.equals(id.value)))
          .map((row) => row.id)
          .get();
      final deleted = await (_db.delete(_db.stageSets)
            ..where((t) => t.id.equals(id.value)))
          .go();
      return deleted == 0 ? null : flats;
    });
    if (flats == null) return;
    await _deleteFlatFiles(flats);
    _changed();
  }

  @override
  Future<List<StageSetTagCount>> allTags() async => countStageSetTags([
        for (final row in await _db.select(_db.stageSetTags).get()) [row.tag],
      ]);

  @override
  Future<FlatId?> flatId(
      StageSetId id, ScreenId screen, FlatSlot slot, String recipeJson) async {
    final row = await (_db.select(_db.stageSetFlatEntries)
          ..where((t) =>
              t.stageSetId.equals(id.value) &
              t.screenId.equals(screen.value) &
              t.slot.equals(slot.value)))
        .getSingleOrNull();
    if (row == null || row.recipeJson != recipeJson) return null;
    return FlatId(row.id);
  }

  @override
  Future<FlatId?> storeFlat(StageSetId id, ScreenId screen, FlatSlot slot,
      String recipeJson, Uint8List jpeg) async {
    if (!_isJpeg(jpeg)) throw ArgumentError('Not a JPEG image');
    final flatId = newStageSetId(_random);
    final file = await _flatFile(flatId);
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(jpeg, flush: true);
    await temp.rename(file.path);
    final old = await _db.transaction(() async {
      // The stage set or this screen may be gone (saved without it while this was painted).
      final current = await stageSet(id);
      if (current == null || !current.screens.any((s) => s.id == screen)) {
        return null;
      }
      final previous = await (_db.select(_db.stageSetFlatEntries)
            ..where((t) =>
                t.stageSetId.equals(id.value) &
                t.screenId.equals(screen.value) &
                t.slot.equals(slot.value)))
          .getSingleOrNull();
      if (previous != null) {
        await (_db.delete(_db.stageSetFlatEntries)
              ..where((t) => t.id.equals(previous.id)))
            .go();
      }
      await _db
          .into(_db.stageSetFlatEntries)
          .insert(StageSetFlatEntriesCompanion.insert(
            id: flatId,
            stageSetId: id.value,
            screenId: screen.value,
            slot: slot.value,
            recipeJson: recipeJson,
          ));
      return [if (previous != null) previous.id];
    });
    if (old == null) {
      await _deleteFlatFiles([flatId]);
      return null;
    }
    await _deleteFlatFiles(old);
    _changed();
    return FlatId(flatId);
  }

  @override
  Future<Uint8List?> flatBytes(FlatId flat) async {
    // Only names this library made (hex ids) are files of it.
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(flat.value)) return null;
    try {
      return await (await _flatFile(flat.value)).readAsBytes();
    } on PathNotFoundException {
      return null;
    }
  }

  @override
  Future<void> deleteAll() async {
    await _db.transaction(() async {
      await _db.delete(_db.stageSetFlatEntries).go();
      await _db.delete(_db.stageSetTags).go();
      await _db.delete(_db.stageSets).go();
    });
    final dir = await _rootDir;
    if (await dir.exists()) await dir.delete(recursive: true);
    _changed();
  }
}

/// Whether [bytes] start like a JPEG file (SOI marker).
bool _isJpeg(Uint8List bytes) =>
    bytes.length > 3 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xD8 &&
    bytes[2] == 0xFF;
