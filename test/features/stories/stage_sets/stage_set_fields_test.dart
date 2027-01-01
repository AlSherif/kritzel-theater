// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart'
    show FigureRef;
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_fields.dart';

void main() {
  PlacedFigure placed(String id, StageRole role) => PlacedFigure(
      figure: FigureRef(id), x: 0.5, y: 0.5, role: role, makesSounds: false);
  StageScreen screen(String id,
          {bool plate = false,
          List<PlacedFigure> figures = const [],
          bool first = true}) =>
      StageScreen(
          id: ScreenId(id),
          base: plate
              ? PlateScreenBase(FigureRef('plate-$id'))
              : const PaperScreenBase(),
          figures: figures,
          way: first ? null : ScreenWay(toward: ScreenDirection.right));
  ResourceUse story(String id, [String? title]) =>
      ResourceUse(ResourceRef(ResourceKind.story, id), title);

  final garden = StageSetListing(
    StageSet(
      id: const StageSetId('garden'),
      title: 'Garten',
      setting: 'A sunny garden behind the house',
      tags: const ['Summer'],
      screens: [
        screen('a', plate: true, figures: [placed('mia', StageRole.actor)]),
        screen('b', first: false),
      ],
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 5),
    ),
    picture: 'd1',
    // Its second scene comes from another picture.
    pictures: const {'d1', 'd3'},
    figureNames: const ['Mia'],
    stories: [story('b', 'Bedtime'), story('a', 'Adventure')],
  );
  final castle = StageSetListing(
    StageSet(
      id: const StageSetId('castle'),
      title: 'Castle',
      screens: [
        screen('a', plate: true, figures: [placed('tree', StageRole.fixed)]),
      ],
      createdAt: DateTime.utc(2026, 12, 3),
      updatedAt: DateTime.utc(2026, 12, 3),
    ),
    picture: 'd2',
    pictures: const {'d2'},
    figureNames: const ['Tree'],
    stories: [story('a', 'Adventure')],
  );
  final paper = StageSetListing(StageSet(
    id: const StageSetId('paper'),
    screens: [screen('a')],
    createdAt: DateTime.utc(2026, 12, 2),
    updatedAt: DateTime.utc(2026, 12, 4),
  ));
  final rows = [garden, castle, paper];
  final fields = stageSetFields(
      pictures: const ['d2', 'd1'],
      storyTitles: const {'a': 'Adventure', 'b': 'Bedtime'});

  List<String> found(ResourceQuery query) => [
        for (final group in applyQuery(rows, fields, query))
          for (final row in group.items) row.set.id.value,
      ];
  List<String> chosen(String group, String option) =>
      found(const ResourceQuery().toggled(group, option));

  test('the search reads the title, the place, the figures and the tags', () {
    List<String> search(String text, String target) =>
        found(ResourceQuery(text: text, targets: {target}));
    expect(search('garten', StageSetFind.title), ['garden']);
    expect(search('sunny', StageSetFind.title), isEmpty);
    expect(search('sunny house', StageSetFind.setting), ['garden']);
    expect(search('tree', StageSetFind.figures), ['castle']);
    expect(search('summer', StageSetFind.tags), ['garden']);
  });

  test('every filter narrows to its stage sets', () {
    expect(chosen(StageSetFind.tags, tagKey('Summer')), ['garden']);
    expect(chosen(StageSetFind.scenes, StageSetFind.several), ['garden']);
    expect(chosen(StageSetFind.scenes, StageSetFind.one), ['paper', 'castle']);
    expect(chosen(StageSetFind.base, StageSetFind.paper), ['paper']);
    expect(chosen(StageSetFind.base, StageSetFind.fromPicture),
        ['garden', 'castle']);
    expect(chosen(StageSetFind.actors, StageSetFind.yes), ['garden']);
    expect(chosen(StageSetFind.used, StageSetFind.no), ['paper']);
    expect(chosen(StageSetFind.picture, 'd2'), ['castle']);
    expect(chosen(StageSetFind.picture, 'd1'), ['garden']);
    expect(chosen(StageSetFind.picture, 'd3'), ['garden'],
        reason: 'every scene counts');
  });

  test('sorted by last change (first), date, title and scenes', () {
    expect(found(const ResourceQuery()), ['garden', 'paper', 'castle']);
    expect(found(const ResourceQuery(sort: StageSetFind.newest)),
        ['castle', 'paper', 'garden']);
    // The untitled last.
    expect(found(const ResourceQuery(sort: StageSetFind.title)),
        ['castle', 'garden', 'paper']);
    expect(found(const ResourceQuery(sort: StageSetFind.mostScenes)).first,
        'garden');
  });

  test('grouped by picture, by tag and by story', () {
    List<String> grouped(String group) => [
          for (final g in applyQuery(rows, fields, ResourceQuery(group: group)))
            '${g.key}: ${[
              for (final row in g.items) row.set.id.value
            ].join(' ')}',
        ];
    expect(grouped(StageSetFind.byPicture),
        ['d2: castle', 'd1: garden', 'null: paper']);
    expect(grouped(StageSetFind.byTag),
        ['${tagKey('Summer')}: garden', 'null: paper castle']);
    expect(grouped(StageSetFind.byStory),
        ['a: garden castle', 'b: garden', 'null: paper']);
  });
}
