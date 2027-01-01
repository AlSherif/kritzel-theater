// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings_model.dart'
    show DrawingId, Figure, FigureId;
import 'package:kritzel_theater/features/resources/resources.dart';

import '../../stage_sets/stage_sets_model.dart'
    show StageSet, StageSetId, picturesOfStageSet;
import 'story.dart';
import 'story_library.dart';

/// The pictures, figures and stage sets that stories use, each with those stories (from what the
/// library stored with each story, [StoryLibrary.allUses]; no story is read).
Future<Map<ResourceRef, Set<StoryId>>> usersOfPictureThings(
        StoryLibrary stories) async =>
    {
      for (final kind in const [
        ResourceKind.drawing,
        ResourceKind.figure,
        ResourceKind.stageSet,
      ])
        for (final MapEntry(:key, :value)
            in (await stories.allUses(kind)).entries)
          key: {for (final story in value) story.id},
    };

/// The pictures each story comes from: the ones it uses itself, the ones its figures were cut
/// from ([figures]: the library's figures with the plates, by id) and the ones its stage sets
/// come from ([stageSets], [picturesOfStageSet]). [users] is [usersOfPictureThings]. The one
/// rule behind "Made together" and the Stories tab's filter "From picture"; a story that comes
/// from no picture is not a key.
Map<StoryId, Set<DrawingId>> picturesOfStories(
    Map<ResourceRef, Set<StoryId>> users,
    {required Iterable<StageSet> stageSets,
    required Map<FigureId, Figure> figures}) {
  final sets = {for (final set in stageSets) set.id: set};
  final found = <StoryId, Set<DrawingId>>{};
  for (final MapEntry(key: thing, value: stories) in users.entries) {
    final pictures = switch (thing.kind) {
      ResourceKind.drawing => {DrawingId(thing.id)},
      ResourceKind.figure => {
          if (figures[FigureId(thing.id)] case final figure?) figure.drawing,
        },
      ResourceKind.stageSet => switch (sets[StageSetId(thing.id)]) {
          final set? => picturesOfStageSet(set, figures),
          null => const <DrawingId>{},
        },
      _ => const <DrawingId>{},
    };
    if (pictures.isEmpty) continue;
    for (final story in stories) {
      (found[story] ??= {}).addAll(pictures);
    }
  }
  return found;
}
