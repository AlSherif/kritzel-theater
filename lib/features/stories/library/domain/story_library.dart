// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import 'story.dart';
import 'story_audience.dart';
import 'story_versions.dart' show rebaseAfterDelete;

/// Why a stored story can't be read here (its row still shows in the list).
enum StoryRowProblem {
  /// Written by a newer app version and its known parts don't read here: shown, never
  /// overwritten; the app needs an update. (A newer story whose known parts read is listed and
  /// played as far as understood, [StorySummary.madeByNewerVersion].)
  newerVersion,

  /// Written in an older storage format, which this version doesn't read (owner, 2026-12-30:
  /// no migrations until the public release): shown as outdated, never misread; the family
  /// can delete it, and saving a story with its id replaces it.
  outdated,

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
    Iterable<SystemMark> marks = const [],
    this.basedOn,
    this.problem,
    this.madeByNewerVersion = false,
    this.audience,
  })  : sources = List.unmodifiable(sources),
        marks = SystemMark.sorted(marks);

  final StoryId id;
  final String title;

  /// BCP 47 tag of the story's text, e.g. "de".
  final String language;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// The drawings the story was made from (the first is its card's picture); empty for a story
  /// that can't be read here.
  final List<DrawingRef> sources;

  /// The story's system marks (a draft, a sample), also for a story that can't be read here.
  final List<SystemMark> marks;

  /// The story it was made from ("Make a new story from this"); null for a first version.
  final StoryId? basedOn;

  /// Whether the story is a draft (the family hasn't finished it yet).
  bool get isDraft => marks.contains(SystemMark.draft);

  /// Null when the story can be read and played.
  final StoryRowProblem? problem;

  /// Whether a newer app version made the story: it plays as far as this version understands
  /// it ("Made by a newer version of the app; some things may be missing", ADR-0026).
  final bool madeByNewerVersion;

  /// Who the story was written for (plan audience-setting, the chip on its card); null for a
  /// story that can't be read here.
  final StoryAudience? audience;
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

  /// The story [id], migrated from an older storage format or read as far as understood from a
  /// newer one; null for an unknown id. Throws [StoryUnreadable] for a damaged story or a newer
  /// one whose known parts don't read.
  Future<Story?> story(StoryId id);

  /// Stores [story] (creates it, or replaces the stored one with its id) with what it uses
  /// ([storyUses]) in one transaction: keeps a stored creation time and sets the update time to
  /// now; returns the story as stored. Its script is checked with `validateScript` first (a
  /// screen reference is a valid backdrop whatever it names, so the check needs no resolving);
  /// throws [StoryNotSaved] if it is invalid, and [StoryUnreadable] if the stored story of that
  /// id was written by a newer app version (it is never overwritten). A brief over
  /// [StoryBriefLimits] is refused with an [ArgumentError] (the screens never let it get that
  /// long). A stored story a newer app version wrote and this version can read is never
  /// overwritten either: the edit is stored as a new story based on it, which keeps what this
  /// version doesn't know and the newer version (ADR-0026); the returned story has its id.
  Future<Story> save(Story story);

  /// Deletes the story and its uses. The stories based on it are rebased in the same
  /// transaction ([rebaseAfterDelete]: onto the story it was based on, so the chain persists;
  /// plan prompt-screen, Decision 11); one that can't be read here keeps its link. Unknown ids
  /// are ignored.
  Future<void> delete(StoryId id);

  /// Deletes every story.
  Future<void> deleteAll();

  /// The stories that use [resource], by title.
  Future<List<StoryTitle>> usersOf(ResourceRef resource);

  /// Every resource of [kind] that stories use, with those stories (by title).
  Future<Map<ResourceRef, List<StoryTitle>>> allUses(ResourceKind kind);
}
