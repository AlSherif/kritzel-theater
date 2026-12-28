// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

/// A canvas that records the paints of its image draws and ignores everything else, for the
/// guard against a colour matrix paired with a blend mode (fix lit-figure-blends): Impeller
/// draws an image with a matrix colour filter on a fast path that ignores the paint's blend
/// mode, so such a draw is source-over on the GPU while software rendering (`flutter test`)
/// blends it as asked; a pixel test can't see the difference, this can.
class ImageDrawRecorder implements ui.Canvas {
  /// The paints of the image draws, in order.
  final List<ui.Paint> paints = [];

  /// The image draws whose matrix colour filter goes with a blend mode other than source-over.
  List<ui.Paint> get matrixWithBlend => [
        for (final p in paints)
          if (p.colorFilter.toString().startsWith('ColorFilter.matrix') &&
              p.blendMode != ui.BlendMode.srcOver)
            p,
      ];

  @override
  void drawImage(ui.Image image, ui.Offset offset, ui.Paint paint) =>
      paints.add(paint);

  @override
  void drawImageRect(
          ui.Image image, ui.Rect src, ui.Rect dst, ui.Paint paint) =>
      paints.add(paint);

  @override
  void drawImageNine(
          ui.Image image, ui.Rect center, ui.Rect dst, ui.Paint paint) =>
      paints.add(paint);

  /// The blend modes of the atlas draws (`drawRawAtlas`, `drawAtlas`), in order.
  final List<ui.BlendMode> atlasBlends = [];

  @override
  void drawRawAtlas(
          ui.Image atlas,
          Float32List rstTransforms,
          Float32List rects,
          Int32List? colors,
          ui.BlendMode? blendMode,
          ui.Rect? cullRect,
          ui.Paint paint) =>
      atlasBlends.add(paint.blendMode);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
