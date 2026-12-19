// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../../stage_sets/stage_sets_data.dart';
import '../domain/story.dart';
import '../domain/story_library.dart';
import '../domain/story_uses.dart';
import 'story_storage_codec.dart';
import 'story_store_access.dart';

/// [StoryLibrary] on the tables `stories` and `story_uses` of `stories.sqlite` (plan story-store,
/// Decision 1): a story is its storage document ([encodeStory], ADR-0006) plus copies of its
/// title, language and dates for the list; its uses ([storyUses]) are written with it in one
/// transaction and go with it by cascade.
///
/// Rows are written with upserts, never replaced: a replace would delete the uses by cascade
/// outside the transaction's own rewrite.
class DriftStoryLibrary implements StoryLibrary {
  /// [closeDatabase]: whether [close] closes the database too (false when it is shared with the
  /// stage set library, whose provider owns it).
  DriftStoryLibrary(
    StoriesDatabase db, {
    DateTime Function() clock = DateTime.now,
    bool closeDatabase = true,
  })  : _db = StoryStoreAccess(db),
        _database = db,
        _clock = clock,
        _closeDatabase = closeDatabase;

  /// The part's own tables (only these are queried here).
  final StoryStoreAccess _db;
  final StoriesDatabase _database;
  final DateTime Function() _clock;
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
              sources: story.sources),
          (story: null, :final problem) => StorySummary(
              id: StoryId(row.id),
              title: row.title,
              language: row.language,
              createdAt: row.createdAt.toUtc(),
              updatedAt: row.updatedAt.toUtc(),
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

  /// The story of [row], or why it can't be read here.
  ({Story? story, StoryRowProblem? problem}) _read(StoryRow row) {
    if (row.formatVersion > storyFormatVersion) {
      return (story: null, problem: StoryRowProblem.newerVersion);
    }
    try {
      return (story: decodeStory(jsonDecode(row.documentJson)), problem: null);
    } on StoryFormatException catch (e) {
      return (
        story: null,
        problem: e.problem == StoryFormatProblem.newerVersion
            ? StoryRowProblem.newerVersion
            : StoryRowProblem.damaged
      );
    } on FormatException {
      return (story: null, problem: StoryRowProblem.damaged);
    }
  }

  @override
  Future<Story> save(Story story) async {
    final content = story.content;
    switch (content) {
      case ScriptedStory(:final script):
        if (validateScript(script) case InvalidScript(:final issues)) {
          throw StoryNotSaved(issues);
        }
    }
    final now = _clock().toUtc();
    final stored = await _db.transaction(() async {
      final previous = await _row(story.id);
      if (previous != null &&
          _read(previous).problem == StoryRowProblem.newerVersion) {
        throw const StoryUnreadable(StoryRowProblem.newerVersion);
      }
      final kept = Story(
        id: story.id,
        title: story.title,
        language: story.language,
        createdAt: previous?.createdAt.toUtc() ?? story.createdAt.toUtc(),
        updatedAt: now,
        tags: story.tags,
        marks: story.marks,
        sources: story.sources,
        origin: story.origin,
        basedOn: story.basedOn,
        brief: story.brief,
        content: content,
      );
      await _db.into(_db.stories).insertOnConflictUpdate(StoriesCompanion(
            id: Value(kept.id.value),
            title: Value(kept.title),
            language: Value(kept.language),
            createdAt: Value(kept.createdAt),
            updatedAt: Value(kept.updatedAt),
            documentJson: Value(jsonEncode(encodeStory(kept))),
            formatVersion: const Value(storyFormatVersion),
          ));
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

  @override
  Future<void> delete(StoryId id) async {
    // The uses go by cascade.
    final deleted = await (_db.delete(_db.stories)
          ..where((t) => t.id.equals(id.value)))
        .go();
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
