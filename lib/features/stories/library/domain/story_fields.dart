// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';

import 'story.dart';
import 'story_library.dart';
import 'story_uses.dart';

/// A stored story with what finding it reads (ADR-0032): its row ([summary]), the whole
/// [story] when it could be read (the roles, the idea, the tags and the lines come from it; a
/// story that can't be read here is found by its row only), the ids of the [pictures] it comes
/// from (`picturesOfStories`) and whether it is the [newest] version of its chain.
final class StoryListing {
  StoryListing(this.summary,
      {this.story, this.pictures = const {}, this.newest = true});

  final StorySummary summary;
  final Story? story;
  final Set<String> pictures;
  final bool newest;

  StoryScript? get _script => switch (story?.content) {
        ScriptedStory(:final script) => script,
        null => null,
      };

  late final List<String> roleNames = [
    for (final member in _script?.cast ?? const <CastMember>[]) member.name,
  ];

  late final List<String> lines = switch (_script) {
    final script? => [for (final text in storyTexts(script)) text.text],
    null => const [],
  };

  late final Set<ResourceRef> _uses =
      story == null ? const {} : storyUses(story!);

  /// The ids of the stage sets it plays on.
  late final List<String> stageSets = [
    for (final use in _uses)
      if (use.kind == ResourceKind.stageSet) use.id,
  ];

  /// The ids of the figures that play.
  late final List<String> figures = [
    for (final figure in story?.figures ?? const <FigureRef>{}) figure.id,
  ];

  /// Whether a line is spoken with a recording of the family's.
  late final bool ownVoices =
      _uses.any((use) => use.kind == ResourceKind.recording);

  /// The estimated playing time; zero for a story that can't be read here.
  late final Duration length = switch (_script) {
    final script? => estimateLength(script),
    null => Duration.zero,
  };

  /// How it was made, by what its brief holds: from the family's own lines, from an idea, from
  /// a picture, else built by hand; null for a story that can't be read here.
  late final String? madeHow = switch (story) {
    null => null,
    Story(brief: StoryBrief(:final ownLines)) when ownLines.isNotEmpty =>
      StoryFind.ownLines,
    Story(brief: StoryBrief(:final prompt?)) when prompt.trim().isNotEmpty =>
      StoryFind.idea,
    Story(:final sources) when sources.isNotEmpty => StoryFind.fromPicture,
    _ => StoryFind.built,
  };
}

/// The ids of what a story offers for finding it. Open strings (ADR-0026).
abstract final class StoryFind {
  static const title = 'title',
      roles = 'roles',
      idea = 'idea',
      tags = 'tags',
      lines = 'lines';

  static const state = 'state',
      draft = 'draft',
      finished = 'finished',
      sample = 'sample';
  static const language = 'language';
  static const madeHow = 'madeHow',
      fromPicture = 'picture',
      built = 'built',
      ownLines = 'ownLines';
  static const audience = 'audience';
  static const ownVoices = 'ownVoices';
  static const stageSet = 'stageSet';
  static const figure = 'figure';
  static const picture = 'picture';
  static const versions = 'versions', newest = 'newest';
  static const yes = 'yes', no = 'no';

  static const changed = 'changed', length = 'length';

  static const byStageSet = 'stageSet', byPicture = 'picture', byTag = 'tag';
}

/// What the Stories tab offers for finding a story (ADR-0032; plan library-filter-sort, "What
/// each tab offers").
final ResourceFields<StoryListing> storyFields = ResourceFields<StoryListing>(
  targets: [
    SearchTarget(StoryFind.title, (s) => [s.summary.title]),
    SearchTarget(StoryFind.roles, (s) => s.roleNames),
    SearchTarget(StoryFind.idea,
        (s) => [if (s.story?.brief?.prompt case final prompt?) prompt]),
    SearchTarget(StoryFind.tags, (s) => s.story?.tags ?? const []),
    SearchTarget(StoryFind.lines, (s) => s.lines),
  ],
  filters: [
    FilterGroup(
        StoryFind.state,
        (s) => {
              s.summary.isDraft ? StoryFind.draft : StoryFind.finished,
              if (s.summary.marks.contains(SystemMark.sample)) StoryFind.sample,
            },
        options: const [StoryFind.draft, StoryFind.finished, StoryFind.sample]),
    FilterGroup(StoryFind.language, (s) => {s.summary.language}),
    FilterGroup(StoryFind.madeHow, (s) => {if (s.madeHow case final how?) how},
        options: const [
          StoryFind.fromPicture,
          StoryFind.idea,
          StoryFind.built,
          StoryFind.ownLines
        ]),
    FilterGroup(StoryFind.audience,
        (s) => {if (s.summary.audience case final audience?) audience.id}),
    FilterGroup(
        StoryFind.ownVoices,
        (s) =>
            {if (s.story != null) s.ownVoices ? StoryFind.yes : StoryFind.no},
        options: const [StoryFind.yes, StoryFind.no]),
    FilterGroup(StoryFind.stageSet, (s) => {...s.stageSets}),
    FilterGroup(StoryFind.figure, (s) => {...s.figures}),
    FilterGroup(StoryFind.picture, (s) => s.pictures),
    FilterGroup(StoryFind.versions, (s) => {if (s.newest) StoryFind.newest},
        options: const [StoryFind.newest]),
    FilterGroup(StoryFind.tags,
        (s) => {for (final t in s.story?.tags ?? const <String>[]) tagKey(t)}),
  ],
  sorts: [
    SortKey(StoryFind.changed,
        (a, b) => a.summary.updatedAt.compareTo(b.summary.updatedAt),
        descendingFirst: true),
    SortKey(StoryFind.newest,
        (a, b) => a.summary.createdAt.compareTo(b.summary.createdAt),
        descendingFirst: true),
    SortKey(StoryFind.title,
        (a, b) => compareTags(a.summary.title, b.summary.title)),
    SortKey(StoryFind.length, (a, b) => a.length.compareTo(b.length),
        descendingFirst: true),
  ],
  groupings: [
    Grouping(StoryFind.byStageSet, (s) => s.stageSets),
    Grouping(StoryFind.byPicture,
        (s) => [for (final source in s.summary.sources) source.id]),
    Grouping(StoryFind.byTag,
        (s) => [for (final t in s.story?.tags ?? const <String>[]) tagKey(t)]),
  ],
);
