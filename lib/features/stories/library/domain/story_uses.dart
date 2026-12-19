// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import '../../stage_sets/stage_sets.dart' show screenOfRef;
import 'story.dart';

/// What [story] uses (plan story-store, Decision 3), each resource once: its figures (cast,
/// scene figures, canvas items, transformation targets: [Story.figures]), the drawings of its
/// image backdrops and travel tiles and its [Story.sources], the screens it references with
/// their stage sets, and its recorded lines.
Set<ResourceRef> storyUses(Story story) {
  final uses = <ResourceRef>{
    for (final figure in story.figures)
      ResourceRef(ResourceKind.figure, figure.id),
    for (final source in story.sources)
      ResourceRef(ResourceKind.drawing, source.id),
  };
  switch (story.content) {
    case ScriptedStory(:final script):
      for (final scene in script.scenes) {
        for (final backdrop in [scene.backdrop, scene.travel?.tile]) {
          switch (backdrop) {
            case ImageBackdrop(:final drawing):
              uses.add(ResourceRef(ResourceKind.drawing, drawing.id));
            case ScreenBackdrop(:final screen):
              uses.add(ResourceRef(ResourceKind.screen, screen.id));
              if (screenOfRef(screen) case (:final set, screen: _)) {
                uses.add(ResourceRef(ResourceKind.stageSet, set.value));
              }
            case CanvasBackdrop() || null:
              break;
          }
        }
        _addRecordings(uses, [...?scene.travel?.during, ...scene.timeline]);
      }
  }
  return uses;
}

void _addRecordings(Set<ResourceRef> uses, List<TimelineStep> steps) {
  for (final step in steps) {
    switch (step) {
      case SayStep(recording: final clip?):
        uses.add(ResourceRef(ResourceKind.recording, clip.id));
      case TogetherStep(:final steps):
        _addRecordings(uses, steps);
      default:
        break;
    }
  }
}
