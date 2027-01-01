// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';

import 'stage_set.dart';

/// A stage set with what finding it reads (ADR-0032): the picture of its first scene's plate
/// ([picture], a drawing's id as `drawings` gives it; null on paper), the pictures of all its
/// scenes' plates ([pictures], `picturesOfStageSet`), the names of its placed
/// figures ([figureNames]: the scene's own name for a figure, else the library's) and the
/// stories that play it ([stories], read through `ResourceUsage` before the fields are
/// applied).
final class StageSetListing {
  const StageSetListing(this.set,
      {this.picture,
      this.pictures = const {},
      this.figureNames = const [],
      this.stories = const []});

  final StageSet set;
  final String? picture;
  final Set<String> pictures;
  final List<String> figureNames;
  final List<ResourceUse> stories;
}

/// The ids of what a stage set offers for finding it. Open strings (ADR-0026).
abstract final class StageSetFind {
  static const title = 'title',
      setting = 'setting',
      figures = 'figures',
      tags = 'tags';

  static const scenes = 'scenes', one = 'one', several = 'several';
  static const base = 'base', fromPicture = 'picture', paper = 'paper';
  static const actors = 'actors';
  static const used = 'used';
  static const picture = 'picture';
  static const yes = 'yes', no = 'no';

  static const changed = 'changed',
      newest = 'newest',
      mostScenes = 'mostScenes';

  static const byPicture = 'picture', byTag = 'tag', byStory = 'story';
}

String _yesNo(bool value) => value ? StageSetFind.yes : StageSetFind.no;

int _byTitle(String? a, String? b) => switch ((a, b)) {
      (null, null) => 0,
      // the untitled after the titled
      (null, _) => 1,
      (_, null) => -1,
      (final x?, final y?) => compareTags(x, y),
    };

/// What the Stage sets tab and the stage set choosers offer for finding a stage set
/// (ADR-0032; plan library-filter-sort, "What each tab offers"). [pictures] is the order of
/// the pictures' groups (the library's: newest first); [storyTitles] orders the groups by
/// story (by title; an untitled one last).
ResourceFields<StageSetListing> stageSetFields(
    {List<String> pictures = const [],
    Map<String, String?> storyTitles = const {}}) {
  final pictureOrder = {for (final (i, p) in pictures.indexed) p: i};
  return ResourceFields<StageSetListing>(
    targets: [
      SearchTarget(
          StageSetFind.title, (s) => [if (s.set.title case final t?) t]),
      SearchTarget(
          StageSetFind.setting, (s) => [if (s.set.setting case final t?) t]),
      SearchTarget(StageSetFind.figures, (s) => s.figureNames),
      SearchTarget(StageSetFind.tags, (s) => s.set.tags),
    ],
    filters: [
      FilterGroup(
          StageSetFind.tags, (s) => {for (final t in s.set.tags) tagKey(t)}),
      FilterGroup(
          StageSetFind.scenes,
          (s) => {
                s.set.screens.length > 1
                    ? StageSetFind.several
                    : StageSetFind.one
              },
          options: const [StageSetFind.one, StageSetFind.several]),
      FilterGroup(
          StageSetFind.base,
          (s) => {
                s.set.screens.first.base is PlateScreenBase
                    ? StageSetFind.fromPicture
                    : StageSetFind.paper
              },
          options: const [StageSetFind.fromPicture, StageSetFind.paper]),
      FilterGroup(
          StageSetFind.actors,
          (s) => {
                _yesNo(s.set.screens.any((screen) =>
                    screen.figures.any((f) => f.role == StageRole.actor)))
              },
          options: const [StageSetFind.yes, StageSetFind.no]),
      FilterGroup(StageSetFind.used, (s) => {_yesNo(s.stories.isNotEmpty)},
          options: const [StageSetFind.yes, StageSetFind.no]),
      // Every scene's picture counts, as on "Made together"; a group shows it once, under its
      // first scene's.
      FilterGroup(StageSetFind.picture, (s) => s.pictures),
    ],
    sorts: [
      SortKey(StageSetFind.changed,
          (a, b) => a.set.updatedAt.compareTo(b.set.updatedAt),
          descendingFirst: true),
      SortKey(StageSetFind.newest,
          (a, b) => a.set.createdAt.compareTo(b.set.createdAt),
          descendingFirst: true),
      SortKey(StageSetFind.title, (a, b) => _byTitle(a.set.title, b.set.title)),
      SortKey(StageSetFind.mostScenes,
          (a, b) => a.set.screens.length.compareTo(b.set.screens.length),
          descendingFirst: true),
    ],
    groupings: [
      Grouping(
          StageSetFind.byPicture,
          (s) =>
              [if (s.picture case final p? when pictureOrder.containsKey(p)) p],
          order: (a, b) => pictureOrder[a]!.compareTo(pictureOrder[b]!)),
      Grouping(
          StageSetFind.byTag, (s) => [for (final t in s.set.tags) tagKey(t)]),
      Grouping(
          StageSetFind.byStory, (s) => [for (final u in s.stories) u.user.id],
          order: (a, b) => _byTitle(storyTitles[a], storyTitles[b])),
    ],
  );
}
