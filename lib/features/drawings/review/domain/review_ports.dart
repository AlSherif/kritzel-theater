// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import '../../library/library_model.dart';
import 'mask.dart';
import 'mask_ops.dart';
import 'review.dart';

/// A drawing at the review's working resolution, for edge refinement.
final class ReviewImage {
  ReviewImage({required this.width, required this.height, required this.bytes});

  final int width;
  final int height;

  /// The scaled drawing, encoded (opaque to the domain).
  final Uint8List bytes;
}

/// A figure cut out of a drawing for the library: its box in the drawing, sprite and mask.
final class FigureCut {
  FigureCut(
      {required this.box,
      required this.spritePng,
      required this.maskPng,
      this.look});

  final PixelBox box;

  /// RGBA PNG of [box]'s size whose alpha is the mask with a soft edge of 1–2 px.
  final Uint8List spritePng;

  /// 8-bit PNG of [box]'s size (255 inside, 0 outside).
  final Uint8List maskPng;

  /// The sprite's measured look (ADR-0014), or null if it couldn't be measured.
  final MeasuredLook? look;
}

/// The image work of the review, implemented in `data/` with OpenCV, off the UI isolate.
abstract interface class FigureCutter {
  /// [drawing] (as stored) scaled so its long side is at most [maxLongSide].
  Future<ReviewImage> prepare(Uint8List drawing,
      {int maxLongSide = reviewLongSide});

  /// "Refine edge": snaps [mask] (of [image]'s size) to the drawing's real edge with GrabCut.
  /// Returns [mask] unchanged if it can't be refined (empty, or the whole image).
  Future<Mask> refineEdge(ReviewImage image, Mask mask);

  /// "Tap figures": splits [figure] (of [image]'s size) into one part per seed with a marker
  /// watershed restricted to the figure, on the outline relief; a single seed separates the
  /// tapped part from the rest of the figure (seeded automatically far from the tap). Every
  /// pixel of [figure] ends in exactly one part; parts are returned largest first, without
  /// empty ones; [figure] alone if nothing could be separated. With [groups] (one entry per
  /// seed, numbered from 0), the seeds of a group seed one part together (the cut assist seeds a
  /// finding's own area, plan scan-follow-ups).
  Future<List<Mask>> separate(
      ReviewImage image, Mask figure, List<MaskPoint> seeds,
      {List<int>? groups});

  /// Cut assist (plan ai-cut-assist): a figure the AI scan found inside [box] (0..1 of [image])
  /// cut out on the device, at [image]'s size: GrabCut from the box grown by
  /// `CutAssistRules.boxGrowth`, kept to the drawing's ink, holes filled, the largest part. Null
  /// when nothing figure-like is there (`CutAssistRules`). The mask never comes from the AI.
  Future<Mask?> cutInBox(ReviewImage image, NormRect box);

  /// Each of [workMasks] (the whole drawing at working resolution) scaled up to [drawing]'s
  /// size: box, sprite, mask and the sprite's measured look, in the same order; null for an
  /// empty mask.
  Future<List<FigureCut?>> cutOut(Uint8List drawing, List<Mask> workMasks);

  /// A stored mask PNG (`DrawingLibrary.maskBytes`) as a [Mask]; given a sprite PNG
  /// (`DrawingLibrary.spriteBytes`, RGBA), its alpha channel.
  Future<Mask> readMask(Uint8List png);
}
