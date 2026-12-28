// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

// The painter's seeded numbers (plan media-painter, T1; carried over from the look check's
// `kz/base.dart`): a small generator, a text hash and value noise. The same seed gives the same
// sequence on every device, so the same picture; nothing here reads a clock or `dart:math`'s
// `Random`.

/// xorshift32: the same sequence for the same seed (the browser sketches and the look check used
/// it, so their pictures carry over stroke for stroke).
final class SeededRandom {
  SeededRandom(int seed)
      : _s = (seed & 0xFFFFFFFF) == 0 ? 7 : seed & 0xFFFFFFFF;

  int _s;

  /// The next number in [0, 1).
  double next() {
    _s ^= (_s << 13) & 0xFFFFFFFF;
    _s ^= _s >> 17;
    _s ^= (_s << 5) & 0xFFFFFFFF;
    return _s / 4294967296.0;
  }

  /// A number in [a, b).
  double range(double a, double b) => a + (b - a) * next();

  /// A bell-shaped number in about [-1, 1] (three draws).
  double gauss() => (next() + next() + next() - 1.5) / 1.5;

  /// A whole number in [0, n).
  int below(num n) => (next() * n).floor();
}

/// FNV-1a over [text]'s code units: a seed from a text.
int hashText(String text) {
  var h = 2166136261;
  for (var i = 0; i < text.length; i++) {
    h ^= text.codeUnitAt(i);
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  return h;
}

/// Mixes [value] into [seed] (for a seed made of several numbers).
int mixSeed(int seed, int value) {
  var h = (seed ^ (value & 0xFFFFFFFF)) & 0xFFFFFFFF;
  h = (h * 16777619) & 0xFFFFFFFF;
  h ^= h >> 15;
  return h & 0xFFFFFFFF;
}

final class _Lattice {
  _Lattice() {
    final r = SeededRandom(1234);
    for (var i = 0; i < 256; i++) {
      perm[i] = i;
    }
    for (var i = 255; i > 0; i--) {
      final j = r.below(i + 1);
      final t = perm[i];
      perm[i] = perm[j];
      perm[j] = t;
    }
    for (var i = 0; i < 256; i++) {
      values[i] = r.next();
    }
  }

  final Uint8List perm = Uint8List(256);
  final Float32List values = Float32List(256);
}

final _lattice = _Lattice();

/// The noise lattice's value at the whole point ([a], [b]) for [seed], in [0, 1).
double latticeValue(int a, int b, int seed) {
  final p = _lattice.perm;
  return _lattice.values[p[(p[(a + seed) & 255] + b) & 255]];
}

/// Smooth value noise at ([x], [y]) for [seed], in [0, 1).
double valueNoise(double x, double y, num seed) {
  final s = seed.toInt();
  final xi = x.floor(), yi = y.floor();
  final xf = x - xi, yf = y - yi;
  final u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf);
  final a = latticeValue(xi, yi, s),
      b = latticeValue(xi + 1, yi, s),
      c = latticeValue(xi, yi + 1, s),
      d = latticeValue(xi + 1, yi + 1, s);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}

/// Three octaves of [valueNoise], in [0, 1).
double fbm(double x, double y, num seed) =>
    (valueNoise(x, y, seed) +
        0.5 * valueNoise(x * 2.03, y * 2.03, seed + 11) +
        0.25 * valueNoise(x * 4.1, y * 4.1, seed + 23)) /
    1.75;

/// The paper grains the painter knows, each `[cell, threshold, contrast, speckle]`: a tile's
/// noise cell in texels, where the tooth starts to bite, how hard, and the share of plain
/// speckle (the look check's numbers).
const toothKinds = <String, List<double>>{
  'fine': [2.1, 0.52, 5.5, 0.55],
  'tooth': [3.4, 0.5, 4.2, 0.4],
  'coarse': [5.5, 0.47, 3.6, 0.3],
  'blotch': [38, 0.5, 2.6, 0.05],
};

/// A tooth tile's side in texels. A texel is laid out in screen points (half a point where the
/// dry media bite), whatever the screen's pixel ratio (plan Decision 3).
const toothTileTexels = 320;

/// The alpha values (0 to 255) of the tooth tile [kind], [toothTileTexels] squared, row by row:
/// tiling noise, so the tile repeats without a seam. An unknown kind reads as `fine`.
Uint8List toothAlpha(String kind) {
  const n = toothTileTexels;
  final p = toothKinds[kind] ?? toothKinds['fine']!;
  final out = Uint8List(n * n);
  final r =
      SeededRandom(hashText(toothKinds.containsKey(kind) ? kind : 'fine'));
  final f = n / p[0];
  double periodic(int u, int v, int period, int seed) {
    final a = u * period / n, b = v * period / n;
    final xi = a.floor(), yi = b.floor();
    final xf = a - xi, yf = b - yi;
    final uu = xf * xf * (3 - 2 * xf), vv = yf * yf * (3 - 2 * yf);
    final x1 = (xi + 1) % period, y1 = (yi + 1) % period;
    final aa = latticeValue(xi % period, yi % period, seed),
        bb = latticeValue(x1, yi % period, seed),
        cc = latticeValue(xi % period, y1, seed),
        ee = latticeValue(x1, y1, seed);
    return aa + (bb - aa) * uu + (cc - aa) * vv + (aa - bb - cc + ee) * uu * vv;
  }

  final f1 = f.round(),
      f2 = (f * 2.2).round(),
      f3 = (f / 4 < 3 ? 3.0 : f / 4).round();
  var k = 0;
  for (var j = 0; j < n; j++) {
    for (var i = 0; i < n; i++) {
      var v = 0.55 * periodic(i, j, f1, 3) +
          0.3 * periodic(i, j, f2, 9) +
          0.15 * periodic(i, j, f3, 5);
      v = v * (1 - p[3]) + r.next() * p[3];
      final a = ((v - p[1]) * p[2] + 0.5).clamp(0.0, 1.0);
      out[k++] = (a * 255).floor();
    }
  }
  return out;
}
