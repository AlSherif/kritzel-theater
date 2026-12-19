// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import 'story.dart';

/// Why a stored story can't be read here (its row still shows in the list).
enum StoryRowProblem {
  /// Written by a newer app version: shown, never overwritten; the app needs an update.
  newerVersion,

  /// The stored document is damaged.
  damaged,
}

/// A stored story as the Stories tab lists it.
final class StorySummary {
  StorySummary({
    required this.id,
    required this.title,
    required this.language,
    required this.createdAt,
    required this.updatedAt,
    List<DrawingRef> sources = const [],
    this.problem,
  }) : sources = List.unmodifiable(sources);

  final StoryId id;
  final String title;

  /// BCP 47 tag of the story's text, e.g. "de".
  final String language;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// The drawings the story was made from (the first is its card's picture); empty for a story
  /// that can't be read here.
  final List<DrawingRef> sources;

  /// Null when the story can be read and played.
  final StoryRowProblem? problem;
}

/// A story that uses a resource: its id and title (for "Used in").
typedef StoryTitle = ({StoryId id, String title});

/// [StoryLibrary.save] refused a story whose script breaks a blocking rule ([issues] from
/// `validateScript`, warnings included). Nothing was written.
final class StoryNotSaved implements Exception {
  StoryNotSaved(List<ScriptIssue> issues) : issues = List.unmodifiable(issues);

  final List<ScriptIssue> issues;

  @override
  String toString() => 'StoryNotSaved(${issues.map((i) => i.kind.name)})';
}

/// A stored story can't be read here ([problem]); it stays as it is.
final class StoryUnreadable implements Exception {
  const StoryUnreadable(this.problem);

  final StoryRowProblem problem;

  @override
  String toString() => 'StoryUnreadable(${problem.name})';
}

/// The family's stories, kept on the device (plan story-store; ADR-0006). Implemented in
/// `data/` (tables `stories` and `story_uses` in `stories.sqlite`); screens and tests reach it
/// through `storyLibraryProvider`.
abstract interface class StoryLibrary {
  /// Emits after every write, so screens can reload.
  Stream<void> get changes;

  /// Every stored story, newest first (by creation), those that can't be read here included.
  Future<List<StorySummary>> stories();

  /// The story [id], migrated from an older storage format; null for an unknown id. Throws
  /// [StoryUnreadable] for a story of a newer format or a damaged one.
  Future<Story?> story(StoryId id);

  /// Stores [story] (creates it, or replaces the stored one with its id) with what it uses
  /// ([storyUses]) in one transaction: keeps a stored creation time and sets the update time to
  /// now; returns the story as stored. Its script is checked with `validateScript` first (a
  /// screen reference is a valid backdrop whatever it names, so the check needs no resolving);
  /// throws [StoryNotSaved] if it is invalid, and [StoryUnreadable] if the stored story of that
  /// id was written by a newer app version (it is never overwritten).
  Future<Story> save(Story story);

  /// Deletes the story and its uses. Unknown ids are ignored.
  Future<void> delete(StoryId id);

  /// Deletes every story.
  Future<void> deleteAll();

  /// The stories that use [resource], by title.
  Future<List<StoryTitle>> usersOf(ResourceRef resource);

  /// Every resource of [kind] that stories use, with those stories (by title).
  Future<Map<ResourceRef, List<StoryTitle>>> allUses(ResourceKind kind);
}
