// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/stage_set.dart';
import '../domain/stage_set_analysis.dart';
import '../domain/stage_set_library.dart';
import 'stage_set_codec.dart';
import 'stage_set_description_codec.dart';
import 'stories_database.dart';

/// [StageSetLibrary] on a drift database (`stories.sqlite`) plus a file folder (ADR-0004,
/// ADR-0015): flat images are `flats/<flatId>.jpg` under the root.
///
/// Files are written before the rows that point to them and deleted after the rows are gone, so
/// a crash leaves at most an unreferenced file, never a row pointing to a half file. Rows are
/// written with upserts, never replaced: a replace would delete the child rows by cascade.
class DriftStageSetLibrary implements StageSetLibrary {
  /// [closeDatabase]: whether [close] closes the database too (false when it is shared with
  /// the story library, `storiesDatabaseProvider`).
  DriftStageSetLibrary(
    this._db,
    Future<Directory> Function() root, {
    Random? random,
    DateTime Function() clock = DateTime.now,
    bool closeDatabase = true,
  })  : _root = root,
        _random = random ?? Random.secure(),
        _clock = clock,
        _closeDatabase = closeDatabase;

  /// The library in the app's documents folder: [db] (`stories.sqlite`, shared, so not closed
  /// here) and `stories/`.
  factory DriftStageSetLibrary.onDevice(StoriesDatabase db) =>
      DriftStageSetLibrary(
        db,
        () async => Directory(
            '${(await getApplicationDocumentsDirectory()).path}/stories'),
        closeDatabase: false,
      );

  final StoriesDatabase _db;
  final bool _closeDatabase;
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

  /// Closes the [changes] stream (and the database if it owns it).
  Future<void> close() async {
    await _changes.close();
    if (_closeDatabase) await _db.close();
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
  Future<StoredStageSetDescription?> description(StageSetId id) async {
    final row = await (_db.select(_db.stageSetDescriptions)
          ..where((t) => t.stageSetId.equals(id.value)))
        .getSingleOrNull();
    return row == null ? null : _storedOf(row);
  }

  /// The stored description of [row]; null if this version can't read it.
  StoredStageSetDescription? _storedOf(StageSetDescriptionRow row) {
    try {
      final (:description, :analysis) = decodeStageSetDescription(
          row.descriptionJson, row.version, row.familyEdited);
      final applied = row.appliedJson;
      return StoredStageSetDescription(
        description: description,
        analysis: analysis,
        analysedAt: row.analysedAt,
        applied: applied == null ? null : decodeApplied(applied),
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  @override
  Future<Map<StageSetId, DateTime>> analysedStageSets() async => {
        for (final row in await (_db.select(_db.stageSetDescriptions)
              ..where((t) => t.analysedAt.isNotNull()))
            .get())
          StageSetId(row.stageSetId): row.analysedAt!,
      };

  @override
  Future<bool> canStoreDescription(StageSetId id) async {
    final existing = await (_db.select(_db.stageSetDescriptions)
          ..where((t) => t.stageSetId.equals(id.value)))
        .getSingleOrNull();
    return existing == null || existing.version <= descriptionFormatVersion;
  }

  /// Writes [set]'s title and setting (the rest of its row stays) and [description]. A stored
  /// description of a newer version is never replaced (architecture review A8): a
  /// [StateError], and nothing is written.
  Future<void> _writeDescribed(StageSet set, StageSetDescription description,
      {required String source,
      StageSetAnalysis? analysis,
      DateTime? analysedAt,
      AppliedStageSetAnalysis? applied}) async {
    if (!await canStoreDescription(set.id)) {
      throw StateError('The description was written by a newer version');
    }
    await (_db.update(_db.stageSets)..where((t) => t.id.equals(set.id.value)))
        .write(StageSetsCompanion(
            title: Value(set.title), setting: Value(set.setting)));
    await _db
        .into(_db.stageSetDescriptions)
        .insertOnConflictUpdate(StageSetDescriptionsCompanion(
          stageSetId: Value(set.id.value),
          descriptionJson:
              Value(encodeStageSetDescription(description, analysis)),
          version: const Value(descriptionFormatVersion),
          source: Value(source),
          familyEdited: Value(encodeFamilyEdited(description.familyEdited)),
          analysedAt: Value(analysedAt),
          model: Value(analysis?.model),
          appliedJson: Value(applied == null ? null : encodeApplied(applied)),
        ));
  }

  Future<StageSet> _existing(StageSetId id) async =>
      await stageSet(id) ??
      (throw ArgumentError('Unknown stage set: ${id.value}'));

  Future<String?> _sourceOf(StageSetId id) async =>
      (await (_db.select(_db.stageSetDescriptions)
                ..where((t) => t.stageSetId.equals(id.value)))
              .getSingleOrNull())
          ?.source;

  @override
  Future<({StageSet set, StoredStageSetDescription stored})> applyAnalysis(
      StageSetId id, StageSetAnalysis analysis,
      {DateTime? analysedAt}) async {
    final result = await _db.transaction(() async {
      final set = await _existing(id);
      final previous = await description(id);
      final at = (analysedAt ?? _now()).toUtc();
      final applied = applyStageSetAnalysis(
          set, previous?.description, analysis,
          previousApplied: previous?.applied);
      await _writeDescribed(applied.set, applied.description,
          source: await _sourceOf(id) ?? 'ai',
          analysis: analysis,
          analysedAt: at,
          applied: applied.applied);
      return (
        set: applied.set,
        stored: StoredStageSetDescription(
          description: applied.description,
          analysis: analysis,
          analysedAt: at,
          applied: applied.applied,
        ),
      );
    });
    _changed();
    return result;
  }

  @override
  Future<StoredStageSetDescription> editDescription(StageSetId id,
      {String? Function()? summary, TagSet? tags}) async {
    final stored = await _db.transaction(() async {
      final set = await _existing(id);
      final previous = await description(id);
      final edited = familyEditedDescription(
          previous?.description ?? StageSetDescription.empty,
          summary: summary,
          tags: tags);
      await _writeDescribed(set, edited,
          source: await _sourceOf(id) ?? 'family',
          analysis: previous?.analysis,
          analysedAt: previous?.analysedAt,
          applied: previous?.applied);
      return StoredStageSetDescription(
        description: edited,
        analysis: previous?.analysis,
        analysedAt: previous?.analysedAt,
        applied: previous?.applied,
      );
    });
    _changed();
    return stored;
  }

  @override
  Future<({StageSet set, StoredStageSetDescription? stored})> undoAnalysis(
          StageSetId id, StageSetField field, {bool afterRedo = false}) =>
      _rewrite(
          id,
          (set, stored) =>
              undoStageSetField(set, stored, field, afterRedo: afterRedo));

  @override
  Future<({StageSet set, StoredStageSetDescription? stored})> redoAnalysis(
          StageSetId id, StageSetField field) =>
      _rewrite(id, (set, stored) => redoStageSetField(set, stored, field));

  /// Writes what [change] makes of the stage set [id] and its description (null: nothing), in
  /// one transaction; the analysis and its record stay.
  Future<({StageSet set, StoredStageSetDescription? stored})> _rewrite(
      StageSetId id,
      ({StageSet set, StageSetDescription description})? Function(
              StageSet set, StoredStageSetDescription stored)
          change) async {
    final result = await _db.transaction(() async {
      final set = await _existing(id);
      final stored = await description(id);
      if (stored == null) return (set: set, stored: null, changed: false);
      final undone = change(set, stored);
      if (undone == null) return (set: set, stored: stored, changed: false);
      await _writeDescribed(undone.set, undone.description,
          source: await _sourceOf(id) ?? 'ai',
          analysis: stored.analysis,
          analysedAt: stored.analysedAt,
          applied: stored.applied);
      return (
        set: undone.set,
        stored: StoredStageSetDescription(
          description: undone.description,
          analysis: stored.analysis,
          analysedAt: stored.analysedAt,
          applied: stored.applied,
        ),
        changed: true,
      );
    });
    if (result.changed) _changed();
    return (set: result.set, stored: result.stored);
  }

  @override
  Future<List<TagCount>> allTags() async => countTags([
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
  Future<({StageSetId set, ScreenId screen, FlatSlot slot})?> flatOwner(
      FlatId flat) async {
    final row = await (_db.select(_db.stageSetFlatEntries)
          ..where((t) => t.id.equals(flat.value)))
        .getSingleOrNull();
    if (row == null) return null;
    return (
      set: StageSetId(row.stageSetId),
      screen: ScreenId(row.screenId),
      slot: FlatSlot.parse(row.slot),
    );
  }

  @override
  Future<void> deleteAll() async {
    await _db.transaction(() async {
      await _db.delete(_db.stageSetFlatEntries).go();
      await _db.delete(_db.stageSetTags).go();
      await _db.delete(_db.stageSetDescriptions).go();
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
