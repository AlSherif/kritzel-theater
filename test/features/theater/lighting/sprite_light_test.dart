// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show ContourGlow, FigureLight, FigureLightDetail, SpriteLightMap;
import 'package:kritzel_theater/features/theater/lighting/lighting.dart';

/// A figure's light as the part `lighting` owns it (plan figure-light-owned-by-lighting, T2):
/// the light map baked once per level and released with the figure, the night lift on the art
/// and its overlays, the visibility clamped, the contour glow baked per scale, and an art with
/// children drawn whole.

const _ink = ui.Color(0xFF333333);
const _key = FigureLight(arc: 0, colour: 0xFFFFE0B0, strength: 1);

RectangleComponent _box(double w, double h) => RectangleComponent(
    size: Vector2(w, h),
    anchor: Anchor.center,
    paint: ui.Paint()..color = _ink);

void _render(Component component) {
  final recorder = ui.PictureRecorder();
  component.render(ui.Canvas(recorder));
  recorder.endRecording().dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the light map is baked once per level, released by a new level', () {
    final art = _box(80, 160);
    final light =
        SpriteLight(SpriteArt(art, Vector2(80, 160)), mirror: () => 1);
    expect(light.mapped, isFalse);
    _render(light.over);
    expect(light.mapped, isFalse, reason: 'no key, no map');
    light.key = _key;
    final before = SpriteLightMap.baked;
    _render(light.over);
    _render(light.over);
    expect(light.mapped, isTrue);
    expect(SpriteLightMap.baked, before + 1, reason: 'not per frame');
    light.detail = FigureLightDetail.edgeAndHalves;
    expect(light.mapped, isTrue, reason: 'the same level keeps it');
    light.detail = FigureLightDetail.edgeOnly;
    expect(light.mapped, isFalse, reason: 'a new level releases it');
    _render(light.over);
    expect(SpriteLightMap.baked, before + 2);
    light.detail = FigureLightDetail.none;
    _render(light.over);
    expect(light.mapped, isFalse, reason: 'no map at none');
  });

  testWithFlameGame('the bakes go with the figure and come back with it',
      (game) async {
    final art = _box(80, 160);
    final light = SpriteLight(SpriteArt(art, Vector2(80, 160)), mirror: () => 1)
      ..key = _key;
    final figure = PositionComponent(children: [light.behind, art, light.over]);
    await game.add(figure);
    await game.ready();
    _render(light.over);
    light.contour(sigma: 8, scale: ContourGlow.fullScale);
    expect(light.mapped, isTrue);
    expect(light.contourBake, isNotNull);
    final glow = light.contourBake!;
    figure.removeFromParent();
    await game.ready();
    expect(light.mapped, isFalse);
    expect(light.contourBake, isNull);
    expect(glow.disposed, isTrue);
    await game.add(figure);
    await game.ready();
    final before = SpriteLightMap.baked;
    _render(light.over);
    expect(light.mapped, isTrue, reason: 'baked again at its first lit draw');
    expect(SpriteLightMap.baked, before + 1);
  });

  test('the night lift scales the art and its overlays, dropped at 1', () {
    final art = _box(80, 160), mouth = _box(20, 10);
    final light = SpriteLight(
        SpriteArt(art, Vector2(80, 160), overlays: [mouth]),
        mirror: () => 1);
    light.nightLift = 1.08;
    expect(art.paint.colorFilter, isNotNull);
    expect(mouth.paint.colorFilter, art.paint.colorFilter);
    final filter = art.paint.colorFilter;
    light.nightLift = 1.0805;
    expect(light.nightLift, 1.08, reason: 'a step under 0.001 is skipped');
    expect(art.paint.colorFilter, same(filter));
    // Easing back by steps smaller than the skip still ends without a filter.
    light
      ..nightLift = 1.0008
      ..nightLift = 1;
    expect(light.nightLift, 1);
    expect(art.paint.colorFilter, isNull);
    expect(mouth.paint.colorFilter, isNull);
  });

  test('the visibility is clamped to 0..1', () {
    final light =
        SpriteLight(SpriteArt(_box(10, 10), Vector2(10, 10)), mirror: () => 1);
    expect(light.visibility, 1);
    light.visibility = 1.4;
    expect(light.visibility, 1);
    light.visibility = -0.2;
    expect(light.visibility, 0);
    light.visibility = 0.35;
    expect(light.visibility, 0.35);
  });

  test('the contour glow is baked once per scale', () {
    final light = SpriteLight(SpriteArt(_box(40, 160), Vector2(40, 160)),
        mirror: () => 1);
    final before = ContourGlow.baked;
    final full = light.contour(sigma: 8, scale: ContourGlow.fullScale);
    expect(light.contour(sigma: 8, scale: ContourGlow.fullScale), same(full));
    expect(ContourGlow.baked, before + 1);
    final lean = light.contour(sigma: 8, scale: ContourGlow.leanScale);
    expect(lean, isNot(same(full)));
    expect(full.disposed, isTrue, reason: 'the old scale is released');
    expect(ContourGlow.baked, before + 2);
  });

  testWithFlameGame('an art with children is painted whole', (game) async {
    // A body of 40 × 40 with an arm of 10 × 10 as its child, at its top right.
    final body = PositionComponent(size: Vector2(40, 40), anchor: Anchor.center)
      ..add(RectangleComponent(
          position: Vector2(30, 0),
          size: Vector2(10, 10),
          paint: ui.Paint()..color = const ui.Color(0xFFFF0000)));
    await game.add(body);
    await game.ready();
    final recorder = ui.PictureRecorder();
    SpriteArt(body, Vector2(40, 40)).paint(ui.Canvas(recorder));
    final image = await recorder.endRecording().toImage(40, 40);
    final bytes = (await image.toByteData())!;
    image.dispose();
    int red(int x, int y) => bytes.getUint8((y * 40 + x) * 4);
    expect(red(35, 5), 255, reason: 'the child, in the art\'s own box');
    expect(red(5, 35), 0);
  });

  test('the glow behind the art fades in and out', () {
    final light =
        SpriteLight(SpriteArt(_box(40, 40), Vector2(40, 40)), mirror: () => 1);
    expect(light.behind.priority, -2, reason: 'under the art');
    expect(light.glowLayer.level, 0);
    light.glow = (source: null, magic: null);
    light.behind.update(0.4);
    expect(light.glowLayer.level, closeTo(0.5, 1e-9));
    light.glow = null;
    light.behind.update(0.4);
    expect(light.glowLayer.level, closeTo(0, 1e-9));
    expect(light.glow, isNull);
  });
}
