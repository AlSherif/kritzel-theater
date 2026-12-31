// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/lighting/domain/sky_patch.dart';

/// A drawing of [width] × [height] pixels in the colour [sky], with [paint] over it.
Uint8List drawing(int width, int height, (int, int, int) sky,
    [void Function(void Function(int x, int y, (int, int, int) c) set)?
        paint]) {
  final out = Uint8List(width * height * 4);
  void set(int x, int y, (int, int, int) c) {
    final i = (y * width + x) * 4;
    out[i] = c.$1;
    out[i + 1] = c.$2;
    out[i + 2] = c.$3;
    out[i + 3] = 255;
  }

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      set(x, y, sky);
    }
  }
  paint?.call(set);
  return out;
}

void main() {
  const sky = (120, 170, 230), sun = (250, 210, 40);

  (int, int, int) cell(Uint8List patch, int i, int j) {
    final o = (j * skyPatchGrid + i) * 4;
    return (patch[o], patch[o + 1], patch[o + 2]);
  }

  test('the sky around a painted sun continues across its box', () {
    final rgba = drawing(100, 80, sky, (set) {
      for (var y = 20; y < 40; y++) {
        for (var x = 60; x < 80; x++) {
          set(x, y, sun);
        }
      }
    });
    final patch =
        skyPatch(rgba, 100, 80, left: 58, top: 18, right: 82, bottom: 42)!;
    expect(patch, hasLength(skyPatchGrid * skyPatchGrid * 4));
    for (var j = 0; j < skyPatchGrid; j++) {
      for (var i = 0; i < skyPatchGrid; i++) {
        expect(cell(patch, i, j), sky, reason: '$i, $j');
        expect(patch[(j * skyPatchGrid + i) * 4 + 3], 255);
      }
    }
  });

  test('a ray that leaves the box does not continue: the ring\'s median does',
      () {
    final rgba = drawing(100, 80, sky, (set) {
      // A ray crossing the ring on the left, at the box's middle rows.
      for (var y = 28; y < 32; y++) {
        for (var x = 40; x < 60; x++) {
          set(x, y, sun);
        }
      }
    });
    final patch =
        skyPatch(rgba, 100, 80, left: 58, top: 18, right: 82, bottom: 42)!;
    for (var j = 0; j < skyPatchGrid; j++) {
      expect(cell(patch, 0, j), sky, reason: 'row $j');
    }
  });

  test('a sky that changes from side to side keeps its change', () {
    final rgba = drawing(100, 80, sky, (set) {
      for (var y = 0; y < 80; y++) {
        for (var x = 0; x < 100; x++) {
          set(x, y, (100 + x ~/ 4, 170, 230));
        }
      }
    });
    final patch =
        skyPatch(rgba, 100, 80, left: 40, top: 20, right: 80, bottom: 60)!;
    final mid = skyPatchGrid ~/ 2;
    expect(cell(patch, 0, mid).$1,
        lessThan(cell(patch, skyPatchGrid - 1, mid).$1));
  });

  test('a box at the drawing\'s corner takes the sides that have room', () {
    final rgba = drawing(100, 80, sky, (set) {
      for (var y = 0; y < 20; y++) {
        for (var x = 80; x < 100; x++) {
          set(x, y, sun);
        }
      }
    });
    final patch =
        skyPatch(rgba, 100, 80, left: 78, top: 0, right: 100, bottom: 22)!;
    expect(cell(patch, skyPatchGrid - 1, 0), sky);
    expect(cell(patch, 0, skyPatchGrid - 1), sky);
  });

  test('no patch without room around the box, for an empty box or short pixels',
      () {
    final rgba = drawing(20, 20, sky);
    expect(
        skyPatch(rgba, 20, 20, left: 0, top: 0, right: 20, bottom: 20), isNull);
    expect(
        skyPatch(rgba, 20, 20, left: 5, top: 5, right: 6, bottom: 15), isNull);
    expect(
        skyPatch(Uint8List(8), 20, 20, left: 5, top: 5, right: 15, bottom: 15),
        isNull);
    // A box reaching past the drawing is clamped to it.
    expect(skyPatch(rgba, 20, 20, left: -5, top: 4, right: 12, bottom: 30),
        isNotNull);
  });
}
