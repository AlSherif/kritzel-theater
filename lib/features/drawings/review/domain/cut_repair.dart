// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import '../../library/library_model.dart';
import 'mask.dart';
import 'mask_ops.dart';

/// The rules that decide which pixels go to which of the AI's findings (plan cut-out-fix,
/// ADR-0025): between the model's masks, and the model-free repair of the cut assist's figures
/// (plan cut-out-quality-spike, `docs/evaluations/cut-out-quality.md`). Pure Dart; the image
/// work (ink growth, trimming, holes) is the `FigureCutter`'s.

/// [masks] (one per finding, null for none) made disjoint: a pixel in two or more masks goes to
/// the finding whose box (in [boxes], 0..1) alone holds it, else, among the findings whose boxes
/// hold it (or all claiming it when none does), to the one with the smallest box. A heart inside
/// the owl's box is the heart's. With [first] (one flag per finding), only the flagged findings
/// claiming a pixel take part when any of them claims it (the repair: actors before the branch
/// whose box covers their feet).
List<Mask?> arbitrateFindings(List<Mask?> masks, List<NormRect> boxes,
    {List<bool>? first}) {
  assert(masks.length == boxes.length);
  assert(first == null || first.length == masks.length);
  final present = [
    for (final (i, m) in masks.indexed)
      if (m != null && m.bounds != null) i
  ];
  if (present.length < 2) return [...masks];
  final width = masks[present.first]!.width,
      height = masks[present.first]!.height;
  final px = [for (final b in boxes) b.toPixels(width, height)];
  bool inBox(int i, int x, int y) {
    final b = px[i];
    return x >= b.x && x < b.x + b.width && y >= b.y && y < b.y + b.height;
  }

  final out = <Mask?>[
    for (final m in masks)
      m == null ? null : Mask(width, height, Uint8List.fromList(m.pixels))
  ];
  final bounds = {for (final i in present) i: masks[i]!.bounds!};
  final claimants = <int>[];
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      claimants.clear();
      for (final i in present) {
        final b = bounds[i]!;
        if (x < b.x || x >= b.x + b.width || y < b.y || y >= b.y + b.height) {
          continue;
        }
        if (masks[i]!.pixels[y * width + x] != 0) claimants.add(i);
      }
      if (claimants.length < 2) continue;
      var pool = claimants;
      if (first != null && claimants.any((i) => first[i])) {
        pool = [
          for (final i in claimants)
            if (first[i]) i
        ];
      }
      final holders = [
        for (final i in pool)
          if (inBox(i, x, y)) i
      ];
      if (holders.isNotEmpty) pool = holders;
      var winner = pool.first;
      for (final i in pool.skip(1)) {
        if (boxes[i].area < boxes[winner].area) winner = i;
      }
      for (final i in claimants) {
        if (i != winner) out[i]!.pixels[y * width + x] = 0;
      }
    }
  }
  return out;
}

/// [mask] (a finding's figure) with the leftovers of the cut assist joined (the spike's
/// recommended repair, first step): a leftover (a figure without a finding) lying at least
/// [leftoverInside] inside [around] (the finding's grown box) joins whole; of the others, the part
/// inside [around] joins when it touches the figure (within 2 pixels). A leftover or part holding
/// one of [centres] (the other findings' box centres, 0..1) is that finding's and never joins.
/// Returns the joined mask and, per leftover, the pixels it gave (null: none).
(Mask, List<Mask?>) withLeftovers(
    Mask mask, NormRect around, List<Mask> leftovers, List<NormPoint> centres,
    {double leftoverInside = 0.6}) {
  final w = mask.width, h = mask.height;
  final out = Mask(w, h, Uint8List.fromList(mask.pixels));
  final given = List<Mask?>.filled(leftovers.length, null);
  bool holdsCentre(Mask m) => centres.any((c) => m.isSet(
      (c.x * w).floor().clamp(0, w - 1), (c.y * h).floor().clamp(0, h - 1)));
  final rest = <int>[];
  for (final (i, f) in leftovers.indexed) {
    if (f.bounds == null) continue;
    if (shareInside(f, around) < leftoverInside) {
      rest.add(i);
      continue;
    }
    if (holdsCentre(f)) continue;
    _addTo(out, f);
    given[i] = f;
  }
  final near = dilatedSquare(out, 2);
  for (final i in rest) {
    final part = inside(leftovers[i], around);
    if (part.bounds == null || part.overlap(near) == 0) continue;
    if (holdsCentre(part)) continue;
    _addTo(out, part);
    given[i] = part;
  }
  return (out, given);
}

/// The actors' boxes arbitrate (the spike's recommended repair): of [mask] (the figure of a
/// finding with the box [own]), a pixel outside [own] and inside one of [actorBoxes] (the other
/// actors' boxes) is that one's; a piece of [everything] (all the cut assist's figures) inside
/// [own] only, touching the figure (within 2 pixels), is this one's. Fixed and movable things
/// don't arbitrate: their boxes often cover a figure's feet.
Mask boxesArbitrate(
    Mask mask, PixelBox own, List<PixelBox> actorBoxes, Mask everything) {
  final w = mask.width, h = mask.height;
  bool inBox(PixelBox b, int x, int y) =>
      x >= b.x && x < b.x + b.width && y >= b.y && y < b.y + b.height;
  final out = Mask(w, h, Uint8List.fromList(mask.pixels));
  final donors = Mask.empty(w, h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = y * w + x;
      final mine = inBox(own, x, y);
      if (out.pixels[p] == 0 && (!mine || everything.pixels[p] == 0)) continue;
      final theirs = actorBoxes.any((b) => inBox(b, x, y));
      if (out.pixels[p] != 0 && !mine && theirs) out.pixels[p] = 0;
      if (out.pixels[p] == 0 && everything.pixels[p] != 0 && mine && !theirs) {
        donors.pixels[p] = 255;
      }
    }
  }
  if (donors.bounds == null) return out;
  final near = dilatedSquare(out, 2);
  for (final piece in donors.components()) {
    if (piece.overlap(near) == 0) continue;
    _addTo(out, piece);
  }
  return out;
}

/// The share of [mask]'s pixels inside [box] (0..1 of the mask's size).
double shareInside(Mask mask, NormRect box) {
  final area = mask.area;
  if (area == 0) return 0;
  final b = box.toPixels(mask.width, mask.height);
  var count = 0;
  for (var y = b.y; y < b.y + b.height; y++) {
    for (var x = b.x; x < b.x + b.width; x++) {
      if (mask.pixels[y * mask.width + x] != 0) count++;
    }
  }
  return count / area;
}

/// [mask]'s pixels inside [box] (0..1).
Mask inside(Mask mask, NormRect box) {
  final b = box.toPixels(mask.width, mask.height);
  final out = Mask.empty(mask.width, mask.height);
  for (var y = b.y; y < b.y + b.height; y++) {
    final row = y * mask.width;
    for (var x = b.x; x < b.x + b.width; x++) {
      if (mask.pixels[row + x] != 0) out.pixels[row + x] = 255;
    }
  }
  return out;
}

/// [mask] dilated by [r] pixels with a square (as OpenCV's `MORPH_RECT` of 2r + 1).
Mask dilatedSquare(Mask mask, int r) {
  final w = mask.width, h = mask.height;
  final rows = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    final row = y * w;
    for (var x = 0; x < w; x++) {
      if (mask.pixels[row + x] == 0) continue;
      final x0 = x - r < 0 ? 0 : x - r, x1 = x + r >= w ? w - 1 : x + r;
      rows.fillRange(row + x0, row + x1 + 1, 255);
    }
  }
  final out = Mask.empty(w, h);
  for (var y = 0; y < h; y++) {
    final row = y * w;
    for (var x = 0; x < w; x++) {
      if (rows[row + x] == 0) continue;
      final y0 = y - r < 0 ? 0 : y - r, y1 = y + r >= h ? h - 1 : y + r;
      for (var yy = y0; yy <= y1; yy++) {
        out.pixels[yy * w + x] = 255;
      }
    }
  }
  return out;
}

void _addTo(Mask into, Mask part) {
  for (var p = 0; p < into.pixels.length; p++) {
    if (part.pixels[p] != 0) into.pixels[p] = 255;
  }
}
