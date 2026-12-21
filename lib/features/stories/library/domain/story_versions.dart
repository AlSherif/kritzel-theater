// SPDX-License-Identifier: AGPL-3.0-or-later

import 'story.dart';
import 'story_library.dart' show StorySummary;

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

/// A version of a story in its chain: the [story] and its number ([versionOf]).
typedef StoryVersion = ({StorySummary story, int number});

/// The stories connected by "based on" links (plan versions-and-translation, Decision 7): a
/// story, the stories it was made from and those made from it, translations included. Its
/// [versions] are newest first (by update time, then by number); the card shows the first.
final class StoryChain {
  StoryChain(List<StoryVersion> versions)
      : versions = List.unmodifiable(versions) {
    if (versions.isEmpty) throw ArgumentError.value(versions, 'versions');
  }

  final List<StoryVersion> versions;

  /// The version the card shows: the newest.
  StoryVersion get shown => versions.first;

  /// The languages of the versions, the shown one's first, each once.
  List<String> get languages =>
      {for (final v in versions) v.story.language}.toList();
}

/// [stories] (as the library lists them) grouped into their chains (Decision 7): two stories
/// are in one chain when one is based on the other, directly or through other stories the
/// library holds; a link to a story it doesn't hold links nothing. The chains come in the order
/// of their first story in [stories] (so single stories keep their order); version numbers
/// come from [versionOf] and are never stored.
List<StoryChain> storyChains(List<StorySummary> stories) {
  final basedOn = {for (final s in stories) s.id: s.basedOn};
  // Union-find over the ids, linked along the known "based on" links.
  final parent = <StoryId, StoryId>{for (final s in stories) s.id: s.id};
  StoryId root(StoryId id) {
    var r = id;
    while (parent[r] != r) {
      r = parent[r]!;
    }
    var at = id;
    while (parent[at] != r) {
      final next = parent[at]!;
      parent[at] = r;
      at = next;
    }
    return r;
  }

  for (final s in stories) {
    final link = s.basedOn;
    if (link != null && parent.containsKey(link)) {
      parent[root(s.id)] = root(link);
    }
  }
  final chains = <StoryId, List<StoryVersion>>{};
  for (final s in stories) {
    (chains[root(s.id)] ??= [])
        .add((story: s, number: versionOf(s.id, basedOn)));
  }
  return [
    for (final versions in chains.values)
      StoryChain(versions
        ..sort((a, b) {
          final time = b.story.updatedAt.compareTo(a.story.updatedAt);
          return time != 0 ? time : b.number.compareTo(a.number);
        })),
  ];
}
