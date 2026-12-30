// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';

import '../../library/library_model.dart';

/// A scanned picture with what finding it reads (ADR-0032): its [description] as far as the
/// library holds one, the figures cut out of it ([figures], no background plates) and whether
/// a stage set or a story uses it or something made from it ([inStageSet], [inStory], read
/// through `ResourceUsage` before the fields are applied).
final class PictureListing {
  const PictureListing(this.drawing,
      {this.description,
      this.figures = const [],
      this.inStageSet = false,
      this.inStory = false});

  final Drawing drawing;
  final DrawingDescription? description;
  final List<Figure> figures;
  final bool inStageSet;
  final bool inStory;

  /// Whether nothing was made from it yet: no figure, no stage set, no story.
  bool get nothingMade => figures.isEmpty && !inStageSet && !inStory;
}

/// The ids of what a picture offers for finding it. Open strings (ADR-0026).
abstract final class PictureFind {
  static const title = 'title',
      summary = 'summary',
      tags = 'tags',
      figures = 'figures';

  static const aiLooked = 'aiLooked';
  static const figuresCut = 'figuresCut';
  static const stageSet = 'stageSet';
  static const story = 'story';
  static const made = 'made', nothing = 'nothing';
  static const yes = 'yes', no = 'no';

  static const newest = 'newest', mostFigures = 'mostFigures';

  static const byDay = 'day', byTag = 'tag';
}

String _yesNo(bool value) => value ? PictureFind.yes : PictureFind.no;

/// The local day of [time] as `yyyy-mm-dd` (a group's key; its order is the days').
String dayKey(DateTime time) {
  final t = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year.toString().padLeft(4, '0')}-${two(t.month)}-${two(t.day)}';
}

/// What the Pictures tab offers for finding a picture (ADR-0032; plan library-filter-sort,
/// "What each tab offers"). A picture carries no family tags: "tags" are the words of its
/// description. "Oldest" is "newest" turned round (the sort's direction).
final ResourceFields<PictureListing> pictureFields =
    ResourceFields<PictureListing>(
  targets: [
    SearchTarget(
        PictureFind.title, (p) => [if (p.description?.title case final v?) v]),
    SearchTarget(PictureFind.summary,
        (p) => [if (p.description?.summary case final v?) v]),
    SearchTarget(PictureFind.tags, (p) => _words(p)),
    SearchTarget(
        PictureFind.figures,
        (p) => [
              for (final f in p.figures)
                if (f.name case final name?) name,
            ]),
  ],
  filters: [
    FilterGroup(
        PictureFind.aiLooked, (p) => {_yesNo(p.drawing.analysedAt != null)},
        options: const [PictureFind.yes, PictureFind.no]),
    FilterGroup(PictureFind.figuresCut, (p) => {_yesNo(p.figures.isNotEmpty)},
        options: const [PictureFind.yes, PictureFind.no]),
    FilterGroup(PictureFind.stageSet, (p) => {_yesNo(p.inStageSet)},
        options: const [PictureFind.yes, PictureFind.no]),
    FilterGroup(PictureFind.story, (p) => {_yesNo(p.inStory)},
        options: const [PictureFind.yes, PictureFind.no]),
    FilterGroup(
        PictureFind.made, (p) => {if (p.nothingMade) PictureFind.nothing},
        options: const [PictureFind.nothing]),
    FilterGroup(
        PictureFind.tags, (p) => {for (final w in _words(p)) tagKey(w)}),
  ],
  sorts: [
    SortKey(PictureFind.newest,
        (a, b) => a.drawing.createdAt.compareTo(b.drawing.createdAt),
        descendingFirst: true),
    SortKey(
        PictureFind.title,
        (a, b) => switch ((a.description?.title, b.description?.title)) {
              (null, null) => 0,
              (null, _) => 1,
              (_, null) => -1,
              (final x?, final y?) => compareTags(x, y),
            }),
    SortKey(PictureFind.mostFigures,
        (a, b) => a.figures.length.compareTo(b.figures.length),
        descendingFirst: true),
  ],
  groupings: [
    // the newest day first
    Grouping(PictureFind.byDay, (p) => [dayKey(p.drawing.createdAt)],
        order: (a, b) => b.compareTo(a)),
    Grouping(PictureFind.byTag, (p) => [for (final w in _words(p)) tagKey(w)]),
  ],
);

List<String> _words(PictureListing p) => [
      for (final words
          in p.description?.tags.words.values ?? const <List<String>>[])
        ...words,
    ];
