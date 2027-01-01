// SPDX-License-Identifier: AGPL-3.0-or-later

// Where the light of a drawn window lands in a room, and how strongly its shaft shows (owner,
// 2026-12-31). One rule for the shafts a story asks for and the ones a room's windows give by
// themselves. Stage units (1600 × 900). Pure Dart.

import 'dart:math' as math;

const _w = 1600.0, _h = 900.0;

/// The widest a shaft of light leaves a window (stage units): about its patch's width on the
/// floor (a window's patch reaches 0.22 of the stage's height to each side), so a very wide
/// window's shaft stays a shaft and lands on its patch.
const double maxWindowShaftWidth = _h * 0.45;

/// The floor a window's shaft lands on: the centre ([x], [y]) and the size of that area, and how
/// wide the shaft leaves the window ([from]).
typedef WindowShaftLanding = ({
  double x,
  double y,
  double width,
  double height,
  double from,
});

/// Where a shaft of light from a window [width] wide whose middle stands at [x] lands: into the
/// stage, away from the nearer side, down to the floor beside it. It leaves the window as wide
/// as the window is, at most [maxWindowShaftWidth] (owner, 2026-12-31: "full window width
/// without the dot").
WindowShaftLanding windowShaftLanding(
    {required double x, required double width}) {
  final side = x < _w / 2 ? 1.0 : -1.0;
  return (
    x: (x + side * _h * 0.1).clamp(0.0, _w),
    y: _h * 0.82,
    width: math.max(width * 1.6, _h * 0.22),
    height: _h * 0.2,
    from: math.min(width, maxWindowShaftWidth),
  );
}

/// How far down the patch of light of a window whose lower edge is at [bottom] lies on the
/// floor.
double windowPatchY(double bottom) =>
    math.min(_h * 0.92, math.max(bottom + _h * 0.08, _h * 0.75));

/// How strongly a room's window shaft shows for a patch of [strength] (0..0.7): a beam of
/// normal light strength by this factor, from about 0.7 (a noon's patch, 0.16) to at most
/// [maxWindowShaftGain] (a moon's 0.34 and up), so a faint patch's shaft is still seen on white
/// paper and every one stays softer than a `light:window`'s `sunbeam` or `moonbeam` (normal and
/// up, at full).
double windowShaftGain(double strength) =>
    (0.6 + 0.6 * strength).clamp(0.0, maxWindowShaftGain);

/// The most a room's window shaft shows of an asked one.
const double maxWindowShaftGain = 0.8;
