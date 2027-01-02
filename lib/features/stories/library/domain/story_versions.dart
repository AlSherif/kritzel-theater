// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceOrigin, SystemMark;

import 'story.dart';
import 'story_audience.dart';
import 'story_library.dart' show StorySummary;
import 'story_marks.dart';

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

/// "Make a new story from this" (Decision 12): a copy of [story] under [id], based on it, with
/// the `draft` mark (and no `sample` mark: the copy is the family's), the same brief, sources
/// and script, and what this version doesn't know (ADR-0026). It keeps the original's other
/// marks, the way it was made included (it is the same story; plan one-tap-story). The original
/// is never changed.
Story newVersionOf(Story story, {required StoryId id, required DateTime now}) =>
    story.copyWith(
      id: id,
      createdAt: now,
      updatedAt: now,
      marks: StoryMarks.fitting([
        SystemMark.draft,
        for (final m in story.marks)
          if (m != SystemMark.draft && m != SystemMark.sample) m,
      ]),
      origin: ResourceOrigin.madeHere,
      basedOn: () => story.id,
    );

/// [story] marked as written under [audience]'s rules (plan audience-setting, Decision 5: a new
/// text records the rules that made it), with the `extra-audience-rules` mark when the parent's
/// [extraRules] were in force and without it otherwise. Its other marks all stay (ADR-0026:
/// nothing the story holds is dropped): on a story that already holds [SystemMark.maxCount]
/// other marks the new mark gives way.
Story withAudience(Story story, StoryAudience audience,
    {required bool extraRules}) {
  final others = [
    for (final m in story.marks.toSet())
      if (m != StoryMarks.extraAudienceRules && m != SystemMark.draft) m,
  ];
  final draft = story.marks.contains(SystemMark.draft);
  final room = SystemMark.maxCount - others.length - (draft ? 1 : 0);
  return story.copyWith(
    audience: audience,
    marks: [
      if (draft) SystemMark.draft,
      if (extraRules && room > 0) StoryMarks.extraAudienceRules,
      ...others,
    ],
  );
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
