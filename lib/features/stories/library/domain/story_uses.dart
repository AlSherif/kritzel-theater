// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import '../../stage_sets/stage_sets_model.dart' show screenOfRef;
import 'story.dart';

/// What [story] uses (plan story-store, Decision 3), each resource once: its figures (cast,
/// scene figures, canvas items, transformation targets: [Story.figures]), the drawings of its
/// image backdrops and travel tiles and its [Story.sources], the screens it references with
/// their stage sets, and its recorded lines. A step this version can't read ([OpaqueStep],
/// ADR-0026) counts with what it may name: a string under `recording` as a recording, under
/// `figure` or `to` as a figure, at any depth, so nothing it needs is let go as unused.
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
      case OpaqueStep(:final json):
        _addOpaque(uses, json.values);
      default:
        break;
    }
  }
}

void _addOpaque(Set<ResourceRef> uses, Object? value) {
  switch (value) {
    case Map<String, Object?>():
      for (final MapEntry(:key, value: v) in value.entries) {
        switch ((key, v)) {
          case ('recording', final String id):
            uses.add(ResourceRef(ResourceKind.recording, id));
          case ('figure' || 'to', final String id):
            uses.add(ResourceRef(ResourceKind.figure, id));
          default:
            _addOpaque(uses, v);
        }
      }
    case List<Object?>():
      for (final v in value) {
        _addOpaque(uses, v);
      }
  }
}
