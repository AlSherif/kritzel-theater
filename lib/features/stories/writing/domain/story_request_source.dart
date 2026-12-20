// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../library/library.dart' show StoryBrief;
import '../../script/script.dart' show DrawingRef;
import '../../stage_sets/stage_sets.dart' show StageSetId;
import 'story_request.dart';

/// Where a use case gets the writer's request for a brief and the pictures behind stage sets
/// (plan one-tap-story): implemented by `writing/data`'s `StoryMaterial`, which reads the
/// libraries, so the use case stays pure.
abstract interface class StoryRequestSource {
  /// The request for [brief] in [language].
  Future<StoryRequestBuild> build(StoryBrief brief, {required String language});

  /// The drawings behind [stageSets]' screens, in order, each once (a story's `sources`).
  Future<List<DrawingRef>> drawingsOf(List<StageSetId> stageSets);
}
