// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../library/library_model.dart' show StoryBrief;
import '../../script/script.dart' show DrawingRef, FigureRef, StoryScript;
import '../../stage_sets/stage_sets_model.dart' show StageSetId;
import 'story_request.dart';

/// Where a use case gets the writer's request for a brief and the pictures behind stage sets
/// (plan one-tap-story): implemented by `writing/data`'s `StoryMaterial`, which reads the
/// libraries, so the use case stays pure.
abstract interface class StoryRequestSource {
  /// The request for [brief] in [language]; [withLibrary] adds the library's candidates
  /// (plan story-types-b-c); with [script], what that story uses joins the brief's.
  Future<StoryRequestBuild> build(StoryBrief brief,
      {required String language,
      bool withLibrary = false,
      StoryScript? script});

  /// The drawings behind [stageSets]' screens, then those [figures] were cut out of, in order,
  /// each once (a story's `sources`).
  Future<List<DrawingRef>> drawingsOf(List<StageSetId> stageSets,
      {List<FigureRef> figures = const []});
}
