// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    hide ParticleSource, ParticleSpec, WashBlend, WashMotion, WashRegion;

import 'image_draw_recorder.dart';
import 'package:kritzel_theater/features/theater/effects/domain/figure_light.dart'
    show FigureLightTuning, lightMapWeights;

/// A figure's light (plan lit-figures-and-shadows, T3): the light the rig gives a figure, the
/// light map's weights by arc, its passes, the lift from blue hour on, and the map baked from
/// a synthetic sprite (a solid box), read back pixel by pixel.

const _sunsetKey = KeyLight(colour: 0xFFFFB165, strength: 0.5, arc: 175);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group("the rig's light on a figure", () {
    test('a real key lights it from its side, at most fully', () {
      final light = figureLightOf(
          const LightRig(key: _sunsetKey, shadows: RigShadows.real))!;
      expect(light.side, 'right');
      expect(light.strength, closeTo(1, 1e-9));
      expect(light.colour, 0xFFFFB165);
      expect(light.arc, 175);
    });

    test('a morning key from the left; the high noon sun about half', () {
      final morning = figureLightOf(const LightRig(
          key: KeyLight(strength: 0.3, arc: 28), shadows: RigShadows.real))!;
      expect(morning.side, 'left');
      expect(morning.strength, closeTo(1, 1e-9));
      final noon = figureLightOf(const LightRig(
          key: KeyLight(strength: 0.16, arc: 90), shadows: RigShadows.real))!;
      expect(noon.side, 'above');
      expect(noon.strength, closeTo(0.16 / 0.3, 1e-9));
    });

    test('none in dull weather, below the horizon or without a key', () {
      expect(
          figureLightOf(
              const LightRig(key: _sunsetKey, shadows: RigShadows.none)),
          isNull,
          reason: 'cloudy');
      expect(
          figureLightOf(
              const LightRig(key: _sunsetKey, shadows: RigShadows.soft)),
          isNull,
          reason: "snow's soft light");
      expect(
          figureLightOf(LightRig(
              key: _sunsetKey.copyWith(arc: 200), shadows: RigShadows.real)),
          isNull,
          reason: 'set');
      expect(figureLightOf(LightRig.asDrawn), isNull);
    });
  });

  group("the light map's weights by arc", () {
    test('left, overhead and right', () {
      final left = lightMapWeights(0);
      expect(left.left, closeTo(1, 1e-9));
      expect(left.right, 0);
      expect(left.above, closeTo(0, 1e-9));
      final over = lightMapWeights(90);
      expect(over.left, closeTo(0, 1e-9));
      expect(over.right, closeTo(0, 1e-9));
      expect(over.above, closeTo(1, 1e-9));
      final right = lightMapWeights(180);
      expect(right.left, 0);
      expect(right.right, closeTo(1, 1e-9));
      final morning = lightMapWeights(28);
      expect(morning.left, closeTo(0.883, 0.001));
      expect(morning.above, closeTo(0.469, 0.001));
      expect(lightMapWeights(200).above, 0, reason: 'never below 0');
    });

    test('a mirrored sprite swaps left and right', () {
      final mirrored = lightMapWeights(28, mirrored: true);
      expect(mirrored.left, 0);
      expect(mirrored.right, closeTo(0.883, 0.001));
      expect(mirrored.above, closeTo(0.469, 0.001));
    });

    test('the lit passes weigh the tiles in the key colour', () {
      const light = FigureLight(arc: 0, colour: 0xFFFF8000, strength: 0.5);
      final passes = SpriteLightMap.litPasses(light);
      expect(passes, hasLength(1), reason: 'only the left tile adds');
      final (:tile, :colour) = passes.single;
      expect(tile, SpriteLightMap.left);
      // Premultiplied it is the key colour × 0.5: alpha 0.5, red 1, green 128/255.
      expect(colour.a, closeTo(0.5, 1e-6));
      expect(colour.r, closeTo(1, 1e-6));
      expect(colour.g, closeTo(128 / 255, 1e-6));
      expect(colour.b, 0);
      final mirrored = SpriteLightMap.litPasses(light, mirrored: true);
      expect(mirrored.single.tile, SpriteLightMap.right);
      final morning = SpriteLightMap.litPasses(
          const FigureLight(arc: 28, colour: 0xFFFFFFFF, strength: 1));
      expect([for (final p in morning) p.tile],
          [SpriteLightMap.left, SpriteLightMap.above]);
      expect(morning.first.colour.a, closeTo(0.883, 0.001));
      expect(morning.last.colour.a, closeTo(0.469, 0.001));
    });

    test('the far half: the lit side turned around, none overhead', () {
      const left = FigureLight(arc: 0, colour: 0xFFFFFFFF, strength: 1);
      final far = SpriteLightMap.farPass(left)!;
      final k = FigureLightTuning.farHalf;
      expect(far.tile, SpriteLightMap.left);
      expect(far.matrix.sublist(0, 15), everyElement(0));
      expect(far.matrix[15], closeTo(-k / FigureLightTuning.litHalf, 1e-9));
      expect(far.matrix[16], 0);
      expect(far.matrix[18], closeTo(k, 1e-9));
      final mirrored = SpriteLightMap.farPass(left, mirrored: true)!;
      expect(mirrored.tile, SpriteLightMap.right);
      expect(mirrored.matrix, far.matrix);
      expect(
          SpriteLightMap.farPass(
              const FigureLight(arc: 90, colour: 0xFFFFFFFF, strength: 1)),
          isNull);
    });

    test(
        'no image draw pairs a colour matrix with a blend mode '
        "(Impeller's fast path draws it source-over)", () {
      final art = RectangleComponent(
          size: Vector2(40, 80),
          anchor: Anchor.center,
          paint: ui.Paint()..color = const ui.Color(0xFF222222));
      final map =
          SpriteLightMap.bake(art, Vector2(40, 80), scale: 1, halves: true);
      addTearDown(map.dispose);
      for (final arc in [0.0, 28.0, 90.0, 150.0, 180.0]) {
        for (final mirrored in [false, true]) {
          final canvas = ImageDrawRecorder();
          map.draw(canvas, const ui.Rect.fromLTWH(0, 0, 40, 80),
              FigureLight(arc: arc, colour: 0xFFFFC080, strength: 1),
              mirrored: mirrored);
          expect(canvas.paints, isNotEmpty);
          expect(canvas.matrixWithBlend, isEmpty,
              reason: 'arc $arc, mirrored $mirrored');
        }
      }
    });
  });

  test('figures lift by 8 % from blue hour on, easing in', () {
    expect(nightLiftOf(0), 1);
    expect(nightLiftOf(0.3), 1, reason: 'sunset and brighter');
    expect(nightLiftOf(0.45), inExclusiveRange(1, 1.08));
    expect(nightLiftOf(0.517), closeTo(1.08, 1e-9), reason: 'blue hour');
    expect(nightLiftOf(0.95), closeTo(1.08, 1e-9));
  });

  group('the baked map of a solid box', () {
    // A box of 100 × 200 stage units without a sprite: baked at its own size, one pixel per
    // stage unit, so the 5-unit edge is 5 pixels wide.
    final art = RectangleComponent(
        size: Vector2(100, 200),
        anchor: Anchor.center,
        paint: ui.Paint()..color = const ui.Color(0xFF222222));
    final size = Vector2(100, 200);

    Future<({ByteData data, int width, int height})> read(
        SpriteLightMap map) async {
      final data = (await map.image.toByteData())!;
      return (data: data, width: map.image.width, height: map.image.height);
    }

    // The weights at x, y of each tile (as the old map's channels: r the left tile, g the
    // right, b the top), the alpha from the left tile; a tile's grey is the same in all three.
    ({int r, int g, int b, int a}) at(
        ({ByteData data, int width, int height}) m, int x, int y) {
      final tileWidth = (m.width - 2 * SpriteLightMap.gap) ~/ 3;
      int px(int tile, int channel) => m.data.getUint8(
          (y * m.width + tile * (tileWidth + SpriteLightMap.gap) + x) * 4 +
              channel);
      for (final tile in [0, 1, 2]) {
        expect(px(tile, 0), px(tile, 1), reason: 'grey');
        expect(px(tile, 0), px(tile, 2), reason: 'grey');
      }
      return (
        r: px(SpriteLightMap.left, 0),
        g: px(SpriteLightMap.right, 0),
        b: px(SpriteLightMap.above, 0),
        a: px(SpriteLightMap.left, 3),
      );
    }

    test('with the halves: the edges, the ramps, the alpha', () async {
      final before = SpriteLightMap.baked;
      final map = SpriteLightMap.bake(art, size, scale: 1, halves: true);
      addTearDown(map.dispose);
      expect(SpriteLightMap.baked, before + 1);
      final m = await read(map);
      expect(map.tileWidth, 100);
      expect(m.width, 3 * 100 + 2 * SpriteLightMap.gap);
      expect(m.height, 200);
      // The gap between two tiles stays empty.
      expect(m.data.getUint8((100 * m.width + 100) * 4 + 3), 0);
      const edge = FigureLightTuning.edge, half = FigureLightTuning.litHalf;
      int byte(double v) => (v * 255).round();
      // The left edge: R is the edge plus the full ramp; G only its ramp's start.
      final leftEdge = at(m, 1, 100);
      expect(leftEdge.a, 255);
      expect(leftEdge.r, closeTo(byte(edge + half), 4));
      expect(leftEdge.g, closeTo(byte(0), 3));
      // The middle: half of each side's ramp, no edge; B its own ramp's middle.
      final middle = at(m, 50, 100);
      expect(middle.r, closeTo(byte(half / 2), 3));
      expect(middle.g, closeTo(byte(half / 2), 3));
      expect(middle.b, closeTo(byte(half / 2), 3));
      // The right edge mirrors the left; the top edge is B's.
      final rightEdge = at(m, 98, 100);
      expect(rightEdge.g, closeTo(byte(edge + half), 4));
      expect(rightEdge.r, closeTo(byte(0), 3));
      final topEdge = at(m, 50, 1);
      expect(topEdge.b, closeTo(byte(edge + half), 4));
      // Past the edge's width no edge.
      expect(at(m, 8, 100).r, closeTo(byte(half * (1 - 8.5 / 100)), 4));
    });

    test('edge only (lean): no ramps, a quarter of the size', () async {
      final map = SpriteLightMap.bake(art, size, scale: 0.5, halves: false);
      addTearDown(map.dispose);
      final m = await read(map);
      expect(map.tileWidth, 50);
      expect(map.halves, isFalse);
      expect(at(m, 1, 50).r, greaterThan(100), reason: 'the edge');
      expect(at(m, 25, 50).r, lessThan(3), reason: 'no ramp');
      expect(at(m, 25, 50).a, 255);
    });

    test('the lit pass adds the key on the lit side only', () async {
      final map = SpriteLightMap.bake(art, size, scale: 1, halves: true);
      addTearDown(map.dispose);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)
        ..drawRect(const ui.Rect.fromLTWH(0, 0, 100, 200),
            ui.Paint()..color = const ui.Color(0xFF404040));
      map.draw(canvas, const ui.Rect.fromLTWH(0, 0, 100, 200),
          const FigureLight(arc: 0, colour: 0xFFFFFFFF, strength: 1));
      final image = await recorder.endRecording().toImage(100, 200);
      final data = (await image.toByteData())!;
      int red(int x, int y) => data.getUint8((y * 100 + x) * 4);
      // Grey 0x40 plus the left edge and ramp (0.57 of white) on the left ...
      expect(red(1, 100), closeTo(0x40 + 145, 6));
      // ... darkened toward the right by the far half (up to 22 %) ...
      expect(red(97, 120), lessThan(0x40));
      expect(red(97, 120), greaterThan(0x40 * 0.74));
      // ... and the left edge itself not darkened.
      expect(red(1, 100), greaterThan(0x40));
    });
  });
}
