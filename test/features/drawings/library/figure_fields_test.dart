// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/background_plates.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

void main() {
  Figure figure(String id,
          {String? name,
          String drawing = 'd1',
          DefaultRole role = DefaultRole.actor,
          bool? speaks,
          List<String> tags = const [],
          int day = 1,
          int side = 10,
          bool plate = false}) =>
      Figure(
        id: FigureId(id),
        drawing: DrawingId(drawing),
        defaultRole: role,
        name: name,
        makesSounds: speaks,
        tags: tags,
        box: PixelBox(x: 0, y: 0, width: side, height: side),
        createdAt: DateTime.utc(2026, 12, day),
        plate: plate ? const AllCutOutsRemoved() : null,
      );

  ResourceUse story(String id, [String? title]) =>
      ResourceUse(ResourceRef(ResourceKind.story, id), title);
  ResourceUse stageSet(String id) =>
      ResourceUse(ResourceRef(ResourceKind.stageSet, id), null);

  final mia = FigureListing(
    figure('mia',
        name: 'Mia', tags: ['Knights'], day: 3, side: 30, speaks: true),
    description: FigureDescription(
      what: 'a mouse',
      summary: 'A grey mouse with a red scarf',
      sizeClass: SizeClass.small,
      tags: TagSet({
        TagCategory.kind: ['animal', 'mouse'],
      }),
      mouth: NormRect(0.4, 0.4, 0.6, 0.5),
      source: DescriptionSource.ai,
    ),
    measured: MeasuredLook(colours: [
      ColourShare(argb: 0xFF808080, share: 0.6, word: ColourWord.grey),
      ColourShare(argb: 0xFFFF0000, share: 0.2, word: ColourWord.red),
    ], brightness: 50, areaShare: 0.1, heightShare: 0.2),
    uses: [story('b', 'Bedtime'), story('a', 'Adventure'), stageSet('s')],
  );
  final tree = FigureListing(
    figure('tree',
        name: 'Älterer Baum',
        drawing: 'd2',
        role: DefaultRole.fixed,
        day: 2,
        side: 50),
    description: FigureDescription(
      what: 'a tree',
      parts: [PartFinding(label: 'branch')],
      source: DescriptionSource.ai,
    ),
    uses: [story('a', 'Adventure')],
  );
  final ball = FigureListing(figure('ball', drawing: 'gone', day: 1, side: 20));
  final plate = FigureListing(
      figure('plate', drawing: 'd2', day: 4, side: 90, plate: true));
  final rows = [mia, tree, ball, plate];
  final fields = figureFields(
      pictures: const [DrawingId('d2'), DrawingId('d1')],
      storyTitles: const {'a': 'Adventure', 'b': 'Bedtime'});

  List<String> found(ResourceQuery query) => [
        for (final group in applyQuery(rows, fields, query))
          for (final row in group.items) row.figure.id.value,
      ];
  List<String> chosen(String group, String option) =>
      found(const ResourceQuery().toggled(group, option));

  test('the search reads the name, what it is, the summary and the tags', () {
    List<String> search(String text, String target) =>
        found(ResourceQuery(text: text, targets: {target}));
    expect(search('mia', FigureFind.name), ['mia']);
    expect(search('alterer', FigureFind.name), ['tree']);
    expect(search('mouse', FigureFind.name), isEmpty);
    expect(search('mouse', FigureFind.what), ['mia']);
    expect(search('scarf', FigureFind.summary), ['mia']);
    expect(search('knights', FigureFind.tags), ['mia']);
    expect(search('animal', FigureFind.tags), ['mia'],
        reason: 'the described words too');
    // Every target when none is chosen.
    expect(found(const ResourceQuery(text: 'scarf')), ['mia']);
  });

  test('every filter narrows to its figures', () {
    expect(chosen(FigureFind.kind, FigureFind.background), ['plate']);
    expect(chosen(FigureFind.kind, FigureFind.figure), ['mia', 'tree', 'ball']);
    expect(chosen(FigureFind.role, DefaultRole.fixed.name), ['tree']);
    expect(chosen(FigureFind.speaks, FigureFind.yes), contains('mia'));
    expect(chosen(FigureFind.speaks, FigureFind.yes), isNot(contains('plate')),
        reason: 'a background has no role and no voice');
    expect(chosen(FigureFind.tags, tagKey('Knights')), ['mia']);
    expect(chosen(FigureFind.category(TagCategory.kind), 'mouse'), ['mia']);
    expect(chosen(FigureFind.colour, ColourWord.grey.name), ['mia'],
        reason: 'the main colour');
    expect(chosen(FigureFind.colour, ColourWord.red.name), isEmpty);
    expect(chosen(FigureFind.size, SizeClass.small.name), ['mia']);
    expect(chosen(FigureFind.parts, FigureFind.mouth), ['mia']);
    expect(chosen(FigureFind.parts, FigureFind.parts), ['tree']);
    expect(chosen(FigureFind.parts, FigureFind.none), ['plate', 'ball']);
    expect(chosen(FigureFind.named, FigureFind.no), ['plate', 'ball']);
    expect(chosen(FigureFind.used, FigureFind.yes), ['mia', 'tree']);
    expect(chosen(FigureFind.used, FigureFind.no), ['plate', 'ball']);
    expect(chosen(FigureFind.picture, 'd2'), ['plate', 'tree']);
  });

  test('the open groups offer what the figures carry', () {
    final counts = optionCounts(rows, fields, const ResourceQuery());
    expect(counts[FigureFind.tags], {tagKey('Knights'): 1});
    expect(counts[FigureFind.picture], {'d1': 1, 'd2': 2, 'gone': 1});
    expect(counts[FigureFind.category(TagCategory.kind)],
        {'animal': 1, 'mouse': 1});
    expect(counts[FigureFind.category(TagCategory.form)], isEmpty);
  });

  test('sorted by date (newest first), name, use and size', () {
    List<String> sorted(String sort, {bool? descending}) =>
        found(ResourceQuery(sort: sort, descending: descending));
    expect(found(const ResourceQuery()), ['plate', 'mia', 'tree', 'ball']);
    expect(sorted(FigureFind.newest, descending: false),
        ['ball', 'tree', 'mia', 'plate']);
    // By name: "Älterer Baum" before "Mia", the unnamed after the named.
    expect(sorted(FigureFind.name).take(2), ['tree', 'mia']);
    expect(sorted(FigureFind.mostUsed).take(2), ['mia', 'tree']);
    expect(sorted(FigureFind.biggest), ['plate', 'tree', 'mia', 'ball']);
  });

  test('grouped by picture, by tag and by story', () {
    List<String> grouped(String group) => [
          for (final g in applyQuery(rows, fields, ResourceQuery(group: group)))
            '${g.key}: ${[
              for (final row in g.items) row.figure.id.value
            ].join(' ')}',
        ];
    // The pictures in the library's order; a figure of an unlisted picture last.
    expect(grouped(FigureFind.byPicture),
        ['d2: plate tree', 'd1: mia', 'null: ball']);
    expect(grouped(FigureFind.byTag),
        ['${tagKey('Knights')}: mia', 'null: plate tree ball']);
    // By story title; a figure in two stories is in both; stage sets don't count.
    expect(grouped(FigureFind.byStory),
        ['a: mia tree', 'b: mia', 'null: plate ball']);
  });

  test('a chooser searches and sorts, without filters or groups', () {
    final chooser = figureFields().searchAndSort();
    expect(chooser.filters, isEmpty);
    expect(chooser.groupings, isEmpty);
    expect([for (final t in chooser.targets) t.id],
        [for (final t in fields.targets) t.id]);
    expect([for (final s in chooser.sorts) s.id],
        [for (final s in fields.sorts) s.id]);
  });
}
