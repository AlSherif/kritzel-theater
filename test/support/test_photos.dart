// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/scanning/data/imaging/opencv_paper.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

/// Ground truth for the test photos (test/fixtures/drawings/photos/expected.json, described in the
/// README there: made-up drawings, plan replace-real-drawings) and the measured pass criteria built
/// on it.

/// The committed made-up set: what `flutter test` and CI use.
const committedPhotosDir = 'test/fixtures/drawings/photos';

/// The photo folder every test, eval harness and spike tool reads: `KRITZEL_PHOTOS_DIR` (another
/// folder of the same layout, e.g. the real drawings in the local, git-ignored `samples/real-set`;
/// photos, expected.json, lights.json, mouths.json, scan-answers/, model-masks/) or the committed
/// made-up set. A run on the real set writes its raw output only to `build/` or outside the
/// repository (CLAUDE.md, "Kids' privacy").
final String photosDir =
    Platform.environment['KRITZEL_PHOTOS_DIR'] ?? committedPhotosDir;

/// Whether [photosDir] is the committed made-up set (tests whose numbers are tuned to it skip
/// otherwise).
bool get onCommittedPhotos => photosDir == committedPhotosDir;

/// The default model's recorded scan answers (Muse Ember 1.1 minimal), one `<photo>.json` per
/// photo in the eval harness's raw answer format.
final String scanAnswersDir = '$photosDir/scan-answers';

/// The recorded scan answers whose names, title and setting are in [language] (`de` or `en`):
/// the German ones are [scanAnswersDir] itself (the cut-out, mouths and one-tap tests read
/// their boxes there), the English ones its folder `en/` (plan eval-inputs: the same sheets
/// scanned with the app's request in English). A story test reads the answer in the story's
/// language, as a family's scan and story share the app's language.
String scanAnswersDirOf(String language) => switch (language) {
      'de' => scanAnswersDir,
      'en' => '$scanAnswersDir/en',
      _ => throw ArgumentError.value(language, 'language', 'must be de or en'),
    };

/// Where an eval harness writes (and reads back) its records: [committed] (a folder under
/// `docs/evaluations/`) on the committed set; on another [photosDir] the same path under
/// `build/eval/photos-dir/`, so nothing made from those photos lands in the repository.
String recordsDir(String committed) => onCommittedPhotos
    ? committed
    : 'build/eval/photos-dir/${committed.replaceFirst('docs/evaluations/', '')}';

/// A normalized box (0..1) as x0, y0, x1, y1.
typedef NormBox = ({double x0, double y0, double x1, double y1});

/// A normalized point (0..1) on the straightened, upright sheet.
typedef NormPoint = ({double x, double y});

/// The three region points of an actor (expected.json version 2, plan cut-out-quality-spike):
/// one point each on the figure's own strokes in its head or face, the middle of its body and
/// its lowest part (feet, paws, a skirt's hem).
typedef Regions = ({NormPoint head, NormPoint middle, NormPoint lower});

final class TruthActor {
  TruthActor(this.name, this.box, this.seed, {this.regions});

  final String name;

  /// Box and seed normalized to the straightened, upright sheet.
  final NormBox box;
  final NormPoint seed;

  /// The region points (version 2), or null where expected.json has none (items, version 1).
  final Regions? regions;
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

  Uint8List get photo => File('$photosDir/$name.jpg').readAsBytesSync();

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
List<TruthPhoto> loadTruth() =>
    parseTruth(File('$photosDir/expected.json').readAsStringSync());

/// [source] (expected.json, version 1 or 2) as photos, in file order. Version 2 adds an optional
/// `regions` object per actor (`head`, `middle`, `lower`, each `[x, y]`).
List<TruthPhoto> parseTruth(String source) {
  final json = jsonDecode(source) as Map<String, dynamic>;
  final version = json['version'];
  if (version != 1 && version != 2) {
    throw FormatException('expected.json version $version is unknown');
  }
  List<double> nums(Object? list) =>
      [for (final v in list! as List) (v as num).toDouble()];
  NormPoint point(Object? list) => (x: nums(list)[0], y: nums(list)[1]);
  Regions? regions(Object? json) => switch (json) {
        {'head': final h, 'middle': final m, 'lower': final l} => (
            head: point(h),
            middle: point(m),
            lower: point(l)
          ),
        null => null,
        _ =>
          throw FormatException('regions need head, middle and lower: $json'),
      };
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
              regions: version == 2 ? regions(a['regions']) : null,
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

/// The whole-figure check (plan cut-out-quality-spike, Decision 2; README.md, "Whole-figure
/// check"): "no figure can have its face or middle or lower half cut off" (owner, 2026-12-19),
/// measured on a figure's mask as the family would get it.
abstract final class WholeFigureRules {
  /// A region point counts as held when the mask has a pixel within this share of the sheet's
  /// long side (a finger, as the seed taps).
  static const regionRadius = 0.015;

  /// The mask's box reaches the expected box's top and bottom within this share of the
  /// expected box's height...
  static const heightSlack = 0.05;

  /// ...plus the margin the expected boxes keep around the figure (about 1 % of the sheet,
  /// README.md; without it a small figure cut whole failed: its margin alone is 8 % of its
  /// height).
  static const boxMargin = 0.01;

  /// A mask is not clean either when more than this share of its pixels lies in another
  /// figure's expected box and outside its own (a neighbour's hair or arm, not only its region
  /// points: the large princess holding the child's crown passed the points alone).
  static const maxForeignShare = 0.01;
}

/// The whole-figure check's result for one actor (or item) and one mask.
final class WholeFigure {
  WholeFigure({
    required this.found,
    this.head,
    this.middle,
    this.lower,
    this.top = false,
    this.bottom = false,
    this.foreign = const [],
    this.foreignShare = 0,
    this.iou = 0,
  });

  /// No figure at all for this actor (nothing found or matched).
  WholeFigure.missing()
      : found = false,
        head = null,
        middle = null,
        lower = null,
        top = false,
        bottom = false,
        foreign = const [],
        foreignShare = 0,
        iou = 0;

  final bool found;

  /// Whether the mask holds the region points (null without region points: an item).
  final bool? head, middle, lower;

  /// Whether the mask's box reaches the expected box's top and bottom.
  final bool top, bottom;

  /// The other actors (and items) whose seed or region point the mask holds.
  final List<String> foreign;

  /// The share of the mask's pixels in another figure's expected box and outside its own.
  final double foreignShare;

  /// Box IoU with the expected box (secondary).
  final double iou;

  bool get regions => head != false && middle != false && lower != false;
  bool get height => top && bottom;
  bool get clean =>
      foreign.isEmpty && foreignShare <= WholeFigureRules.maxForeignShare;

  /// Regions, height and clean.
  bool get pass => found && regions && height && clean;

  /// What fails, in short ("pass" if nothing).
  String get reason {
    if (!found) return 'no figure';
    final r = [
      if (head == false) 'head',
      if (middle == false) 'middle',
      if (lower == false) 'lower',
      if (!top) 'top',
      if (!bottom) 'bottom',
      if (foreign.isNotEmpty) '+${foreign.join('+')}',
      if (foreign.isEmpty && !clean)
        '${(100 * foreignShare).toStringAsFixed(1)} % foreign',
    ];
    return r.isEmpty ? 'pass' : r.join(', ');
  }
}

/// The points of [actor] the check looks at: its region points if it has them, else its seed.
List<NormPoint> ownPoints(TruthActor actor) => switch (actor.regions) {
      final r? => [r.head, r.middle, r.lower],
      null => [actor.seed],
    };

/// Whether [mask] (a whole-sheet mask, any size) holds [p] within [radius] of the sheet's long
/// side.
bool holdsNear(Mask mask, NormPoint p, {double radius = 0}) {
  final w = mask.width, h = mask.height;
  final cx = (p.x * w).floor(), cy = (p.y * h).floor();
  final r = (radius * math.max(w, h)).round();
  for (var y = math.max(0, cy - r); y <= math.min(h - 1, cy + r); y++) {
    for (var x = math.max(0, cx - r); x <= math.min(w - 1, cx + r); x++) {
      if ((x - cx) * (x - cx) + (y - cy) * (y - cy) > r * r) continue;
      if (mask.pixels[y * w + x] != 0) return true;
    }
  }
  return false;
}

/// The whole-figure check of [mask] (a whole-sheet mask, any size; null: no figure) for
/// [target] among [others] (every other actor, and items when checking items): (1) regions:
/// the mask holds the target's head, middle and lower points within
/// [WholeFigureRules.regionRadius] (an item has none); (2) height: the mask's box reaches the
/// expected box's top and bottom within [WholeFigureRules.heightSlack] of its height plus
/// [WholeFigureRules.boxMargin]; (3) clean: it holds no other's seed or region point (exactly),
/// and at most [WholeFigureRules.maxForeignShare] of it lies in another's box outside its own.
WholeFigure checkWholeFigure(
    TruthActor target, Iterable<TruthActor> others, Mask? mask) {
  final bounds = mask?.bounds;
  if (mask == null || bounds == null) return WholeFigure.missing();
  final w = mask.width, h = mask.height;
  bool held(NormPoint p) =>
      holdsNear(mask, p, radius: WholeFigureRules.regionRadius);
  final r = target.regions;
  final box = normalized(bounds, w, h);
  final slack = (target.box.y1 - target.box.y0) * WholeFigureRules.heightSlack +
      WholeFigureRules.boxMargin;
  return WholeFigure(
    found: true,
    head: r == null ? null : held(r.head),
    middle: r == null ? null : held(r.middle),
    lower: r == null ? null : held(r.lower),
    top: box.y0 <= target.box.y0 + slack,
    bottom: box.y1 >= target.box.y1 - slack,
    foreign: [
      for (final other in others)
        if (other != target &&
            [other.seed, ...ownPoints(other)].any((p) => holdsNear(mask, p)))
          other.name,
    ],
    foreignShare: _foreignShare(mask, target, others),
    iou: boxIou(box, target.box),
  );
}

/// The share of [mask]'s pixels inside one of [others]' expected boxes and outside [target]'s.
double _foreignShare(
    Mask mask, TruthActor target, Iterable<TruthActor> others) {
  final bounds = mask.bounds!;
  final w = mask.width, h = mask.height;
  ({int x0, int y0, int x1, int y1}) px(NormBox b) => (
        x0: (b.x0 * w).floor(),
        y0: (b.y0 * h).floor(),
        x1: (b.x1 * w).ceil(),
        y1: (b.y1 * h).ceil()
      );
  final own = px(target.box);
  final boxes = [
    for (final o in others)
      if (o != target) px(o.box)
  ];
  bool inside(({int x0, int y0, int x1, int y1}) b, int x, int y) =>
      x >= b.x0 && x < b.x1 && y >= b.y0 && y < b.y1;
  var all = 0, foreign = 0;
  for (var y = bounds.y; y < bounds.y + bounds.height; y++) {
    for (var x = bounds.x; x < bounds.x + bounds.width; x++) {
      if (mask.pixels[y * w + x] == 0) continue;
      all++;
      if (!inside(own, x, y) && boxes.any((b) => inside(b, x, y))) foreign++;
    }
  }
  return all == 0 ? 0 : foreign / all;
}
