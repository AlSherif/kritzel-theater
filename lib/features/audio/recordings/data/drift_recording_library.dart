// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceOrigin;
import 'package:path_provider/path_provider.dart';

import '../../playback/playback.dart' show Clip, ClipFormat;
import '../domain/recording.dart';
import '../domain/recording_catalog.dart';
import 'audio_database.dart';

/// [RecordingLibrary] over `audio.sqlite` and a folder of files (plan record-in-place): a
/// recording's file is `<folder>/<id>.m4a`; takes not kept yet are in `<folder>/takes/` and
/// cleared when the library first opens (a take left by an ended app is never kept).
class DriftRecordingLibrary implements RecordingLibrary {
  DriftRecordingLibrary(this._db, this._folder,
      {Random? random, this.closeDatabase = true})
      : _random = random ?? Random.secure();

  /// The library on this device: `audio.sqlite` and `<app documents>/audio/`.
  factory DriftRecordingLibrary.onDevice(AudioDatabase db) =>
      DriftRecordingLibrary(db, () async {
        final dir = await getApplicationDocumentsDirectory();
        return Directory('${dir.path}/audio');
      }, closeDatabase: false);

  final AudioDatabase _db;
  final Future<Directory> Function() _folder;
  final Random _random;

  /// Whether [close] closes the database too (false when its owner closes it).
  final bool closeDatabase;

  final _changes = StreamController<void>.broadcast();
  Future<Directory>? _opened;

  @override
  Stream<void> get changes => _changes.stream;

  Future<Directory> _dir() => _opened ??= () async {
        final dir = await _folder();
        await dir.create(recursive: true);
        final takes = Directory('${dir.path}/takes');
        if (takes.existsSync()) {
          try {
            await takes.delete(recursive: true);
          } on FileSystemException {
            // Left as it is; the next start tries again.
          }
        }
        await takes.create(recursive: true);
        return dir;
      }();

  File _fileOf(Directory dir, String id) => File('${dir.path}/$id.m4a');

  @override
  Future<String> newTakePath() async {
    final dir = await _dir();
    return '${dir.path}/takes/${newRecordingId(_random).value}.m4a';
  }

  @override
  Future<void> discardTake(String path) async {
    final dir = await _dir();
    final file = File(path);
    if (file.parent.absolute.path !=
        Directory('${dir.path}/takes').absolute.path) {
      return;
    }
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      // Cleared at the next start.
    }
  }

  @override
  Future<Recording> add(
    String takePath, {
    required String name,
    required Duration duration,
    RecordingKind kind = RecordingKind.line,
    Duration trimStart = Duration.zero,
    Duration? trimEnd,
  }) async {
    final dir = await _dir();
    final recording = Recording(
      id: newRecordingId(_random),
      name: name,
      kind: kind,
      duration: duration,
      trimStart: trimStart,
      trimEnd: trimEnd,
      createdAt: DateTime.now().toUtc(),
    );
    final target = _fileOf(dir, recording.id.value);
    final take = File(takePath);
    try {
      await take.rename(target.path);
    } on FileSystemException {
      // Another file system (should not happen inside the app's folder): copy, then delete.
      await take.copy(target.path);
      await take.delete();
    }
    try {
      await _db.into(_db.recordings).insert(_rowOf(recording));
    } catch (_) {
      if (target.existsSync()) await target.delete();
      rethrow;
    }
    _changes.add(null);
    return recording;
  }

  @override
  Future<Recording> duplicate(RecordingId id,
      {required Duration trimStart, Duration? trimEnd}) async {
    final dir = await _dir();
    final from = await recording(id);
    final source = _fileOf(dir, id.value);
    if (from == null || !source.existsSync()) {
      throw StateError('No recording ${id.value}');
    }
    final copy = Recording(
      id: newRecordingId(_random),
      name: from.name,
      description: from.description,
      tags: from.tags,
      kind: from.kind,
      duration: from.duration,
      format: from.format,
      trimStart: trimStart,
      trimEnd: trimEnd,
      createdAt: DateTime.now().toUtc(),
    );
    final target = _fileOf(dir, copy.id.value);
    await source.copy(target.path);
    try {
      await _db.transaction(() async {
        await _db.into(_db.recordings).insert(_rowOf(copy));
        for (final tag in copy.tags) {
          await _db.into(_db.recordingTags).insert(
              RecordingTagsCompanion.insert(
                  recordingId: copy.id.value, tag: tag));
        }
      });
    } catch (_) {
      if (target.existsSync()) await target.delete();
      rethrow;
    }
    _changes.add(null);
    return copy;
  }

  @override
  Future<Recording> update(Recording recording) async {
    await _db.transaction(() async {
      final updated = await (_db.update(_db.recordings)
            ..where((r) => r.id.equals(recording.id.value)))
          .write(RecordingsCompanion(
        name: Value(recording.name),
        trimStartMs: Value(recording.trimStart.inMilliseconds),
        trimEndMs: Value(recording.trimEnd?.inMilliseconds),
      ));
      if (updated == 0) {
        throw StateError('No recording ${recording.id.value}');
      }
      await (_db.delete(_db.recordingTags)
            ..where((t) => t.recordingId.equals(recording.id.value)))
          .go();
      for (final tag in recording.tags) {
        await _db.into(_db.recordingTags).insert(RecordingTagsCompanion.insert(
            recordingId: recording.id.value, tag: tag));
      }
    });
    _changes.add(null);
    return (await this.recording(recording.id))!;
  }

  @override
  Future<void> delete(RecordingId id) async {
    final dir = await _dir();
    final deleted = await (_db.delete(_db.recordings)
          ..where((r) => r.id.equals(id.value)))
        .go();
    final file = _fileOf(dir, id.value);
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      // The row is gone; nothing refers to the file any more.
    }
    if (deleted > 0) _changes.add(null);
  }

  @override
  Future<List<Recording>> recordings() async {
    final rows = await (_db.select(_db.recordings)
          ..orderBy([
            (r) => OrderingTerm.desc(r.createdAt),
            (r) => OrderingTerm.asc(r.id),
          ]))
        .get();
    final tags = await _db.select(_db.recordingTags).get();
    final byRecording = <String, List<String>>{};
    for (final t in tags) {
      (byRecording[t.recordingId] ??= []).add(t.tag);
    }
    return [for (final row in rows) _recordingOf(row, byRecording[row.id])];
  }

  @override
  Future<Recording?> recording(RecordingId id) async {
    final row = await (_db.select(_db.recordings)
          ..where((r) => r.id.equals(id.value)))
        .getSingleOrNull();
    if (row == null) return null;
    final tags = await (_db.select(_db.recordingTags)
          ..where((t) => t.recordingId.equals(id.value)))
        .get();
    return _recordingOf(row, [for (final t in tags) t.tag]);
  }

  @override
  Future<Clip?> clipOf(RecordingId id) async {
    final recording = await this.recording(id);
    if (recording == null) return null;
    final file = _fileOf(await _dir(), id.value);
    if (!file.existsSync()) return null;
    return Clip(
      path: file.path,
      format: recording.format,
      duration: recording.duration,
      start: recording.trimStart,
      end: recording.trimEnd,
    );
  }

  /// Closes the change stream (and the database, see [closeDatabase]).
  Future<void> close() async {
    await _changes.close();
    if (closeDatabase) await _db.close();
  }

  static RecordingsCompanion _rowOf(Recording r) => RecordingsCompanion.insert(
        id: r.id.value,
        name: r.name,
        description: Value(r.description),
        transcript: Value(r.transcript),
        kind: r.kind.name,
        durationMs: r.duration.inMilliseconds,
        format: r.format.name,
        trimStartMs: Value(r.trimStart.inMilliseconds),
        trimEndMs: Value(r.trimEnd?.inMilliseconds),
        origin: r.origin.name,
        createdAt: r.createdAt,
      );

  static Recording _recordingOf(RecordingRow row, List<String>? tags) =>
      Recording(
        id: RecordingId(row.id),
        name: row.name,
        description: row.description,
        tags: tags ?? const [],
        transcript: row.transcript,
        kind: RecordingKind.values.asNameMap()[row.kind] ?? RecordingKind.line,
        duration: Duration(milliseconds: row.durationMs),
        format: ClipFormat.values.asNameMap()[row.format] ?? ClipFormat.m4a,
        trimStart: Duration(milliseconds: row.trimStartMs),
        trimEnd: row.trimEndMs == null
            ? null
            : Duration(milliseconds: row.trimEndMs!),
        origin: ResourceOrigin.values.asNameMap()[row.origin] ??
            ResourceOrigin.madeHere,
        createdAt: row.createdAt.toUtc(),
      );
}
