// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    hide ParticleSource, ParticleSpec, WashBlend, WashMotion, WashRegion;

import 'image_draw_recorder.dart';

/// A key's shadow in the ambient's colour (plan lit-figures-and-shadows, T2): drawn with the
/// fixed-function modulate blend (through a blend filter, never a colour matrix), it multiplies what lies under it by `1 − alpha·(1 − tint)`
/// inside the silhouette and leaves the rest alone; black shadows stay as they were.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<List<int>> drawOnGrey({int? tint, required double alpha}) async {
    final silhouette = ShadowSilhouette.ofPath(
        ui.Path()..addRect(const ui.Rect.fromLTWH(0, 0, 100, 100)),
        const ui.Size(100, 100),
        blurShare: 0);
    addTearDown(silhouette.dispose);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..drawRect(const ui.Rect.fromLTWH(0, 0, 200, 100),
          ui.Paint()..color = const ui.Color(0xFFC08040));
    // The silhouette's box onto the left half.
    silhouette.draw(canvas,
        a: 100, b: 0, c: 0, d: 0, e: 100, f: 0, alpha: alpha, tint: tint);
    final image = await recorder.endRecording().toImage(200, 100);
    final data = (await image.toByteData())!;
    int at(int x, int y, int channel) =>
        data.getUint8((y * 200 + x) * 4 + channel);
    return [
      for (final c in [0, 1, 2, 3]) at(50, 50, c),
      for (final c in [0, 1, 2, 3]) at(150, 50, c),
    ];
  }

  test('a tinted shadow multiplies the ground by 1 − alpha·(1 − tint)',
      () async {
    const tint = 0xFF4080FF; // blue keeps most
    final px = await drawOnGrey(tint: tint, alpha: 0.8);
    double expected(int ground, int t) => ground * (1 - 0.8 * (1 - t / 255));
    expect(px[0], closeTo(expected(0xC0, 0x40), 3), reason: 'red');
    expect(px[1], closeTo(expected(0x80, 0x80), 3), reason: 'green');
    expect(px[2], closeTo(expected(0x40, 0xFF), 3), reason: 'blue');
    expect(px[3], 255, reason: 'stays opaque');
    // Beside the silhouette nothing changes.
    expect(px.sublist(4), [0xC0, 0x80, 0x40, 255]);
  });

  test('a black shadow darkens by its alpha', () async {
    final px = await drawOnGrey(alpha: 0.5);
    expect(px[0], closeTo(0xC0 * 0.5, 3));
    expect(px[2], closeTo(0x40 * 0.5, 3));
    expect(px.sublist(4), [0xC0, 0x80, 0x40, 255]);
  });

  test('the tint colour is what a full silhouette keeps of each channel', () {
    final u = ShadowSilhouette.tintColour(0xFF4080FF, 0.8);
    expect(u.a, 1);
    expect(u.r, closeTo(1 - 0.8 * (1 - 0x40 / 255), 1e-6));
    expect(u.g, closeTo(1 - 0.8 * (1 - 0x80 / 255), 1e-6));
    expect(u.b, closeTo(1, 1e-6));
    final black = ShadowSilhouette.tintColour(0xFF000000, 1);
    expect([black.r, black.g, black.b], [0, 0, 0]);
  });

  test(
      'no draw pairs a colour matrix with a blend mode '
      "(Impeller's fast path draws it source-over)", () {
    final silhouette = ShadowSilhouette.ofPath(
        ui.Path()..addRect(const ui.Rect.fromLTWH(0, 0, 100, 100)),
        const ui.Size(100, 100));
    addTearDown(silhouette.dispose);
    for (final tint in [null, 0xFF4080FF]) {
      final canvas = ImageDrawRecorder();
      silhouette.draw(canvas,
          a: 100, b: 0, c: 0, d: 0, e: 100, f: 0, alpha: 0.6, tint: tint);
      expect(canvas.paints, hasLength(1));
      expect(canvas.matrixWithBlend, isEmpty, reason: 'tint $tint');
    }
  });
}
