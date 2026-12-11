// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'drawing_library.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'scenery_layout.dart';
import 'stage_layout.dart';

/// Width of a flattened backdrop image, in pixels (16:9; the theater decodes drawings at
/// ≤ 2048 px, ADR-0007).
const flatWidthPx = 2048;

/// Height of a flattened backdrop image, in pixels.
const flatHeightPx = 1152;

/// The base of a flattened image.
sealed class FlatBase {
  const FlatBase();
}

/// A fill over the whole canvas (solid or vertical gradient).
final class FillFlatBase extends FlatBase {
  const FillFlatBase(this.fill);

  final LayoutFill fill;
}

/// An image ([jpeg]), contained and centred on [paperArgb], like the theater's image backdrop.
final class ImageFlatBase extends FlatBase {
  const ImageFlatBase(this.jpeg, {this.paperArgb = paperArgbColour});

  final Uint8List jpeg;
  final int paperArgb;
}

/// The paper colour behind a contained image (the script's `Fill.paper`).
const paperArgbColour = 0xFFFFF8E7;

/// One sprite to flatten: [x] its centre and [y] its foot line (0..1 of the canvas), [scale]
/// × the base figure height ([StageFrame.figureHeightShare] of the canvas height), shown with
/// [pose] (mirrored, then rotated counter-clockwise about its centre).
typedef FlatItem = ({
  Uint8List spritePng,
  double x,
  double y,
  double scale,
  DisplayPose pose,
});

/// Paints a flattened backdrop image (implemented with OpenCV in `data/`, off the UI isolate).
abstract interface class BackdropRenderer {
  /// A [flatWidthPx] × [flatHeightPx] JPEG (quality 90): [base], then [items] back to front,
  /// alpha-blended. Takes exactly what to flatten, so a later step can leave live layers out
  /// (ADR-0013).
  Future<Uint8List> render(FlatBase base, List<FlatItem> items);
}

/// One library figure to paint into a flat image: [x] its centre and [y] its foot line (0..1 of
/// the canvas), [scale] × the base figure height, looking to [facing] (ADR-0012's display rule
/// turns the sprite).
typedef FlatImageItem = ({
  FigureId figure,
  double x,
  double y,
  double scale,
  StageFacing facing,
});

/// Flat images from library figures (ADR-0015): `stories` describes what to paint (a fill or a
/// background plate and placed figures) and stores the result itself.
final class FlatImages {
  FlatImages(this._library, this._renderer);

  final DrawingLibrary _library;
  final BackdropRenderer _renderer;

  /// A [flatWidthPx] × [flatHeightPx] JPEG: the background plate [plate] contained and centred
  /// on paper (paper alone if the plate or its image is gone), or else [fill] (paper when null),
  /// then the sprites of [items] back to front at their foot points. Items whose figure or
  /// sprite is gone are skipped.
  Future<Uint8List> render({
    LayoutFill? fill,
    FigureId? plate,
    required List<FlatImageItem> items,
  }) async {
    final plateJpeg = plate == null ? null : await _library.spriteBytes(plate);
    final FlatBase base = switch ((plate, plateJpeg)) {
      (_?, final jpeg?) => ImageFlatBase(jpeg),
      (_?, null) => const FillFlatBase(SolidLayoutFill(paperArgbColour)),
      (null, _) => FillFlatBase(fill ?? const SolidLayoutFill(paperArgbColour)),
    };
    final flat = <FlatItem>[];
    for (final item in items) {
      final figure = await _library.figure(item.figure);
      if (figure == null) continue;
      final sprite = await _library.spriteBytes(figure.id);
      if (sprite == null) continue;
      flat.add((
        spritePng: sprite,
        x: item.x,
        y: item.y,
        scale: item.scale,
        pose: displayPose(figure.orientation, item.facing),
      ));
    }
    return _renderer.render(base, flat);
  }
}
