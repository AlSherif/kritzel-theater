// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart'
    show DescriptionSource, DrawingDescription, FigureDescription, NormRect;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/performance/presentation/stage_theater_images.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

class _Library implements FigureCatalog {
  /// The plate each `lights` call asked for (null: the automatic plate).
  final List<FigureId?> lightPlates = [];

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
                    TagCategory.lightsource: ['magic'],
                    TagCategory.glow: ['changing'],
                  }),
                  source: DescriptionSource.ai))
          : null;

  @override
  Future<DrawingMetadata?> drawingMetadata(DrawingId id) async =>
      switch (id.value) {
        'forest' => DrawingMetadata(
            description: DrawingDescription(
                setting: 'a forest', source: DescriptionSource.ai)),
        'plain' => const DrawingMetadata(),
        _ => null,
      };

  @override
  Future<List<DrawingLight>> lights(DrawingId id, {FigureId? plate}) async {
    lightPlates.add(plate);
    return id.value == 'd'
        ? [
            DrawingLight(
                box: NormRect(0.7, 0, 0.9, 0.3),
                light: LightTags('sun'),
                finding: 2)
          ]
        : const [];
  }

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
                  light: LightTags('sun', glow: const ['golden'])),
              PlateScreenLight(
                  left: 0.1,
                  top: 0.5,
                  right: 0.2,
                  bottom: 0.7,
                  light: LightTags('window', glow: const ['optional'])),
            ]
          : const [];

  @override
  Future<PictureArea?> flatPicture(DrawingRef drawing) async =>
      switch (drawing.id) {
        'flat' => (left: 0.36, top: 0.0, right: 0.64, bottom: 1.0),
        'broken' => (left: 0.5, top: 0.0, right: 1.5, bottom: 1.0),
        _ => null,
      };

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
    final library = _Library();
    final images = StageTheaterImages(library, _StageSets(), previews: {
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
            light: LightTags('moon'))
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
    // A whole drawing plays its automatic plate (review "Lights & stage" H4).
    expect(library.lightPlates.last, isNull);

    final [moon] = await images.lights(const DrawingRef('preview'));
    expect((moon as LayerLight).figure, const FigureRef('moon'));
    // A preview without lights has none (it is no stored flat or drawing).
    expect(await images.lights(const DrawingRef('bare')), isEmpty);
    expect(await images.lights(const DrawingRef('unknown')), isEmpty);
  });

  test(
      'a flat image\'s picture comes from the given pictures, else the stored '
      'flat image; none for a whole drawing (plan lighting-part)', () async {
    final images = StageTheaterImages(_Library(), _StageSets(), previews: {
      'preview-1': Uint8List.fromList([1]),
      'preview-2': Uint8List.fromList([2]),
    }, pictures: {
      const DrawingRef('preview-1'): (
        left: 0.2,
        top: 0.1,
        right: 0.8,
        bottom: 0.9
      ),
    });
    expect(await images.picture(const DrawingRef('preview-1')),
        const SpriteBox(0.2, 0.1, 0.8, 0.9));
    expect(await images.picture(const DrawingRef('preview-2')), isNull,
        reason: 'a preview without a picture is not looked up as stored');
    expect(await images.picture(const DrawingRef('flat')),
        const SpriteBox(0.36, 0, 0.64, 1));
    expect(await images.picture(const DrawingRef('d')), isNull,
        reason: 'a whole drawing is the whole image');
    expect(await images.picture(const DrawingRef('broken')), isNull,
        reason: 'an unusable box plays as the whole image');
  });

  test(
      'a whole drawing keeps its own setting; a flat image or a preview takes the '
      'stage set\'s (plan light-sources-and-shapes, code review)', () async {
    final images = StageTheaterImages(_Library(), _StageSets(), previews: {
      'preview-1': Uint8List.fromList([1])
    }, setting: const [
      'a bedroom'
    ]);
    expect(await images.setting(const DrawingRef('forest')), ['a forest']);
    expect(await images.setting(const DrawingRef('plain')), isEmpty);
    expect(await images.setting(const DrawingRef('flat')), ['a bedroom']);
    expect(await images.setting(const DrawingRef('preview-1')), ['a bedroom']);
    final given = StageTheaterImages(_Library(), _StageSets(), settings: {
      const DrawingRef('forest'): const ['a kitchen'],
    });
    expect(await given.setting(const DrawingRef('forest')), ['a kitchen']);
  });
}
