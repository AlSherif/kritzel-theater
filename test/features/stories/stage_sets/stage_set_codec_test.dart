// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stage_set_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

List<StageScreen> sample() => [
      StageScreen(
        id: const ScreenId('sc1'),
        base: const PlateScreenBase(FigureRef('plate')),
        figures: [
          PlacedFigure(
            id: const PlacedFigureId('p1'),
            figure: const FigureRef('castle'),
            x: 0.25,
            y: 0.75,
            scale: 2.5,
            facing: Facing.left,
            role: StageRole.fixed,
            makesSounds: false,
            name: 'Castle',
            description: 'Old and grey',
            tags: const ['stone'],
          ),
          PlacedFigure(
            id: const PlacedFigureId('p2'),
            figure: const FigureRef('dragon'),
            x: 0.5,
            y: 0.8,
            role: StageRole.actor,
            makesSounds: true,
          ),
        ],
      ),
      StageScreen(
        id: const ScreenId('sc2'),
        base: const PaperScreenBase(
            GradientFill(topArgb: 0xFF0000FF, bottomArgb: 0xFF00FF00)),
        way: ScreenWay(
            toward: ScreenDirection.right,
            loop: const [PaperScreenBase(SolidFill(0xFF123456))],
            loopScreens: 3),
      ),
    ];

/// [json] decoded, changed by [edit], encoded again.
String edited(void Function(List<dynamic> screens) edit) {
  final list = jsonDecode(encodeScreens(sample())) as List<dynamic>;
  edit(list);
  return jsonEncode(list);
}

void main() {
  test('round trip keeps every field', () {
    final json = encodeScreens(sample());
    final back = decodeScreens(json, screensFormatVersion);
    expect(encodeScreens(back), json);
    final f = back.first.figures.first;
    expect((f.id.value, f.figure.id, f.x, f.y, f.scale, f.facing, f.role),
        ('p1', 'castle', 0.25, 0.75, 2.5, Facing.left, StageRole.fixed));
    expect((f.name, f.description), ('Castle', 'Old and grey'));
    expect(f.tags, ['stone']);
    expect((back.first.base as PlateScreenBase).plate.id, 'plate');
    final way = back.last.way!;
    expect((way.toward, way.loopScreens, way.loop.length),
        (ScreenDirection.right, 3, 1));
    expect(((back.last.base as PaperScreenBase).fill as GradientFill).topArgb,
        0xFF0000FF);
  });

  test('every key is written', () {
    final list = jsonDecode(encodeScreens(sample())) as List<dynamic>;
    final figure = (list.first['figures'] as List).last as Map;
    expect(figure.keys.toSet(), {
      'id', 'figure', 'x', 'y', 'scale', 'facing', 'role', 'makesSounds', //
      'name', 'description', 'tags',
    });
    expect(figure['name'], isNull);
    expect((list.first as Map)['way'], isNull);
  });

  test('rejects unknown and missing keys', () {
    expect(
        () => decodeScreens(
            edited((s) => s.first['extra'] = 1), screensFormatVersion),
        throwsFormatException);
    expect(
        () => decodeScreens(
            edited((s) => (s.first['figures'] as List).first.remove('name')),
            screensFormatVersion),
        throwsFormatException);
    expect(
        () => decodeScreens(
            edited((s) => s.first['base']['extra'] = 1), screensFormatVersion),
        throwsFormatException);
  });

  test('rejects unknown enum values and types', () {
    expect(
        () => decodeScreens(
            edited((s) => (s.first['figures'] as List).first['role'] = 'hero'),
            screensFormatVersion),
        throwsFormatException);
    expect(
        () => decodeScreens(edited((s) => s.first['base']['type'] = 'drawing'),
            screensFormatVersion),
        throwsFormatException);
    expect(
        () => decodeScreens(
            edited((s) => (s.first['figures'] as List).first['x'] = 'left'),
            screensFormatVersion),
        throwsFormatException);
  });

  test('rejects a way on the first screen and a later screen without one', () {
    expect(
        () => decodeScreens(edited((s) => s.first['way'] = s.last['way']),
            screensFormatVersion),
        throwsFormatException);
    expect(
        () => decodeScreens(
            edited((s) => s.last['way'] = null), screensFormatVersion),
        throwsFormatException);
  });

  test('a way up or down reads (format v2); a second tile is an error', () {
    for (final toward in ['up', 'down']) {
      final screens = decodeScreens(
          edited((s) => s.last['way']['toward'] = toward),
          screensFormatVersion);
      expect(screens.last.way!.toward.name, toward);
    }
    expect(
        () => decodeScreens(edited((s) => s.last['way']['toward'] = 'sideways'),
            screensFormatVersion),
        throwsFormatException);
    expect(
        () => decodeScreens(
            edited((s) => (s.last['way']['loop'] as List)
                .add(s.last['way']['loop'].first)),
            screensFormatVersion),
        throwsFormatException);
  });

  test('rejects a newer version and values out of limits', () {
    expect(
        () => decodeScreens(encodeScreens(sample()), 2), throwsFormatException);
    expect(
        () => decodeScreens(
            edited((s) => (s.first['figures'] as List).first['scale'] = 5),
            screensFormatVersion),
        throwsFormatException);
    expect(
        () => decodeScreens('[]', screensFormatVersion), throwsFormatException);
  });
}
