// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart' show SkyKind;
import 'package:kritzel_theater/features/stories/stories_model.dart';
import 'package:kritzel_theater/features/theater/theater_stage.dart';
import 'package:kritzel_web_stage/src/bundle.dart';
import 'package:kritzel_web_stage/src/stage_pack.dart';

import 'fake_page.dart';

void main() {
  final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
  final jpeg = Uint8List.fromList([0xFF, 0xD8, 9, 9]);
  final pack = StagePack(
    name: 'p',
    figures: {
      'lib-0': FigureImage(png,
          orientation: const SpriteOrientation(SpriteView.top, 90),
          mouth: const SpriteBox(0.4, 0.2, 0.6, 0.3),
          light: LightWords('moon', glow: const ['optional', 'warm']),
          sky: SkyKind.cloud),
    },
    aliases: {'drawing/0': 'lib-0'},
    drawings: {
      'flat-1': PackedDrawing(
        image: jpeg,
        palette: const [0xFF112233, 0xFF445566],
        lights: [
          PlateLight(const SpriteBox(0.1, 0.1, 0.2, 0.2), LightWords('sun')),
          LayerLight(const FigureRef('lib-0'), LightWords('lamp'),
              x: 0.3, y: 0.7, scale: 1.2, facing: Facing.left),
        ],
        clouds: [
          const PlateCloud(SpriteBox(0.5, 0.0, 0.9, 0.2)),
          const LayerCloud(FigureRef('lib-0'), x: 0.6, y: 0.2),
        ],
        picture: const SpriteBox(0.05, 0.05, 0.95, 0.95),
        setting: const ['kitchen'],
      ),
    },
  );

  test('the pictures port answers what the host\'s answered, read from a pack',
      () async {
    final page = FakePage({
      'bundle/index.json': indexOf([('s-a', 'input', 'A', 'T', 'en')]),
      'bundle/packs/p.json': pack.toJson(),
      'bundle/stories/s-a.json': paperStory('s-a', 'T'),
    });
    final bundle = FetchedBundle(page.fetch);
    final entry = (await bundle.index()).stories.single;
    final images = await bundle.images(entry);
    // Through its story reference and its key alike.
    for (final ref in ['drawing/0', 'lib-0']) {
      final figure = (await images.figure(FigureRef(ref)))!;
      expect(figure.bytes, png);
      expect(figure.orientation, const SpriteOrientation(SpriteView.top, 90));
      expect(figure.mouth!.left, 0.4);
      expect(
          figure.light, LightWords('moon', glow: const ['optional', 'warm']));
      expect(figure.sky, SkyKind.cloud);
    }
    const flat = DrawingRef('flat-1');
    expect(await images.drawing(flat), jpeg);
    expect(await images.palette(flat), [0xFF112233, 0xFF445566]);
    final lights = await images.lights(flat);
    expect(lights.first, isA<PlateLight>());
    final layer = lights.last as LayerLight;
    expect((layer.figure, layer.x, layer.y, layer.scale, layer.facing),
        (const FigureRef('lib-0'), 0.3, 0.7, 1.2, Facing.left));
    final clouds = await images.clouds(flat);
    expect(clouds.first, isA<PlateCloud>());
    expect((clouds.last as LayerCloud).figure, const FigureRef('lib-0'));
    expect((await images.picture(flat))!.right, 0.95);
    expect(await images.setting(flat), ['kitchen']);
    // Unknown references read as missing, as the app's port does.
    expect(await images.figure(const FigureRef('nope')), isNull);
    expect(await images.drawing(const DrawingRef('nope')), isNull);
    expect(await images.lights(const DrawingRef('nope')), isEmpty);
    // A pack is fetched once for all the stories that use it.
    await bundle.images(entry);
    expect(page.fetched.where((p) => p.endsWith('p.json')), hasLength(1));
    // The story reads and passes the script rules.
    final story = await bundle.story(entry);
    expect(playableScript(story).script, isNotNull);
  });

  test('a pack whose fetch failed is fetched again at the next Play', () async {
    final page = FakePage({
      'bundle/index.json': indexOf([('s-a', 'input', 'A', 'T', 'en')]),
      'bundle/stories/s-a.json': paperStory('s-a', 'T'),
    });
    final bundle = FetchedBundle(page.fetch);
    final entry = (await bundle.index()).stories.single;
    await expectLater(bundle.images(entry), throwsA(isA<StateError>()));
    page.files['bundle/packs/p.json'] = pack.toJson();
    final images = await bundle.images(entry);
    expect((await images.figure(const FigureRef('drawing/0')))!.bytes, png);
  });

  test('a file of another format or version is refused', () {
    expect(() => StagePack.fromJson({'format': 'x'}),
        throwsA(isA<StagePackException>()));
    expect(
        () => StagePack.fromJson(
            {'format': stagePackFormat, 'version': stagePackVersion + 1}),
        throwsA(isA<StagePackException>()));
  });
}
