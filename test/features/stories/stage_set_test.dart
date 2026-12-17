// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart'
    show FigureLimits;
import 'package:kritzel_theater/features/drawings/library/domain/tags.dart'
    as drawings;
import 'package:kritzel_theater/features/stories/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/domain/stage_set_tags.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

PlacedFigure placed(
        {StageRole role = StageRole.fixed,
        bool makesSounds = false,
        double scale = 1.0,
        double x = 0.5,
        double y = 0.8,
        String? id}) =>
    PlacedFigure(
      id: id == null ? null : PlacedFigureId(id),
      figure: const FigureRef('f1'),
      x: x,
      y: y,
      scale: scale,
      role: role,
      makesSounds: makesSounds,
    );

StageSet stageSet({List<StageScreen>? screens, String? title}) => StageSet(
      id: const StageSetId('s1'),
      title: title,
      screens: screens ?? [StageScreen(base: const PaperScreenBase())],
      createdAt: DateTime.utc(2026, 12, 11),
      updatedAt: DateTime.utc(2026, 12, 11),
    );

void main() {
  test(
      'stored names hold a library figure\'s whole name (nothing the AI '
      'writes is cut); typing stays short', () {
    expect(StageSetLimits.maxNameLength,
        greaterThanOrEqualTo(FigureLimits.maxNameLength));
    expect(StageSetLimits.maxSettingLength,
        greaterThanOrEqualTo(FigureLimits.maxNameLength));
    expect(StageSetLimits.maxTypedNameLength, 40);
    expect(typedStageTextLimit(40, null), 40);
    expect(typedStageTextLimit(40, 'x' * 70), 70);
  });

  group('PlacedFigure', () {
    test('a fixed silent figure is flattened, every other one is live', () {
      expect(placed().isLive, isFalse);
      expect(placed(makesSounds: true).isLive, isTrue);
      expect(placed(role: StageRole.movable).isLive, isTrue);
      expect(placed(role: StageRole.actor).isLive, isTrue);
    });

    test('scale limits depend on being live', () {
      expect(placed(scale: 0.1).scale, 0.1);
      expect(placed(scale: 3.0).scale, 3.0);
      expect(() => placed(scale: 0.09), throwsArgumentError);
      expect(() => placed(scale: 3.1), throwsArgumentError);
      expect(
          () => placed(role: StageRole.actor, scale: 0.4), throwsArgumentError);
      expect(
          () => placed(role: StageRole.actor, scale: 2.1), throwsArgumentError);
      expect(placed(role: StageRole.actor, scale: 2.0).scale, 2.0);
    });

    test('lies on the stage', () {
      expect(() => placed(x: -0.1), throwsArgumentError);
      expect(() => placed(y: 1.1), throwsArgumentError);
    });

    test('going live clamps the scale into the script range', () {
      final small = placed(scale: 0.2);
      expect(small.withRole(StageRole.actor).scale, 0.5);
      expect(placed(scale: 2.8).withChanges(makesSounds: true).scale, 2.0);
      // Back to fixed keeps the clamped size.
      expect(
          small.withRole(StageRole.actor).withRole(StageRole.fixed).scale, 0.5);
    });

    test('the role switches makes sounds: on for actors, off otherwise', () {
      final actor = placed().withRole(StageRole.actor);
      expect(actor.makesSounds, isTrue);
      expect(actor.withRole(StageRole.movable).makesSounds, isFalse);
      expect(actor.withRole(StageRole.fixed).makesSounds, isFalse);
      // The family may switch it back.
      expect(
          actor
              .withRole(StageRole.fixed)
              .withChanges(makesSounds: true)
              .makesSounds,
          isTrue);
    });

    test('placed starts with the given defaults and clamps the scale', () {
      final f = PlacedFigure.placed(
          figure: const FigureRef('f'),
          x: 0.5,
          y: 0.5,
          scale: 0.2,
          role: StageRole.movable,
          makesSounds: false,
          name: '  Ball ');
      expect(f.role, StageRole.movable);
      expect(f.makesSounds, isFalse);
      expect(f.scale, 0.5);
      expect(f.name, 'Ball');
      expect(f.description, isNull);
      expect(f.tags, isEmpty);
    });

    test('texts are trimmed and cut to their limits', () {
      final f = placed().withChanges(
          name: 'x' * 1200, description: 'y' * 250, tags: [' a ', 'A', 'b']);
      expect(f.name!.length, StageSetLimits.maxNameLength);
      // A long name from the library (the AI's, up to 1,000 characters) is kept whole.
      expect(placed().withChanges(name: 'n' * 1000).name!.length, 1000);
      expect(f.description!.length, StageSetLimits.maxDescriptionLength);
      expect(f.tags, ['a', 'b']);
      expect(f.withChanges(name: '').name, isNull);
    });

    test('a copy gets a new id and keeps the rest', () {
      final f = placed(role: StageRole.actor, makesSounds: true);
      final c = f.copied();
      expect(c.id, isNot(f.id));
      expect((c.figure, c.role, c.makesSounds, c.x, c.scale),
          (f.figure, f.role, f.makesSounds, f.x, f.scale));
    });
  });

  group('StageScreen and StageSet', () {
    test('a screen holds at most 24 figures with unique ids', () {
      expect(
          () => StageScreen(base: const PaperScreenBase(), figures: [
                for (var i = 0; i < 25; i++) placed(),
              ]),
          throwsArgumentError);
      expect(
          () => StageScreen(
              base: const PaperScreenBase(),
              figures: [placed(id: 'a'), placed(id: 'a')]),
          throwsArgumentError);
    });

    test('a stage set has 1..6 screens, a way only from the second on', () {
      StageScreen later() => StageScreen(
          base: const PaperScreenBase(),
          way: ScreenWay(toward: ScreenDirection.right));
      expect(() => stageSet(screens: []), throwsArgumentError);
      expect(
          () => stageSet(screens: [
                StageScreen(base: const PaperScreenBase()),
                for (var i = 0; i < 6; i++) later(),
              ]),
          throwsArgumentError);
      expect(
          stageSet(screens: [
            StageScreen(base: const PaperScreenBase()),
            later()
          ]).screens,
          hasLength(2));
      expect(() => stageSet(screens: [later()]), throwsArgumentError);
      expect(
          () => stageSet(screens: [
                StageScreen(base: const PaperScreenBase()),
                StageScreen(base: const PaperScreenBase()),
              ]),
          throwsArgumentError);
    });

    test('a way allows left and right and one loop tile until M4', () {
      expect(() => ScreenWay(toward: ScreenDirection.up), throwsArgumentError);
      expect(
          () => ScreenWay(toward: ScreenDirection.down), throwsArgumentError);
      expect(
          () => ScreenWay(
              toward: ScreenDirection.left,
              loop: const [PaperScreenBase(), PaperScreenBase()],
              loopScreens: 2),
          throwsArgumentError);
      expect(
          () => ScreenWay(
              toward: ScreenDirection.left,
              loop: const [PaperScreenBase()],
              loopScreens: 0),
          throwsArgumentError);
      expect(
          () => ScreenWay(
              toward: ScreenDirection.left,
              loop: const [PaperScreenBase()],
              loopScreens: 9),
          throwsArgumentError);
      expect(() => ScreenWay(toward: ScreenDirection.left, loopScreens: 1),
          throwsArgumentError);
      expect(
          ScreenWay(
                  toward: ScreenDirection.left,
                  loop: const [PaperScreenBase()],
                  loopScreens: 8)
              .loopScreens,
          8);
    });

    test('title and setting are normalized; a copy gets new ids', () {
      final set =
          stageSet(title: '  Castle  ').withChanges(setting: 's' * 1200);
      expect(set.title, 'Castle');
      expect(set.setting!.length, StageSetLimits.maxSettingLength);
      final copy =
          set.copied(const StageSetId('s2'), now: DateTime.utc(2026, 12, 12));
      expect(copy.id.value, 's2');
      expect(copy.screens.single.id, isNot(set.screens.single.id));
      expect(copy.title, 'Castle');
    });
  });

  group('path of screens', () {
    StageScreen screen(String id, [ScreenDirection? toward]) => StageScreen(
        id: ScreenId(id),
        base: const PaperScreenBase(),
        way: toward == null ? null : ScreenWay(toward: toward));
    final path = [
      screen('a'),
      screen('b', ScreenDirection.right),
      screen('c', ScreenDirection.left),
    ];
    List<(String, ScreenDirection?)> shape(List<StageScreen> screens) =>
        [for (final s in screens) (s.id.value, s.way?.toward)];

    test('moving a screen keeps the ways in place', () {
      expect(shape(screensMoved(path, 0, 1)), [
        ('b', null),
        ('a', ScreenDirection.right),
        ('c', ScreenDirection.left),
      ]);
      expect(shape(screensMoved(path, 2, 1)), [
        ('a', null),
        ('c', ScreenDirection.right),
        ('b', ScreenDirection.left),
      ]);
      // A valid stage set either way.
      expect(stageSet(screens: screensMoved(path, 2, 0)).screens, hasLength(3));
    });

    test('removing a screen: the next one keeps its way; a new first has none',
        () {
      expect(shape(screensWithout(path, 1)),
          [('a', null), ('c', ScreenDirection.left)]);
      expect(shape(screensWithout(path, 0)),
          [('b', null), ('c', ScreenDirection.left)]);
    });

    test('a way changes direction and tile, keeping its count', () {
      final way = ScreenWay(toward: ScreenDirection.right);
      final tiled = way.withTile(const PaperScreenBase());
      expect((tiled.loop.length, tiled.loopScreens), (1, 1));
      final longer = tiled.withTile(tiled.loop.single, screens: 5);
      expect(longer.withDirection(ScreenDirection.left).loopScreens, 5);
      expect(longer.withTile(null).loopScreens, 0);
      expect(screen('x').withWay(way).way, same(way));
    });
  });

  test('stage set tags follow the drawings module rule', () {
    final samples = [
      ['  Knights ', 'knights', 'Äpfel', 'apfel', 'Zebra', '', '   '],
      ['x' * 40, '  many   spaces  here '],
      [for (var i = 0; i < 25; i++) 'tag $i'],
      ['ß', 'ss', 'SS', 'Oma\'s visit'],
    ];
    for (final tags in samples) {
      expect(normalizeStageSetTags(tags), drawings.normalizeTags(tags));
    }
    expect(StageSetTagLimits.maxLength, drawings.TagLimits.maxLength);
    expect(StageSetTagLimits.maxPerItem, drawings.TagLimits.maxPerItem);
    final items = [
      ['b', 'A'],
      ['a', 'C'],
    ];
    expect(countStageSetTags(items), drawings.countTags(items));
  });
}
