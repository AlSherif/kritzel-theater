// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'metadata.dart';

/// Colour rules of the measured metadata (ADR-0014): sRGB to CIE Lab (D65), the colour words and
/// the main colours (k-means in Lab). Pure Dart; `data/` feeds it pixels.

/// A colour in CIE Lab (D65): [l] 0..100, [a] and [b] about -128..127.
typedef Lab = ({double l, double a, double b});

final Float64List _linear = Float64List.fromList([
  for (var v = 0; v < 256; v++)
    v / 255 <= 0.04045
        ? v / 255 / 12.92
        : math.pow((v / 255 + 0.055) / 1.055, 2.4).toDouble(),
]);

double _f(double t) => t > 216 / 24389
    ? math.pow(t, 1 / 3).toDouble()
    : (24389 / 27 * t + 16) / 116;

/// CIE Lab of an 8-bit sRGB colour.
Lab labOf(int r, int g, int b) {
  final rl = _linear[r], gl = _linear[g], bl = _linear[b];
  final x = (0.4124564 * rl + 0.3575761 * gl + 0.1804375 * bl) / 0.95047;
  final y = 0.2126729 * rl + 0.7151522 * gl + 0.0721750 * bl;
  final z = (0.0193339 * rl + 0.1191920 * gl + 0.9503041 * bl) / 1.08883;
  final fx = _f(x), fy = _f(y), fz = _f(z);
  return (l: 116 * fy - 16, a: 500 * (fx - fy), b: 200 * (fy - fz));
}

/// CIE L* of an 8-bit sRGB colour (cheaper than [labOf]).
double lightnessOf(int r, int g, int b) =>
    116 *
        _f(0.2126729 * _linear[r] +
            0.7151522 * _linear[g] +
            0.0721750 * _linear[b]) -
    16;

/// The CIE76 colour difference.
double labDistance(Lab p, Lab q) {
  final dl = p.l - q.l, da = p.a - q.a, db = p.b - q.b;
  return math.sqrt(dl * dl + da * da + db * db);
}

/// Opaque ARGB of an 8-bit sRGB colour.
int argbOf(int r, int g, int b) => 0xFF000000 | (r << 16) | (g << 8) | b;

/// Reference colours of each word (sRGB): a word's light, middle and dark shades, so the
/// nearest reference in Lab names light blue "blue", not "white".
const _references = <ColourWord, List<(int, int, int)>>{
  ColourWord.red: [(220, 40, 40), (150, 20, 30), (240, 90, 80)],
  ColourWord.orange: [(245, 140, 30), (255, 170, 80), (250, 200, 150)],
  ColourWord.yellow: [(250, 220, 40), (255, 240, 140), (210, 180, 30)],
  ColourWord.green: [
    (50, 160, 60),
    (20, 90, 40),
    (140, 210, 110),
    (150, 170, 50)
  ],
  ColourWord.blue: [
    (40, 90, 200),
    (20, 40, 110),
    (130, 190, 240),
    (60, 170, 220)
  ],
  ColourWord.purple: [(130, 60, 170), (190, 140, 220), (80, 30, 100)],
  ColourWord.pink: [(240, 130, 180), (250, 190, 210), (230, 60, 140)],
  ColourWord.brown: [(130, 80, 40), (90, 55, 30), (180, 130, 80)],
  ColourWord.black: [(20, 20, 20)],
  ColourWord.grey: [(128, 128, 128), (80, 80, 80), (185, 185, 185)],
  ColourWord.white: [(245, 245, 245)],
};

final List<(Lab, ColourWord)> _referenceLabs = [
  for (final MapEntry(key: word, value: shades) in _references.entries)
    for (final (r, g, b) in shades) (labOf(r, g, b), word),
];

/// The colour word of [lab]: the word of its nearest reference colour.
ColourWord colourWordOf(Lab lab) {
  var best = ColourWord.grey;
  var bestDistance = double.infinity;
  for (final (reference, word) in _referenceLabs) {
    final d = labDistance(lab, reference);
    if (d < bestDistance) {
      bestDistance = d;
      best = word;
    }
  }
  return best;
}

/// Main colours: at most this many clusters...
const _clusters = maxMainColours;

/// ...colours below this share are dropped...
const minColourShare = 0.08;

/// ...initial centres are the fullest cells of this size (in Lab units) that lie at least
/// [_minCentreDistance] apart...
const _cellSize = 12.0;
const _minCentreDistance = 20.0;

/// ...and Lloyd's iterations stop after this many rounds.
const _rounds = 12;

/// The main colours of the sampled pixels [rgb] (8-bit sRGB, 3 bytes per pixel): k-means in
/// Lab with k = 3 (fewer if fewer distinct colours), clusters below [minColourShare] dropped,
/// largest share first. Each colour is the mean sRGB of its cluster. Deterministic. Empty for no
/// pixels.
List<ColourShare> mainColours(Uint8List rgb) {
  final n = rgb.length ~/ 3;
  if (n == 0) return const [];
  final lab = Float64List(n * 3);
  for (var i = 0; i < n; i++) {
    final c = labOf(rgb[3 * i], rgb[3 * i + 1], rgb[3 * i + 2]);
    lab[3 * i] = c.l;
    lab[3 * i + 1] = c.a;
    lab[3 * i + 2] = c.b;
  }
  // Initial centres: the fullest Lab cells, far enough apart.
  final cells = <int, List<double>>{}; // count, sum l, sum a, sum b
  for (var i = 0; i < n; i++) {
    final key = ((lab[3 * i] / _cellSize).floor() + 64) << 16 |
        ((lab[3 * i + 1] / _cellSize).floor() + 64) << 8 |
        ((lab[3 * i + 2] / _cellSize).floor() + 64);
    final cell = cells[key] ??= [0, 0, 0, 0];
    cell[0]++;
    cell[1] += lab[3 * i];
    cell[2] += lab[3 * i + 1];
    cell[3] += lab[3 * i + 2];
  }
  final ranked = cells.entries.toList()
    ..sort((x, y) {
      final byCount = y.value[0].compareTo(x.value[0]);
      return byCount != 0 ? byCount : x.key.compareTo(y.key);
    });
  final centres = <Lab>[];
  for (final MapEntry(value: cell) in ranked) {
    final c =
        (l: cell[1] / cell[0], a: cell[2] / cell[0], b: cell[3] / cell[0]);
    if (centres.every((d) => labDistance(c, d) >= _minCentreDistance)) {
      centres.add(c);
      if (centres.length == _clusters) break;
    }
  }
  final k = centres.length;
  final assignment = Int32List(n);
  for (var round = 0; round < _rounds; round++) {
    var moved = false;
    for (var i = 0; i < n; i++) {
      final p = (l: lab[3 * i], a: lab[3 * i + 1], b: lab[3 * i + 2]);
      var best = 0;
      var bestDistance = double.infinity;
      for (var c = 0; c < k; c++) {
        final d = labDistance(p, centres[c]);
        if (d < bestDistance) {
          bestDistance = d;
          best = c;
        }
      }
      if (round == 0 || assignment[i] != best) moved = true;
      assignment[i] = best;
    }
    if (!moved) break;
    final sums = Float64List(k * 4);
    for (var i = 0; i < n; i++) {
      final c = assignment[i];
      sums[4 * c]++;
      sums[4 * c + 1] += lab[3 * i];
      sums[4 * c + 2] += lab[3 * i + 1];
      sums[4 * c + 3] += lab[3 * i + 2];
    }
    for (var c = 0; c < k; c++) {
      final count = sums[4 * c];
      if (count == 0) continue;
      centres[c] = (
        l: sums[4 * c + 1] / count,
        a: sums[4 * c + 2] / count,
        b: sums[4 * c + 3] / count,
      );
    }
  }
  final counts = Int32List(k);
  final rgbSums = Float64List(k * 3);
  for (var i = 0; i < n; i++) {
    final c = assignment[i];
    counts[c]++;
    rgbSums[3 * c] += rgb[3 * i];
    rgbSums[3 * c + 1] += rgb[3 * i + 1];
    rgbSums[3 * c + 2] += rgb[3 * i + 2];
  }
  final colours = <ColourShare>[
    for (var c = 0; c < k; c++)
      if (counts[c] / n >= minColourShare)
        ColourShare(
          argb: argbOf(
            (rgbSums[3 * c] / counts[c]).round(),
            (rgbSums[3 * c + 1] / counts[c]).round(),
            (rgbSums[3 * c + 2] / counts[c]).round(),
          ),
          share: counts[c] / n,
          word: colourWordOf(centres[c]),
        ),
  ]..sort((x, y) => y.share.compareTo(x.share));
  return colours;
}
