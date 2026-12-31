// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/directed_light.dart';

/// A window's beam leaves the window across the pane, with no bright spot at its source (owner,
/// 2026-12-31: "full window width without the dot"); every other beam keeps its cone and spot.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Straight down from (400, 100) onto a box around (400, 700): 700 long.
  DirectedLight beam({double? originWidth}) => DirectedLight(
        origin: const ui.Offset(400, 100),
        target: ui.Rect.fromCenter(
            center: const ui.Offset(400, 700), width: 200, height: 200),
        colour: 0xFFFFFFFF,
        spreadDeg: 18,
        reduceMotion: true,
        originWidth: originWidth,
      )..level = 1;

  Future<ByteData> paint(DirectedLight light) async {
    final recorder = ui.PictureRecorder();
    light.render(ui.Canvas(recorder));
    final image = await recorder.endRecording().toImage(800, 900);
    final data = (await image.toByteData())!;
    image.dispose();
    return data;
  }

  int alphaAt(ByteData data, int x, int y) =>
      data.getUint8((y * 800 + x) * 4 + 3);

  test('a beam without an origin width starts at a point with a bright spot',
      () async {
    final light = beam();
    expect(light.originWidth, isNull);
    final data = await paint(light);
    expect(alphaAt(data, 400, 100), greaterThan(100), reason: 'the spot');
    // A fifth of the way down the cone is about 22 wide to each side: 80 beside it is dark.
    expect(alphaAt(data, 480, 240), lessThan(10));
    expect(alphaAt(data, 400, 240), greaterThan(60), reason: 'the cone');
  });

  test(
      'a beam with an origin width leaves across it, without the spot, no '
      'brighter than the cone', () async {
    final point = await paint(beam());
    final data = await paint(beam(originWidth: 200));
    expect(alphaAt(data, 400, 100), lessThan(40), reason: 'no spot');
    expect(alphaAt(data, 480, 240), greaterThan(30), reason: 'as wide as 200');
    expect(alphaAt(data, 320, 240), greaterThan(30));
    // Nowhere down the middle brighter than the cone at the same distance.
    for (final y in [150, 240, 400, 600]) {
      expect(
          alphaAt(data, 400, y), lessThanOrEqualTo(alphaAt(point, 400, y) + 2),
          reason: 'y $y');
    }
  });
}
