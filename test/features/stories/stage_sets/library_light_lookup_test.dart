// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart'
    show DescriptionSource, FigureDescription, NormRect;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/library_light_lookup.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

class _Catalog implements FigureCatalog {
  /// The plate each `lights` call asked for (review "Lights & stage" H4).
  final List<FigureId?> lightPlates = [];

  @override
  Future<Figure?> figure(FigureId id) async => switch (id.value) {
        // A plate of a 2000 × 1000 drawing (wider than 16:9: letterboxed top and bottom).
        'plate' => Figure(
            id: id,
            drawing: const DrawingId('d'),
            defaultRole: DefaultRole.fixed,
            box: PixelBox(x: 0, y: 0, width: 2000, height: 1000),
            createdAt: DateTime.utc(2026)),
        // A stage set's plate that kept the cut-out cloud.
        'chosen' => Figure(
            id: id,
            drawing: const DrawingId('d'),
            defaultRole: DefaultRole.fixed,
            box: PixelBox(x: 0, y: 0, width: 2000, height: 1000),
            plate: ChosenRemoved(const []),
            createdAt: DateTime.utc(2026)),
        _ => null,
      };

  @override
  Future<List<DrawingCloud>> clouds(DrawingId id, {FigureId? plate}) async =>
      plate?.value == 'chosen'
          ? [DrawingCloud(box: NormRect(0.5, 0, 1, 0.25), finding: 2)]
          : const [];

  @override
  Future<Drawing?> drawing(DrawingId id) async => id.value == 'd'
      ? Drawing(
          id: id, createdAt: DateTime.utc(2026), widthPx: 2000, heightPx: 1000)
      : null;

  @override
  Future<List<DrawingLight>> lights(DrawingId id, {FigureId? plate}) async {
    lightPlates.add(plate);
    return [
      DrawingLight(
          box: NormRect(0, 0, 0.5, 0.5),
          light: LightTags('lamp', glow: const ['optional']),
          finding: 0),
    ];
  }

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async =>
      switch (id.value) {
        'sun' => FigureMetadata(
            description: FigureDescription(
                tags: TagSet({
                  TagCategory.lightsource: ['sun'],
                  TagCategory.glow: ['golden'],
                  TagCategory.kind: ['sky'],
                }),
                source: DescriptionSource.ai)),
        'cloud' => FigureMetadata(
            description: FigureDescription(
                tags: TagSet({
                  TagCategory.kind: ['nature', 'Storm Cloud'],
                }),
                source: DescriptionSource.family)),
        'tree' => FigureMetadata(
            description: FigureDescription(
                tags: TagSet({
                  TagCategory.kind: ['tree']
                }),
                source: DescriptionSource.ai)),
        _ => null,
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final catalog = _Catalog();
  final lookup = LibraryLightLookup(catalog);

  test('a figure\'s light words come from its description\'s tags', () async {
    final sun = await lookup.figureLight(const FigureRef('sun'));
    expect(sun!.kind, 'sun');
    expect(sun.glow, ['golden']);
    expect(await lookup.figureLight(const FigureRef('tree')), isNull);
    expect(await lookup.figureLight(const FigureRef('gone')), isNull);
  });

  test('a plate\'s lights are mapped into the screen as the flat lays it',
      () async {
    final [lamp] = await lookup.plateLights(const FigureRef('plate'));
    // 2:1 contained in 16:9: full width, height 0.888…, centred.
    const h = (16 / 9) / 2;
    const top = (1 - h) / 2;
    expect(lamp.left, closeTo(0, 1e-9));
    expect(lamp.right, closeTo(0.5, 1e-9));
    expect(lamp.top, closeTo(top, 1e-9));
    expect(lamp.bottom, closeTo(top + h / 2, 1e-9));
    expect(lamp.light.kind, 'lamp');
    expect(lamp.light.glow, ['optional']);
    // It asked for this plate's lights, not the drawing's automatic plate (review H4).
    expect(catalog.lightPlates, [const FigureId('plate')]);
    expect(await lookup.plateLights(const FigureRef('gone')), isEmpty);
  });

  test('a figure\'s sky kind comes from its kind words (plan drawn-clouds)',
      () async {
    expect(await lookup.figureSky(const FigureRef('cloud')), SkyKind.cloud);
    expect(await lookup.figureSky(const FigureRef('tree')), isNull);
    expect(await lookup.figureSky(const FigureRef('gone')), isNull);
  });

  test('the clouds of the plate itself are mapped into the screen', () async {
    final [cloud] = await lookup.plateClouds(const FigureRef('chosen'));
    const h = (16 / 9) / 2;
    const top = (1 - h) / 2;
    expect(cloud.left, closeTo(0.5, 1e-9));
    expect(cloud.right, closeTo(1, 1e-9));
    expect(cloud.top, closeTo(top, 1e-9));
    expect(cloud.bottom, closeTo(top + h / 4, 1e-9));
    expect(await lookup.plateClouds(const FigureRef('plate')), isEmpty);
    expect(await lookup.plateClouds(const FigureRef('gone')), isEmpty);
  });
}
