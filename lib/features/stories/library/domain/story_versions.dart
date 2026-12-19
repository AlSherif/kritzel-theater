// SPDX-License-Identifier: AGPL-3.0-or-later

import 'story.dart';

/// The version of [story] in its chain of "based on" links ([Story.basedOn]): 1 for a story
/// made from nothing, one more than the story it was based on otherwise. Derived, never stored.
///
/// [basedOn] maps every story the library holds to its `basedOn`. A link to a story the library
/// doesn't hold ends the chain there (it isn't counted); a cycle, which the app never makes,
/// ends it at the first story seen twice.
int versionOf(StoryId story, Map<StoryId, StoryId?> basedOn) {
  final seen = <StoryId>{story};
  var version = 1;
  var current = basedOn[story];
  while (current != null && basedOn.containsKey(current) && seen.add(current)) {
    version++;
    current = basedOn[current];
  }
  return version;
}

/// The new `basedOn` of every story that was based on [deleted], when [deleted] goes: the story
/// [deleted] was based on (null at the root), so the chain persists (owner, 2026-12-19: "If a
/// story is deleted, any stories based on it should be rebased to the story that the deleted
/// story was based on, so that the linked chain may persist."). Stories not based on [deleted]
/// are not in the result. The store applies it in the delete's transaction.
///
/// [basedOn] maps every story the library holds to its `basedOn`.
Map<StoryId, StoryId?> rebaseAfterDelete(
    Map<StoryId, StoryId?> basedOn, StoryId deleted) {
  final parent = basedOn[deleted];
  return {
    for (final MapEntry(key: story, value: link) in basedOn.entries)
      if (link == deleted && story != deleted)
        story: parent == deleted ? null : parent,
  };
}
