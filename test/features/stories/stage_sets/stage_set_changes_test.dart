// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_changes.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

void main() {
  PlacedFigure fox({double x = 0.3, List<String> tags = const []}) =>
      PlacedFigure(
          id: const PlacedFigureId('p1'),
          figure: const FigureRef('fox'),
          x: x,
          y: 0.9,
          role: StageRole.actor,
          makesSounds: true,
          tags: tags);

  StageScreen screen(String id,
          {ScreenBase base = const PaperScreenBase(),
          List<PlacedFigure>? figures,
          ScreenWay? way}) =>
      StageScreen(
          id: ScreenId(id), base: base, figures: figures ?? [fox()], way: way);

  /// A set of [screens]; every screen after the first gets a way in.
  StageSet set(List<StageScreen> screens) => StageSet(
      id: const StageSetId('s'),
      title: 'S',
      screens: [
        for (final (i, s) in screens.indexed)
          i == 0 || s.way != null
              ? s
              : screen(s.id.value,
                  base: s.base,
                  figures: s.figures,
                  way: ScreenWay(toward: ScreenDirection.right)),
      ],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026));

  test('the same screens are the same, built anew', () {
    expect(sameScreen(screen('a'), screen('a')), isTrue);
    expect(
        sameScreen(screen('b', way: ScreenWay(toward: ScreenDirection.right)),
            screen('b', way: ScreenWay(toward: ScreenDirection.right))),
        isTrue);
    expect(sameScreens([screen('a')], [screen('a')]), isTrue);
  });

  test('any changed field makes a screen differ', () {
    final base = screen('a');
    for (final other in [
      screen('x'),
      screen('a', base: const PaperScreenBase(SolidFill(0xFF000000))),
      screen('a',
          base: const PaperScreenBase(GradientFill(topArgb: 1, bottomArgb: 2))),
      screen('a', base: const PlateScreenBase(FigureRef('plate'))),
      screen('a', figures: [fox(x: 0.4)]),
      screen('a', figures: [
        fox(tags: ['red'])
      ]),
      screen('a', figures: []),
      screen('a', way: ScreenWay(toward: ScreenDirection.left)),
    ]) {
      expect(sameScreen(base, other), isFalse);
    }
    expect(
        sameScreen(
            screen('a',
                base: const PaperScreenBase(
                    GradientFill(topArgb: 1, bottomArgb: 2))),
            screen('a',
                base: const PaperScreenBase(
                    GradientFill(topArgb: 1, bottomArgb: 3)))),
        isFalse);
    expect(sameScreens([screen('a')], [screen('a'), screen('b')]), isFalse);
  });

  test('changedScreens names the changed and dropped screens of the stored set',
      () {
    final stored = set([screen('a'), screen('b'), screen('c')]);
    final edited = set([
      screen('a'),
      screen('b', figures: [fox(x: 0.6)]),
      screen('d'),
    ]);
    expect(changedScreens(stored, edited),
        [const ScreenId('b'), const ScreenId('c')]);
  });

  test('living: a figure gone from the library is no change', () {
    final stored = set([screen('a')]);
    final edited = set([screen('a', figures: [])]);
    expect(changedScreens(stored, edited), [const ScreenId('a')]);
    expect(
        changedScreens(stored, edited,
            living: (s) => s.withChanges(figures: [])),
        isEmpty);
  });
}
