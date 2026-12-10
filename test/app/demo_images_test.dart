// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/demo/demo_art.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:kritzel_theater/app/demo/sample_show.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

/// The decoded [png] and its raw RGBA pixels.
Future<(ui.Image, ByteData)> decode(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return (image, pixels!);
}

/// The alpha of pixel ([x], [y]) in [pixels] of an image [width] wide.
int alphaAt(ByteData pixels, int width, int x, int y) =>
    pixels.getUint8((y * width + x) * 4 + 3);

/// Every figure and drawing [script] refers to: cast, backdrop items (travel tiles included)
/// and image backdrops.
(Set<FigureRef>, Set<DrawingRef>) refsOf(StoryScript script) {
  final backdrops = [
    for (final scene in script.scenes) ...[
      scene.backdrop,
      if (scene.travel case final travel?) travel.tile,
    ],
  ];
  return (
    {
      for (final member in script.cast) member.figure,
      for (final backdrop in backdrops)
        if (backdrop is CanvasBackdrop)
          for (final item in backdrop.items) item.figure,
    },
    {
      for (final backdrop in backdrops)
        if (backdrop is ImageBackdrop) backdrop.drawing,
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const images = DemoImages();

  for (final language in ['de', 'en']) {
    test('every figure and drawing of sampleShow($language) has an image',
        () async {
      final (figures, drawings) = refsOf(sampleShow(language));
      expect(figures.map((f) => f.id),
          containsAll(['demo-fox', 'demo-hedgehog', 'demo-owl', 'demo-tree']));
      expect(drawings, contains(const DrawingRef('demo-meadow')));
      for (final figure in figures) {
        final sprite = await images.figure(figure);
        expect(sprite, isNotNull, reason: figure.id);
        // Every demo figure is drawn from the side, looking right.
        expect(sprite!.orientation, SpriteOrientation.sideRight);
        final (image, _) = await decode(sprite.bytes);
        expect(image.height, DemoImages.figureHeight, reason: figure.id);
        image.dispose();
      }
      for (final drawing in drawings) {
        final png = await images.drawing(drawing);
        expect(png, isNotNull, reason: drawing.id);
        (await decode(png!)).$1.dispose();
      }
    });
  }

  for (final id in [
    'demo-fox',
    'demo-hedgehog',
    'demo-owl',
    'demo-tree',
    'demo-oak'
  ]) {
    test('$id has a transparent border and an opaque centre', () async {
      final (image, pixels) =
          await decode((await images.figure(FigureRef(id)))!.bytes);
      final w = image.width;
      final h = image.height;
      // The whole outermost pixel ring is empty: nothing of the figure is cut off at an edge.
      for (var x = 0; x < w; x++) {
        for (final y in [0, h - 1]) {
          if (alphaAt(pixels, w, x, y) != 0) fail('$id ink at ($x, $y)');
        }
      }
      for (var y = 0; y < h; y++) {
        for (final x in [0, w - 1]) {
          if (alphaAt(pixels, w, x, y) != 0) fail('$id ink at ($x, $y)');
        }
      }
      for (var dy = -10; dy <= 10; dy += 5) {
        for (var dx = -10; dx <= 10; dx += 5) {
          expect(alphaAt(pixels, w, w ~/ 2 + dx, h ~/ 2 + dy), 255,
              reason: '$id centre (${w ~/ 2 + dx}, ${h ~/ 2 + dy})');
        }
      }
      image.dispose();
    });
  }

  test('the meadow is 1600 × 900 and opaque', () async {
    final png = await images.drawing(const DrawingRef('demo-meadow'));
    final (image, pixels) = await decode(png!);
    expect((image.width, image.height), (1600, 900));
    for (var i = 3; i < pixels.lengthInBytes; i += 4) {
      if (pixels.getUint8(i) != 255) fail('transparent pixel ${i ~/ 4}');
    }
    image.dispose();
  });

  test('the same seed renders byte-identical images, another seed differs',
      () async {
    const size = ui.Size(260, 200);
    final first = await renderPng(paintFox, size, seed: 3);
    final second = await renderPng(paintFox, size, seed: 3);
    final other = await renderPng(paintFox, size, seed: 4);
    expect(second, first);
    expect(other, isNot(first));
  });

  test('repeated requests return the cached bytes', () async {
    final a = await images.figure(const FigureRef('demo-owl'));
    final b = await const DemoImages().figure(const FigureRef('demo-owl'));
    expect(identical(a!.bytes, b!.bytes), isTrue);
  });

  test('an unknown ref gives null', () async {
    expect(await images.figure(const FigureRef('nope')), isNull);
    expect(await images.drawing(const DrawingRef('nope')), isNull);
    // A figure id is not a drawing id and the other way round.
    expect(await images.drawing(const DrawingRef('demo-fox')), isNull);
    expect(await images.figure(const FigureRef('demo-meadow')), isNull);
  });
}
