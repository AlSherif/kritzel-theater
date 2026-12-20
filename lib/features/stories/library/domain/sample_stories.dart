// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show SampleFiles;

/// Installs `stories`' part of the app's sample pack (plan sample-stories, Decision 2): the
/// sample stage sets (through the stage set part) and the sample stories (marked `sample`,
/// origin demo), each under its fixed id. The composition root runs it once per new pack after
/// the first frame, after `drawings`' part; `stories` writes only its own data (ADR-0004).
abstract interface class SampleStories {
  /// Installs the sample [stageSets], then the sample [stories], from [files] (the pack's
  /// `stories/` folder: `<id>.stage_set.json` and `<id>.story.json` each, the story in the
  /// storage format). One already stored is left as it is, never overwritten (the family may
  /// have changed it; a story stored by a newer app version counts as stored). Returns the ids
  /// of both lists that are stored now; one that failed (a missing or broken file, a story that
  /// is not a sample or doesn't pass the store's checks) is left out.
  Future<Set<String>> install(SampleFiles files,
      {required Iterable<String> stageSets, required Iterable<String> stories});
}
