// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

/// Where a sun body stands (stage units).
typedef SunArea = ({double left, double top, double right, double bottom});

/// The suns among [suns] that are not one drawn twice (plan light-rig, Decision 12: one sun),
/// by their index, in order: a sun over an earlier one by more than half of the smaller one's
/// area is the same sun (one cut out but left on the plate); the earlier counts, `repeated`
/// set. Pure Dart.
List<({int index, bool repeated})> distinctSuns(List<SunArea> suns) {
  final found = <({int index, bool repeated})>[];
  for (final (i, sun) in suns.indexed) {
    final same = found.indexWhere((f) => _sameSun(suns[f.index], sun));
    if (same < 0) {
      found.add((index: i, repeated: false));
    } else {
      found[same] = (index: found[same].index, repeated: true);
    }
  }
  return found;
}

bool _sameSun(SunArea a, SunArea b) {
  final width = math.min(a.right, b.right) - math.max(a.left, b.left);
  final height = math.min(a.bottom, b.bottom) - math.max(a.top, b.top);
  if (width <= 0 || height <= 0) return false;
  double area(SunArea s) => (s.right - s.left) * (s.bottom - s.top);
  final smaller = math.min(area(a), area(b));
  return smaller > 0 && width * height > smaller / 2;
}
