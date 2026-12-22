// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart'
    show DescriptionSource, FigureDescription, NormRect;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/performance/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

class _Library implements FigureCatalog {
  @override
  Future<Uint8List?> spriteBytes(FigureId id) async => Uint8List.fromList([1]);

  @override
  Future<Figure?> figure(FigureId id) async => null;

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async =>
      id.value == 'wand'
          ? FigureMetadata(
              description: FigureDescription(
                  tags: TagSet({
                    TagCategory.light: ['magic'],
                    TagCategory.glow: ['changing'],
                  }),
                  source: DescriptionSource.ai))
          : null;

  @override
  Future<List<DrawingLight>> lights(DrawingId id) async => id.value == 'd'
      ? [
          DrawingLight(
              box: NormRect(0.7, 0, 0.9, 0.3),
              kind: 'sun',
              glow: const [],
              finding: 2)
        ]
      : const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StageSets implements StageSetCatalog {
  @override
  Future<List<ScreenLight>> flatLights(DrawingRef drawing) async =>
      drawing.id == 'flat'
          ? [
              PlacedScreenLight(
                  figure: const FigureRef('sun'),
                  x: 0.8,
                  y: 0.3,
                  scale: 0.5,
                  facing: Facing.left,
                  kind: 'sun',
                  glow: const ['golden']),
              PlateScreenLight(
                  left: 0.1,
                  top: 0.5,
                  right: 0.2,
                  bottom: 0.7,
                  kind: 'window',
                  glow: const ['optional']),
            ]
          : const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('a figure brings its light words (plan lights-and-toolkit)', () async {
    final images = StageTheaterImages(_Library(), _StageSets());
    final wand = (await images.figure(const FigureRef('wand')))!.light!;
    expect(wand.kind, 'magic');
    expect(wand.colour, 'changing');
    expect(wand.optional, isFalse);
    expect((await images.figure(const FigureRef('tree')))!.light, isNull);
  });

  test(
      'a stored flat image\'s lights come from its screen, a whole drawing\'s '
      'from its plate, a preview\'s from the play-through', () async {
    final images = StageTheaterImages(_Library(), _StageSets(), previews: {
      'preview': Uint8List.fromList([1]),
      'bare': Uint8List.fromList([2]),
    }, lights: {
      const DrawingRef('preview'): [
        PlacedScreenLight(
            figure: const FigureRef('moon'),
            x: 0.2,
            y: 0.2,
            scale: 0.4,
            facing: Facing.right,
            kind: 'moon')
      ],
    });
    final [sun, window] = await images.lights(const DrawingRef('flat'));
    sun as LayerLight;
    expect((sun.figure, sun.x, sun.y, sun.scale, sun.facing),
        (const FigureRef('sun'), 0.8, 0.3, 0.5, Facing.left));
    expect(sun.light, LightWords('sun', glow: const ['golden']));
    window as PlateLight;
    expect(window.box, const SpriteBox(0.1, 0.5, 0.2, 0.7));
    expect(window.light.optional, isTrue);

    final [drawn] = await images.lights(const DrawingRef('d'));
    expect((drawn as PlateLight).box, const SpriteBox(0.7, 0, 0.9, 0.3));
    expect(drawn.light.kind, 'sun');

    final [moon] = await images.lights(const DrawingRef('preview'));
    expect((moon as LayerLight).figure, const FigureRef('moon'));
    // A preview without lights has none (it is no stored flat or drawing).
    expect(await images.lights(const DrawingRef('bare')), isEmpty);
    expect(await images.lights(const DrawingRef('unknown')), isEmpty);
  });
}
