// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show SampleFiles;

/// Installs the stage sets of the app's sample pack (plan sample-stories, Decision 2) under
/// their fixed ids; the library part's sample install runs it before the sample stories.
abstract interface class SampleStageSets {
  /// Installs the sample stage sets [ids] from [files] (the pack's `stories/` folder:
  /// `<id>.stage_set.json` each). One already stored is left as it is, never overwritten.
  /// Returns the ids of [ids] that are stored now; one that failed is left out.
  Future<Set<String>> install(SampleFiles files, Iterable<String> ids);
}
