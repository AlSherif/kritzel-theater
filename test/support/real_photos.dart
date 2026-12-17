// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/scanning/data/imaging/opencv_paper.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

/// Ground truth for the owner's real photos (test/fixtures/drawings/real/expected.json, described
/// in the README there) and the measured pass criteria built on it.

const realDir = 'test/fixtures/drawings/real';

/// A normalized box (0..1) as x0, y0, x1, y1.
typedef NormBox = ({double x0, double y0, double x1, double y1});

final class TruthActor {
  TruthActor(this.name, this.box, this.seed);

  final String name;

  /// Box and seed normalized to the straightened, upright sheet.
  final NormBox box;
  final ({double x, double y}) seed;
}

/// An inanimate item or background element a family would want as its own figure (props and
/// scenery; confirmed by the owner on 2026-12-11). Measured like an actor, reported only.
final class TruthItem extends TruthActor {
  TruthItem(String name, this.kind, NormBox box, ({double x, double y}) seed)
      : super(name, box, seed) {
    if (kind != 'prop' && kind != 'scenery') {
      throw ArgumentError.value(kind, 'kind', 'must be prop or scenery');
    }
  }

  /// `prop` (a small thing to hold or move) or `scenery` (a background element).
  final String kind;
}

final class TruthPhoto {
  TruthPhoto(
      this.name, this.quarterTurns, this.fullFrame, this.corners, this.actors,
      [this.background = const [], this.items = const []]);

  final String name;

  /// Counter-clockwise quarter turns that stand the drawing upright.
  final int quarterTurns;

  /// The sheet fills the frame: the inset fallback is the expected crop.
  final bool fullFrame;

  /// Paper corners in normalized photo coordinates (top left, top right, bottom right, bottom
  /// left of the photo as stored).
  final List<({double x, double y})> corners;
  final List<TruthActor> actors;

  /// One seed per background element the pipeline merges with an actor (the tap on the
  /// scribble a figure is stuck to), normalized like the actor seeds.
  final List<({String name, ({double x, double y}) seed})> background;

  /// The inanimate items and background elements (`items` in expected.json).
  final List<TruthItem> items;

  Uint8List get photo => File('$realDir/$name.jpg').readAsBytesSync();

  /// The drawing as the app makes it: paper found, turned upright, straightened.
  Uint8List straightened() {
    final bytes = photo;
    var corners = findPaperSync(bytes).corners;
    for (var i = 0; i < quarterTurns; i++) {
      corners = corners.rotatedCounterClockwise();
    }
    return straightenSync(bytes, corners);
  }
}

/// All photos of expected.json, in file order.
List<TruthPhoto> loadTruth() {
  final json = jsonDecode(File('$realDir/expected.json').readAsStringSync())
      as Map<String, dynamic>;
  List<double> nums(Object? list) =>
      [for (final v in list! as List) (v as num).toDouble()];
  return [
    for (final MapEntry(key: name, value: photo as Map<String, dynamic>)
        in (json['photos'] as Map<String, dynamic>).entries)
      TruthPhoto(
        name,
        photo['quarterTurns'] as int,
        photo['fullFrame'] as bool,
        [
          for (final c in photo['corners'] as List)
            (x: nums(c)[0], y: nums(c)[1])
        ],
        [
          for (final a in photo['actors'] as List)
            TruthActor(
              (a as Map<String, dynamic>)['name'] as String,
              (() {
                final b = nums(a['box']);
                return (x0: b[0], y0: b[1], x1: b[2], y1: b[3]);
              })(),
              (x: nums(a['seed'])[0], y: nums(a['seed'])[1]),
            ),
        ],
        [
          for (final b in (photo['background'] as List?) ?? const [])
            (
              name: (b as Map<String, dynamic>)['name'] as String,
              seed: (x: nums(b['seed'])[0], y: nums(b['seed'])[1]),
            ),
        ],
        [
          for (final i in (photo['items'] as List?) ?? const [])
            TruthItem(
              (i as Map<String, dynamic>)['name'] as String,
              i['kind'] as String,
              (() {
                final b = nums(i['box']);
                return (x0: b[0], y0: b[1], x1: b[2], y1: b[3]);
              })(),
              (x: nums(i['seed'])[0], y: nums(i['seed'])[1]),
            ),
        ],
      ),
  ];
}

/// [box] (pixels of a [width] × [height] drawing) normalized.
NormBox normalized(PixelBox box, int width, int height) => (
      x0: box.x / width,
      y0: box.y / height,
      x1: (box.x + box.width) / width,
      y1: (box.y + box.height) / height,
    );

double boxIou(NormBox a, NormBox b) {
  final w = math.min(a.x1, b.x1) - math.max(a.x0, b.x0);
  final h = math.min(a.y1, b.y1) - math.max(a.y0, b.y0);
  if (w <= 0 || h <= 0) return 0;
  final inter = w * h;
  double area(NormBox r) => (r.x1 - r.x0) * (r.y1 - r.y0);
  return inter / (area(a) + area(b) - inter);
}

/// Whether [mask] with its top left at [x], [y] (pixels of a [width] × [height] drawing) holds
/// the normalized [seed].
bool holdsSeed(Mask mask, int x, int y, ({double x, double y}) seed, int width,
    int height) {
  final sx = (seed.x * width).floor() - x, sy = (seed.y * height).floor() - y;
  if (sx < 0 || sy < 0 || sx >= mask.width || sy >= mask.height) return false;
  return mask.isSet(sx, sy);
}

/// The figures [idealScores] and [acceptableScores] measure, and the seeds a matching part must
/// not hold: the actors among themselves, or the items against every other actor and item.
(List<TruthActor>, List<TruthActor>) _targets(TruthPhoto truth, bool items) =>
    items
        ? (truth.items, [...truth.actors, ...truth.items])
        : (truth.actors, truth.actors);

/// The "ideal" criterion per actor (or per item, with [items]): one candidate with box IoU >= 0.7
/// that holds no other actor's (or actor's and item's) seed. Returns the best IoU among
/// candidates holding no other seed per actor.
Map<String, double> idealScores(
    TruthPhoto truth, List<Candidate> candidates, int width, int height,
    {bool items = false}) {
  final (targets, others) = _targets(truth, items);
  return {
    for (final target in targets)
      target.name: candidates
          .where((c) => !others.any((other) =>
              other != target &&
              holdsSeed(c.mask, c.box.x, c.box.y, other.seed, width, height)))
          .map((c) => boxIou(normalized(c.box, width, height), target.box))
          .fold(0.0, math.max),
  };
}

/// The ideal threshold and the acceptable one (after seed taps).
const idealIou = 0.7;
const acceptableIou = 0.6;

/// The "acceptable" criterion per actor (or per item, with [items]), after seed taps: among
/// [masks] (whole-image masks of one size), the best box IoU of a mask that holds no other
/// actor's (or actor's and item's) seed.
Map<String, double> acceptableScores(TruthPhoto truth, List<Mask> masks,
    {bool items = false}) {
  final (targets, others) = _targets(truth, items);
  return {
    for (final target in targets)
      target.name: masks
          .where((m) => m.bounds != null)
          .where((m) => !others.any((other) =>
              other != target &&
              holdsSeed(m, 0, 0, other.seed, m.width, m.height)))
          .map((m) =>
              boxIou(normalized(m.bounds!, m.width, m.height), target.box))
          .fold(0.0, math.max),
  };
}
