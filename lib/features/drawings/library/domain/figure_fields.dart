// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';

import 'figure.dart';
import 'ids.dart';
import 'metadata.dart';

/// A figure (a cut-out or a background plate) with what finding it reads (ADR-0032): its
/// [description] and [measured] look, as far as the library holds them, and who uses it
/// ([uses], read through `ResourceUsage` before the fields are applied).
final class FigureListing {
  const FigureListing(this.figure,
      {this.description, this.measured, this.uses = const []});

  final Figure figure;
  final FigureDescription? description;
  final MeasuredLook? measured;

  /// The stage sets and stories that use it.
  final List<ResourceUse> uses;

  Iterable<ResourceUse> get stories =>
      uses.where((u) => u.user.kind == ResourceKind.story);
}

/// The ids of what a figure offers for finding it. Open strings (ADR-0026); the labels are
/// the presentation's.
abstract final class FigureFind {
  static const name = 'name', what = 'what', summary = 'summary', tags = 'tags';

  static const kind = 'kind', figure = 'figure', background = 'background';
  static const role = 'role';
  static const speaks = 'speaks';
  static const colour = 'colour', size = 'size';
  static const parts = 'parts', mouth = 'mouth', none = 'none';
  static const named = 'named';
  static const used = 'used';
  static const picture = 'picture';
  static const yes = 'yes', no = 'no';

  /// The group of the descriptive words of [category].
  static String category(TagCategory category) => 'words-${category.name}';

  static const newest = 'newest', mostUsed = 'mostUsed', biggest = 'biggest';

  static const byPicture = 'picture', byTag = 'tag', byStory = 'story';
}

String _yesNo(bool value) => value ? FigureFind.yes : FigureFind.no;

int _byName(String? a, String? b) => switch ((a, b)) {
      (null, null) => 0,
      // the unnamed after the named
      (null, _) => 1,
      (_, null) => -1,
      (final x?, final y?) => compareTags(x, y),
    };

/// What the Figures tab and the figure choosers offer for finding a figure (ADR-0032; plan
/// library-filter-sort, "What each tab offers"). [pictures] is the order of the pictures'
/// groups (the library's: newest first); a picture not in it comes after. [storyTitles] orders
/// the groups by story (by title; an untitled one last).
ResourceFields<FigureListing> figureFields(
    {List<DrawingId> pictures = const [],
    Map<String, String?> storyTitles = const {}}) {
  final pictureOrder = {for (final (i, p) in pictures.indexed) p.value: i};
  return ResourceFields<FigureListing>(
    targets: [
      SearchTarget(
          FigureFind.name, (f) => [if (f.figure.name case final v?) v]),
      SearchTarget(
          FigureFind.what, (f) => [if (f.description?.what case final v?) v]),
      SearchTarget(FigureFind.summary,
          (f) => [if (f.description?.summary case final v?) v]),
      SearchTarget(
          FigureFind.tags,
          (f) => [
                ...f.figure.tags,
                for (final words in f.description?.tags.words.values ??
                    const <List<String>>[])
                  ...words,
              ]),
    ],
    filters: [
      FilterGroup(FigureFind.kind,
          (f) => {f.figure.isPlate ? FigureFind.background : FigureFind.figure},
          options: const [FigureFind.figure, FigureFind.background]),
      FilterGroup(FigureFind.role,
          (f) => {if (!f.figure.isPlate) f.figure.defaultRole.name},
          options: [for (final role in DefaultRole.values) role.name]),
      FilterGroup(FigureFind.speaks,
          (f) => {if (!f.figure.isPlate) _yesNo(f.figure.makesSounds)},
          options: const [FigureFind.yes, FigureFind.no]),
      FilterGroup(
          FigureFind.tags, (f) => {for (final t in f.figure.tags) tagKey(t)}),
      for (final category in TagCategory.values)
        FilterGroup(FigureFind.category(category),
            (f) => {...?f.description?.tags.words[category]}),
      FilterGroup(
          FigureFind.colour,
          (f) =>
              {if (f.measured?.colours.firstOrNull?.word.name case final v?) v},
          options: [for (final word in ColourWord.values) word.name]),
      FilterGroup(FigureFind.size,
          (f) => {if (f.description?.sizeClass?.name case final v?) v}),
      FilterGroup(
          FigureFind.parts,
          (f) => {
                if (f.description?.mouth != null) FigureFind.mouth,
                if (f.description?.parts.isNotEmpty ?? false) FigureFind.parts,
                if (f.description?.mouth == null &&
                    !(f.description?.parts.isNotEmpty ?? false))
                  FigureFind.none,
              },
          options: const [FigureFind.mouth, FigureFind.parts, FigureFind.none]),
      FilterGroup(FigureFind.named, (f) => {_yesNo(f.figure.name != null)},
          options: const [FigureFind.yes, FigureFind.no]),
      FilterGroup(FigureFind.used, (f) => {_yesNo(f.uses.isNotEmpty)},
          options: const [FigureFind.yes, FigureFind.no]),
      FilterGroup(FigureFind.picture, (f) => {f.figure.drawing.value}),
    ],
    sorts: [
      SortKey(FigureFind.newest,
          (a, b) => a.figure.createdAt.compareTo(b.figure.createdAt),
          descendingFirst: true),
      SortKey(FigureFind.name, (a, b) => _byName(a.figure.name, b.figure.name)),
      SortKey(
          FigureFind.mostUsed, (a, b) => a.uses.length.compareTo(b.uses.length),
          descendingFirst: true),
      SortKey(
          FigureFind.biggest,
          (a, b) => (a.figure.box.width * a.figure.box.height)
              .compareTo(b.figure.box.width * b.figure.box.height),
          descendingFirst: true),
    ],
    groupings: [
      // a figure whose picture isn't listed goes to the last group ("Other")
      Grouping(
          FigureFind.byPicture,
          (f) => [
                if (pictureOrder.containsKey(f.figure.drawing.value))
                  f.figure.drawing.value
              ],
          order: (a, b) => pictureOrder[a]!.compareTo(pictureOrder[b]!)),
      Grouping(
          FigureFind.byTag, (f) => [for (final t in f.figure.tags) tagKey(t)]),
      Grouping(
          FigureFind.byStory, (f) => [for (final s in f.stories) s.user.id],
          order: (a, b) => _byName(storyTitles[a], storyTitles[b])),
    ],
  );
}
