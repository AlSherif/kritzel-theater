// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings_model.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart'
    show PixelBox;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/library_model.dart';
import 'package:kritzel_theater/features/stories/script/script.dart'
    show FigureRef;
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets_model.dart';

/// Which pictures a story comes from: the one rule behind "Made together" and the Stories tab's
/// filter "From picture".
void main() {
  Figure figure(String id, String drawing) => Figure(
      id: FigureId(id),
      drawing: DrawingId(drawing),
      defaultRole: DefaultRole.actor,
      box: PixelBox(x: 0, y: 0, width: 10, height: 10),
      createdAt: DateTime.utc(2026));
  final figures = {
    for (final f in [
      figure('mia', 'room'),
      figure('sun', 'sheet'),
      figure('wood', 'forest'),
    ])
      f.id: f,
  };
  StageSet set(String id, List<String?> plates) => StageSet(
        id: StageSetId(id),
        screens: [
          for (final (i, plate) in plates.indexed)
            StageScreen(
                id: ScreenId('$i'),
                base: plate == null
                    ? const PaperScreenBase()
                    : PlateScreenBase(FigureRef(plate)),
                way: i == 0 ? null : ScreenWay(toward: ScreenDirection.right)),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
  const room = DrawingId('room'),
      sheet = DrawingId('sheet'),
      forest = DrawingId('forest');
  ResourceRef used(ResourceKind kind, String id) => ResourceRef(kind, id);
  const a = StoryId('a'), b = StoryId('b'), c = StoryId('c');

  test('a stage set comes from the pictures of all its scenes', () {
    expect(picturesOfStageSet(set('s', ['sun', null, 'wood', 'sun']), figures),
        {sheet, forest});
    expect(picturesOfStageSet(set('s', [null]), figures), isEmpty);
    expect(picturesOfStageSet(set('s', ['gone']), figures), isEmpty);
  });

  test(
      'a story comes from the pictures it uses, its figures\' and its stage '
      'sets\'', () {
    final found = picturesOfStories({
      used(ResourceKind.drawing, 'room'): {a},
      used(ResourceKind.figure, 'sun'): {a, b},
      used(ResourceKind.stageSet, 'walk'): {b},
      used(ResourceKind.stageSet, 'paper'): {c},
    }, stageSets: [
      set('walk', [null, 'wood']),
      set('paper', [null]),
    ], figures: figures);
    expect(found, {
      a: {room, sheet},
      b: {sheet, forest},
    });
  });

  test('a figure or a stage set that is gone names no picture', () {
    expect(
        picturesOfStories({
          used(ResourceKind.figure, 'gone'): {a},
          used(ResourceKind.stageSet, 'gone'): {a},
        }, stageSets: const [], figures: figures),
        isEmpty);
  });
}
