// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show ContourGlow;

/// A figure's contour glow (plan light-sources-and-shapes, pitch black): baked once from the
/// mask, a band strongest just outside the contour, drawn along the figure's own axes so a
/// turned figure keeps it on its contour (code review).
void main() {
  // A tall bar of 40 × 160 stage units.
  ContourGlow bar() => ContourGlow.bake(const ui.Size(40, 160), (canvas) {
        canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 40, 160),
            ui.Paint()..color = const ui.Color(0xFFFFFFFF));
      }, sigma: 8, scale: 1);

  /// The red channel (0..255) at [x], [y] of what [draw] paints on a black 300 × 300 canvas.
  Future<int Function(int x, int y)> painted(
      void Function(ui.Canvas canvas) draw) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..drawRect(const ui.Rect.fromLTWH(0, 0, 300, 300),
          ui.Paint()..color = const ui.Color(0xFF000000));
    draw(canvas);
    final image = await recorder.endRecording().toImage(300, 300);
    final bytes = (await image.toByteData())!;
    image.dispose();
    return (x, y) => bytes.getUint8((y * 300 + x) * 4);
  }

  test('the band lies just outside the contour, faint on the figure', () async {
    final glow = bar();
    // Upright at (130, 70): x 130..170, y 70..230.
    final red = await painted((canvas) => glow.draw(canvas,
        origin: const ui.Offset(130, 70),
        xAxis: const ui.Offset(40, 0),
        yAxis: const ui.Offset(0, 160),
        colour: 0xFFFFFFFF,
        strength: 0.5));
    final edge = red(126, 150), inside = red(150, 150), far = red(60, 150);
    expect(edge, greaterThan(inside));
    expect(edge, greaterThan(far));
    expect(far, lessThan(8));
    glow.dispose();
    expect(glow.disposed, isTrue);
    glow.dispose(); // a second call does nothing
  });

  test('a figure turned by 90 degrees keeps its glow along its own contour',
      () async {
    final glow = bar();
    // Turned clockwise: its top edge runs down, its left edge to the left; it lies over
    // x 70..230, y 130..170.
    final red = await painted((canvas) => glow.draw(canvas,
        origin: const ui.Offset(230, 130),
        xAxis: const ui.Offset(0, 40),
        yAxis: const ui.Offset(-160, 0),
        colour: 0xFFFFFFFF,
        strength: 0.5));
    // Along the turned bar's long edge (just above y 130) the band; where the upright bar's
    // long edge would lie (x 126, y 100, above the turned bar) nothing.
    expect(red(150, 126), greaterThan(40));
    expect(red(126, 100), lessThan(8));
    glow.dispose();
  });
}
