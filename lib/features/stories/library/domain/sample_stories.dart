// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show SampleFiles, SystemMark;

import 'story.dart' show StoryId;

/// Installs `stories`' part of the app's sample pack (plan sample-stories, Decision 2): the
/// sample stage sets (through the stage set part) and the sample stories (marked `sample`,
/// origin demo), each under its fixed id. The composition root runs it once per new pack after
/// the first frame, after `drawings`' part; `stories` writes only its own data (ADR-0004).
///
/// It is also the one narrow way the composition root's developer tools change stored stories
/// and stage sets (review "Lighting & looks", F4): [removeMarked] and [castOnDevice]; the stage
/// set write port stays inside `stories`.
abstract interface class SampleStories {
  /// Installs the sample [stageSets], then the sample [stories], from [files] (the pack's
  /// `stories/` folder: `<id>.stage_set.json` and `<id>.story.json` each, the story in the
  /// storage format). One already stored is left as it is, never overwritten (the family may
  /// have changed it; a story stored by a newer app version counts as stored). Returns the ids
  /// of both lists that are stored now; one that failed (a missing or broken file, a story that
  /// is not a sample or doesn't pass the store's checks) is left out.
  Future<Set<String>> install(SampleFiles files,
      {required Iterable<String> stageSets, required Iterable<String> stories});

  /// Replaces every one of the sample [stories] that is stored in an older storage format
  /// (not read until the public release; owner, 2026-12-30) by the pack's story from [files].
  /// A story that reads, and one the family deleted, is left alone. Returns the ids that are
  /// still stored outdated (a missing or broken file, a failed save): tried again later.
  Future<Set<String>> replaceOutdated(
      SampleFiles files, Iterable<String> stories);

  /// Paints the flat images of the sample [stageSets] (through the stage set part), as saving a
  /// stage set paints them (plan sample-pack-artefacts, Decision 5). Never throws; a flat that
  /// fails is painted on first use.
  Future<void> paintFlats(Iterable<String> stageSets);

  /// Deletes every stored story whose marks contain [mark] and every stored stage set whose id
  /// starts with [stageSetIdPrefix]; returns how many of each went. A delete that fails throws
  /// (what was deleted before it stays deleted), so the caller doesn't install over test
  /// material that stayed. Refuses ([ArgumentError]) a reserved mark
  /// the app gives itself ([SystemMark.known]: `sample`, `draft`) and an empty prefix: test
  /// material only (ADR-0029; a guard test keeps its callers in the composition root's
  /// developer tools).
  Future<({int stories, int stageSets})> removeMarked(SystemMark mark,
      {required String stageSetIdPrefix});

  /// Whether the story [id] can play on this device: it is stored, scripted, and every figure
  /// its cast plays is in the drawings library. False otherwise, also on any error.
  Future<bool> castOnDevice(StoryId id);
}
