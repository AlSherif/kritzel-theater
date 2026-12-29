// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart';
import 'package:kritzel_theater/features/drawings/library_tabs/domain/picture_fields.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

void main() {
  Drawing drawing(String id, DateTime at, {bool looked = false}) => Drawing(
      id: DrawingId(id),
      createdAt: at,
      widthPx: 100,
      heightPx: 80,
      analysedAt: looked ? at : null);
  Figure figure(String id, String drawing, {String? name}) => Figure(
        id: FigureId(id),
        drawing: DrawingId(drawing),
        defaultRole: DefaultRole.actor,
        name: name,
        box: PixelBox(x: 0, y: 0, width: 10, height: 10),
        createdAt: DateTime.utc(2026),
      );

  // Local days, as the groups by day are the family's days.
  final farm = PictureListing(
    drawing('farm', DateTime(2026, 12, 3, 9), looked: true),
    description: DrawingDescription(
      title: 'Bauernhof',
      summary: 'A farm with a red barn',
      tags: TagSet({
        TagCategory.style: ['scribbly'],
      }),
      source: DescriptionSource.ai,
    ),
    figures: [figure('cow', 'farm', name: 'Kuh Lotte'), figure('hen', 'farm')],
    inStory: true,
  );
  final castle = PictureListing(
    drawing('castle', DateTime(2026, 12, 3, 18)),
    description:
        DrawingDescription(title: 'Castle', source: DescriptionSource.family),
    figures: [figure('knight', 'castle', name: 'Knight')],
    inStageSet: true,
  );
  final blank = PictureListing(drawing('blank', DateTime(2026, 12, 1, 12)));
  final rows = [farm, castle, blank];

  List<String> found(ResourceQuery query) => [
        for (final group in applyQuery(rows, pictureFields, query))
          for (final row in group.items) row.drawing.id.value,
      ];
  List<String> chosen(String group, String option) =>
      found(const ResourceQuery().toggled(group, option));

  test('the search reads the title, the summary, the words and the figures',
      () {
    List<String> search(String text, String target) =>
        found(ResourceQuery(text: text, targets: {target}));
    expect(search('bauern', PictureFind.title), ['farm']);
    expect(search('barn', PictureFind.title), isEmpty);
    expect(search('barn', PictureFind.summary), ['farm']);
    expect(search('scribbly', PictureFind.tags), ['farm']);
    expect(search('lotte', PictureFind.figures), ['farm']);
    expect(found(const ResourceQuery(text: 'knight')), ['castle']);
  });

  test('every filter narrows to its pictures', () {
    expect(chosen(PictureFind.aiLooked, PictureFind.yes), ['farm']);
    expect(chosen(PictureFind.aiLooked, PictureFind.no), ['castle', 'blank']);
    expect(chosen(PictureFind.figuresCut, PictureFind.no), ['blank']);
    expect(chosen(PictureFind.stageSet, PictureFind.yes), ['castle']);
    expect(chosen(PictureFind.story, PictureFind.yes), ['farm']);
    expect(chosen(PictureFind.made, PictureFind.nothing), ['blank']);
    expect(chosen(PictureFind.tags, tagKey('scribbly')), ['farm']);
    expect(blank.nothingMade, isTrue);
    expect(castle.nothingMade, isFalse);
  });

  test('sorted by date (newest first, or oldest), title and figures', () {
    expect(found(const ResourceQuery()), ['castle', 'farm', 'blank']);
    expect(
        found(const ResourceQuery(sort: PictureFind.newest, descending: false)),
        ['blank', 'farm', 'castle']);
    // The untitled last.
    expect(found(const ResourceQuery(sort: PictureFind.title)),
        ['farm', 'castle', 'blank']);
    expect(found(const ResourceQuery(sort: PictureFind.mostFigures)),
        ['farm', 'castle', 'blank']);
  });

  test('grouped by day (the newest day first) and by word', () {
    List<String> grouped(String group) => [
          for (final g
              in applyQuery(rows, pictureFields, ResourceQuery(group: group)))
            '${g.key}: ${[
              for (final row in g.items) row.drawing.id.value
            ].join(' ')}',
        ];
    expect(grouped(PictureFind.byDay),
        ['2026-12-03: castle farm', '2026-12-01: blank']);
    expect(grouped(PictureFind.byTag),
        ['${tagKey('scribbly')}: farm', 'null: castle blank']);
    expect(dayKey(DateTime(2026, 1, 5, 23, 59)), '2026-01-05');
  });
}
