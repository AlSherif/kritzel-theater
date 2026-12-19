// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/resources/resources.dart';

import '../../stage_sets/stage_sets.dart';
import '../domain/story_library.dart';

/// [ResourceUsage] of `stories` (plan story-store, Decision 4): the stories that use a resource
/// (`story_uses`), and the stored stage sets that show a figure or a plate on a screen
/// ([StageSet.usedFigures]). Stage sets come first, then stories, each newest first.
///
/// Answers for figures, plates (a plate is a figure of the drawings module, so both kinds find
/// both), drawings, stage sets, screens (`<stageSetId>/<screenId>`) and recordings; nothing
/// uses a story.
final class StoriesResourceUsage implements ResourceUsage {
  StoriesResourceUsage(this._stories, this._stageSets);

  final StoryLibrary _stories;
  final StageSetLibrary _stageSets;

  @override
  Stream<void> get changes {
    // Both libraries' changes, merged.
    late final StreamController<void> merged;
    final subscriptions = <StreamSubscription<void>>[];
    merged = StreamController<void>.broadcast(
      onListen: () => subscriptions.addAll([
        for (final source in [_stories.changes, _stageSets.changes])
          source.listen(merged.add),
      ]),
      onCancel: () async {
        for (final s in subscriptions) {
          await s.cancel();
        }
        subscriptions.clear();
      },
    );
    return merged.stream;
  }

  static bool _isFigure(ResourceKind kind) =>
      kind == ResourceKind.figure || kind == ResourceKind.plate;

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) async => [
        if (_isFigure(resource.kind))
          for (final set in await _stageSets.stageSets())
            if (set.usedFigures.contains(resource.id)) _stageSetUse(set),
        for (final kind in _storyKinds(resource.kind))
          for (final story
              in await _stories.usersOf(ResourceRef(kind, resource.id)))
            _storyUse(story),
      ];

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(ResourceKind kind) async {
    final uses = <ResourceRef, List<ResourceUse>>{};
    if (_isFigure(kind)) {
      for (final set in await _stageSets.stageSets()) {
        for (final figure in set.usedFigures) {
          (uses[ResourceRef(kind, figure)] ??= []).add(_stageSetUse(set));
        }
      }
    }
    for (final storyKind in _storyKinds(kind)) {
      for (final MapEntry(:key, :value)
          in (await _stories.allUses(storyKind)).entries) {
        (uses[ResourceRef(kind, key.id)] ??= [])
            .addAll([for (final story in value) _storyUse(story)]);
      }
    }
    return uses;
  }

  /// The kinds stories record a [kind] under: figures for both figures and plates.
  static List<ResourceKind> _storyKinds(ResourceKind kind) => switch (kind) {
        ResourceKind.figure || ResourceKind.plate => const [
            ResourceKind.figure
          ],
        ResourceKind.story => const [],
        _ => [kind],
      };

  static ResourceUse _stageSetUse(StageSet set) => ResourceUse(
      ResourceRef(ResourceKind.stageSet, set.id.value),
      _titleOrNull(set.title));

  static ResourceUse _storyUse(StoryTitle story) => ResourceUse(
      ResourceRef(ResourceKind.story, story.id.value),
      _titleOrNull(story.title));

  /// An empty or blank title is no title: the asking side shows its "untitled" label.
  static String? _titleOrNull(String? title) =>
      title == null || title.trim().isEmpty ? null : title;
}
