// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../../stage_sets/stage_sets_data.dart';
import '../domain/story.dart';
import '../domain/story_library.dart';
import '../domain/story_versions.dart';
import '../domain/story_uses.dart';
import 'story_storage_codec.dart';
import 'story_store_access.dart';

/// [StoryLibrary] on the tables `stories` and `story_uses` of `stories.sqlite` (plan story-store,
/// Decision 1): a story is its storage document ([encodeStory], ADR-0006) plus copies of its
/// title, language and dates for the list; its uses ([storyUses]) are written with it in one
/// transaction and go with it by cascade.
///
/// Rows are written with upserts, never replaced: a replace would delete the uses by cascade
/// outside the transaction's own rewrite. A row's `format_version` is the version of the app
/// that wrote it: a row a newer app wrote is read as far as this version understands it and
/// never rewritten here; saving an edit of it stores a new story based on it (ADR-0026, rule 2).
class DriftStoryLibrary implements StoryLibrary {
  /// [closeDatabase]: whether [close] closes the database too (false when it is shared with the
  /// stage set library, whose provider owns it).
  DriftStoryLibrary(
    StoriesDatabase db, {
    DateTime Function() clock = DateTime.now,
    bool closeDatabase = true,
    String Function() newId = newStoryId,
  })  : _db = StoryStoreAccess(db),
        _database = db,
        _clock = clock,
        _newId = newId,
        _closeDatabase = closeDatabase;

  /// The part's own tables (only these are queried here).
  final StoryStoreAccess _db;
  final StoriesDatabase _database;
  final DateTime Function() _clock;
  final String Function() _newId;
  final bool _closeDatabase;
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  void _changed() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// Closes the [changes] stream (and the database if it owns it).
  Future<void> close() async {
    await _changes.close();
    if (_closeDatabase) await _database.close();
  }

  @override
  Future<List<StorySummary>> stories() async {
    final rows = await (_db.select(_db.stories)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .get();
    return [
      for (final row in rows)
        switch (_read(row)) {
          (story: final story?, problem: _) => StorySummary(
              id: StoryId(row.id),
              title: story.title,
              language: story.language,
              createdAt: story.createdAt,
              updatedAt: story.updatedAt,
              sources: story.sources,
              marks: story.marks,
              basedOn: story.basedOn,
              madeByNewerVersion: story.madeByNewerVersion,
              audience: story.audience),
          (story: null, :final problem) => StorySummary(
              id: StoryId(row.id),
              title: row.title,
              language: row.language,
              createdAt: row.createdAt.toUtc(),
              updatedAt: row.updatedAt.toUtc(),
              marks: marksOf(row.marks),
              basedOn: switch (row.basedOn) {
                final id? => StoryId(id),
                null => null,
              },
              problem: problem),
        },
    ];
  }

  @override
  Future<Story?> story(StoryId id) async {
    final row = await _row(id);
    if (row == null) return null;
    return switch (_read(row)) {
      (story: final story?, problem: _) => story,
      (story: null, :final problem) => throw StoryUnreadable(problem!),
    };
  }

  Future<StoryRow?> _row(StoryId id) =>
      (_db.select(_db.stories)..where((t) => t.id.equals(id.value)))
          .getSingleOrNull();

  /// The story of [row] (one of a newer version as far as it is understood), or why it can't
  /// be read here.
  ({Story? story, StoryRowProblem? problem}) _read(StoryRow row) {
    try {
      return (story: decodeStory(jsonDecode(row.documentJson)), problem: null);
    } on StoryFormatException catch (e) {
      return (
        story: null,
        problem: switch (e.problem) {
          StoryFormatProblem.newerVersion => StoryRowProblem.newerVersion,
          StoryFormatProblem.olderVersion => StoryRowProblem.outdated,
          _ => StoryRowProblem.damaged,
        }
      );
    } on FormatException {
      return (story: null, problem: StoryRowProblem.damaged);
    }
  }

  @override
  Future<Story> save(Story story) async {
    if (story.brief case final brief? when !brief.withinLimits) {
      throw ArgumentError.value(
          story.id.value, 'story', 'Its brief is over StoryBriefLimits');
    }
    final content = story.content;
    switch (content) {
      case ScriptedStory(:final script):
        if (validateScript(script) case InvalidScript(:final issues)) {
          throw StoryNotSaved(issues);
        }
    }
    final now = _clock().toUtc();
    final stored = await _db.transaction(() async {
      final stored = await _row(story.id);
      if (stored != null &&
          _read(stored).problem == StoryRowProblem.newerVersion) {
        throw const StoryUnreadable(StoryRowProblem.newerVersion);
      }
      // A story a newer app wrote stays as it is; the edit becomes a new story in its chain
      // that keeps what this version doesn't know and the newer version (ADR-0026, rule 2).
      final copy = stored != null && stored.formatVersion > storyFormatVersion;
      final previous = copy ? null : stored;
      final kept = story.copyWith(
        id: copy ? StoryId(_newId()) : null,
        createdAt:
            copy ? now : previous?.createdAt.toUtc() ?? story.createdAt.toUtc(),
        updatedAt: now,
        basedOn: copy ? () => story.id : null,
      );
      await _write(kept);
      await (_db.delete(_db.storyUses)
            ..where((t) => t.storyId.equals(kept.id.value)))
          .go();
      await _db.batch((batch) => batch.insertAll(_db.storyUses, [
            for (final use in storyUses(kept))
              StoryUsesCompanion.insert(
                  storyId: kept.id.value, kind: use.kind.name, ref: use.id),
          ]));
      return kept;
    });
    _changed();
    return stored;
  }

  /// Writes [story]'s row: its document and the copies for the list.
  Future<void> _write(Story story) =>
      _db.into(_db.stories).insertOnConflictUpdate(StoriesCompanion(
            id: Value(story.id.value),
            title: Value(story.title),
            language: Value(story.language),
            createdAt: Value(story.createdAt),
            updatedAt: Value(story.updatedAt),
            documentJson: Value(jsonEncode(encodeStory(story))),
            formatVersion: const Value(storyFormatVersion),
            marks: Value(marksText(story.marks)),
            basedOn: Value(story.basedOn?.value),
          ));

  @override
  Future<void> delete(StoryId id) async {
    final deleted = await _db.transaction(() async {
      final links = {
        for (final row in await (_db.selectOnly(_db.stories)
              ..addColumns([_db.stories.id, _db.stories.basedOn]))
            .get())
          StoryId(row.read(_db.stories.id)!): switch (
              row.read(_db.stories.basedOn)) {
            final id? => StoryId(id),
            null => null,
          },
      };
      final now = _clock().toUtc();
      for (final MapEntry(key: child, value: parent)
          in rebaseAfterDelete(links, id).entries) {
        final row = await _row(child);
        // One a newer app wrote or one that can't be read here is never rewritten: it keeps
        // its link.
        if (row == null || row.formatVersion > storyFormatVersion) continue;
        final story = _read(row).story;
        if (story == null) continue;
        await _write(story.copyWith(updatedAt: now, basedOn: () => parent));
      }
      // The uses go by cascade.
      return (_db.delete(_db.stories)..where((t) => t.id.equals(id.value)))
          .go();
    });
    if (deleted > 0) _changed();
  }

  @override
  Future<void> deleteAll() async {
    await _db.transaction(() async {
      await _db.delete(_db.storyUses).go();
      await _db.delete(_db.stories).go();
    });
    _changed();
  }

  @override
  Future<List<StoryTitle>> usersOf(ResourceRef resource) async {
    final query = _usesQuery(resource.kind)
      ..where(_db.storyUses.ref.equals(resource.id));
    return [
      for (final row in await query.get())
        (
          id: StoryId(row.readTable(_db.stories).id),
          title: row.readTable(_db.stories).title,
        ),
    ];
  }

  @override
  Future<Map<ResourceRef, List<StoryTitle>>> allUses(ResourceKind kind) async {
    final uses = <ResourceRef, List<StoryTitle>>{};
    for (final row in await _usesQuery(kind).get()) {
      final story = row.readTable(_db.stories);
      (uses[ResourceRef(kind, row.readTable(_db.storyUses).ref)] ??= [])
          .add((id: StoryId(story.id), title: story.title));
    }
    return uses;
  }

  /// The uses of [kind] joined with their stories, newest story first.
  JoinedSelectStatement<HasResultSet, dynamic> _usesQuery(ResourceKind kind) =>
      (_db.select(_db.storyUses).join([
        innerJoin(_db.stories, _db.stories.id.equalsExp(_db.storyUses.storyId)),
      ])
        ..where(_db.storyUses.kind.equals(kind.name))
        ..orderBy([
          OrderingTerm.desc(_db.stories.createdAt),
          OrderingTerm.desc(_db.stories.rowId),
        ]));
}

/// [marks] as the `marks` column stores them: the names, sorted, comma-separated; empty for none.
String marksText(Iterable<SystemMark> marks) =>
    SystemMark.sorted(marks).map((m) => m.name).join(',');

/// The marks in a `marks` column's [text]: every well-formed name, known or not (ADR-0026).
List<SystemMark> marksOf(String text) => [
      for (final name in text.split(','))
        if (SystemMark.isWellFormed(name)) SystemMark(name),
    ];
