// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';

import 'recording.dart';

/// A recording with what finding it reads (ADR-0032): the stories that use it ([uses], read
/// through `ResourceUsage` before the fields are applied).
final class SoundListing {
  const SoundListing(this.recording, {this.uses = const []});

  final Recording recording;
  final List<ResourceUse> uses;
}

/// The ids of what a recording offers for finding it. Open strings (ADR-0026).
abstract final class SoundFind {
  static const name = 'name',
      description = 'description',
      words = 'words',
      tags = 'tags';

  static const kind = 'kind';
  static const used = 'used';
  static const length = 'length',
      short = 'short',
      medium = 'medium',
      long = 'long';
  static const origin = 'origin', own = 'own', other = 'other';
  static const yes = 'yes', no = 'no';

  static const newest = 'newest', longest = 'longest', mostUsed = 'mostUsed';

  static const byStory = 'story', byKind = 'kind';

  /// Up to here a recording is short, from [longFrom] on long.
  static const shortUpTo = Duration(seconds: 5);
  static const longFrom = Duration(seconds: 20);
}

/// What the Sounds tab offers for finding a recording (ADR-0032; plan library-filter-sort,
/// "What each tab offers"). [storyTitles] orders the groups by story (by title; an untitled
/// one last).
ResourceFields<SoundListing> soundFields(
        {Map<String, String?> storyTitles = const {}}) =>
    ResourceFields<SoundListing>(
      targets: [
        SearchTarget(SoundFind.name, (s) => [s.recording.name]),
        SearchTarget(SoundFind.description,
            (s) => [if (s.recording.description case final d?) d]),
        SearchTarget(SoundFind.words,
            (s) => [if (s.recording.transcript case final t?) t]),
        SearchTarget(SoundFind.tags, (s) => s.recording.tags),
      ],
      filters: [
        FilterGroup(SoundFind.kind, (s) => {s.recording.kind.name},
            options: [for (final kind in RecordingKind.values) kind.name]),
        FilterGroup(SoundFind.tags,
            (s) => {for (final t in s.recording.tags) tagKey(t)}),
        FilterGroup(SoundFind.used,
            (s) => {s.uses.isNotEmpty ? SoundFind.yes : SoundFind.no},
            options: const [SoundFind.yes, SoundFind.no]),
        FilterGroup(
            SoundFind.length,
            (s) => {
                  s.recording.playedLength < SoundFind.shortUpTo
                      ? SoundFind.short
                      : s.recording.playedLength >= SoundFind.longFrom
                          ? SoundFind.long
                          : SoundFind.medium
                },
            options: const [SoundFind.short, SoundFind.medium, SoundFind.long]),
        FilterGroup(
            SoundFind.origin,
            (s) => {
                  s.recording.origin == ResourceOrigin.madeHere
                      ? SoundFind.own
                      : SoundFind.other
                },
            options: const [SoundFind.own, SoundFind.other]),
      ],
      sorts: [
        SortKey(SoundFind.newest,
            (a, b) => a.recording.createdAt.compareTo(b.recording.createdAt),
            descendingFirst: true),
        SortKey(SoundFind.name,
            (a, b) => compareTags(a.recording.name, b.recording.name)),
        SortKey(
            SoundFind.longest,
            (a, b) =>
                a.recording.playedLength.compareTo(b.recording.playedLength),
            descendingFirst: true),
        SortKey(SoundFind.mostUsed,
            (a, b) => a.uses.length.compareTo(b.uses.length),
            descendingFirst: true),
      ],
      groupings: [
        Grouping(SoundFind.byStory, (s) => [for (final u in s.uses) u.user.id],
            order: (a, b) => switch ((storyTitles[a], storyTitles[b])) {
                  (null, null) => 0,
                  (null, _) => 1,
                  (_, null) => -1,
                  (final x?, final y?) => compareTags(x, y),
                }),
        Grouping(SoundFind.byKind, (s) => [s.recording.kind.name]),
      ],
    );
