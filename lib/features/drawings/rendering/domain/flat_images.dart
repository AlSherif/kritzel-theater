// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import '../../library/library_model.dart';

/// Width of a flattened backdrop image, in pixels (16:9; the theater decodes drawings at
/// ≤ 2048 px, ADR-0007).
const flatWidthPx = 2048;

/// Height of a flattened backdrop image, in pixels.
const flatHeightPx = 1152;

/// A rectangle in a flat image, as fractions of its width and height (0..1, from the top-left
/// corner).
typedef FlatArea = ({double left, double top, double right, double bottom});

/// Where an image of [widthPx] × [heightPx] lies when contained and centred in a flat image
/// ([flatWidthPx] × [flatHeightPx]): the flat images' one layout rule, with the pixel rounding
/// the renderer paints with (plan lighting-part, P1). An image without a size fills the flat.
FlatArea containedInFlat(int widthPx, int heightPx) {
  if (widthPx <= 0 || heightPx <= 0) {
    return (left: 0.0, top: 0.0, right: 1.0, bottom: 1.0);
  }
  final fit = math.min(flatWidthPx / widthPx, flatHeightPx / heightPx);
  final w = math.max(1, (widthPx * fit).round()).clamp(1, flatWidthPx);
  final h = math.max(1, (heightPx * fit).round()).clamp(1, flatHeightPx);
  final left = (flatWidthPx - w) ~/ 2, top = (flatHeightPx - h) ~/ 2;
  return (
    left: left / flatWidthPx,
    top: top / flatHeightPx,
    right: (left + w) / flatWidthPx,
    bottom: (top + h) / flatHeightPx,
  );
}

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

  /// What [render] would read for [plate] and [figures] now: per figure whether it exists, its
  /// orientation and a hash of its sprite. Equal stamps paint equal images, so a stored flat
  /// image is kept only while its stamp is unchanged (a deleted or re-cut figure, a refreshed
  /// plate change it).
  Future<String> stamp(
      {FigureId? plate, required Iterable<FigureId> figures}) async {
    final parts = <String>[];
    for (final id in {if (plate != null) plate, ...figures}) {
      final figure = await _library.figure(id);
      final sprite = figure == null ? null : await _library.spriteBytes(id);
      parts.add(switch ((figure, sprite)) {
        (final f?, final bytes?) => '${id.value}:${f.orientation.view.name}:'
            '${f.orientation.headingDeg}:${bytes.length}:${_fnv1a(bytes)}',
        _ => '${id.value}:-',
      });
    }
    return parts.join(',');
  }

  /// Where the background plate [plate] lies in a flat image [render] paints on it (plan
  /// lighting-part, P1): its box (the size of its sprite, [Figure.box]) contained and centred by
  /// [containedInFlat]; null if the plate figure or its image is gone ([render] paints paper
  /// then, the same rule). Nothing is decoded.
  Future<FlatArea?> plateArea(FigureId plate) async {
    final figure = await _library.figure(plate);
    if (figure == null || await _library.spriteBytes(plate) == null) {
      return null;
    }
    return containedInFlat(figure.box.width, figure.box.height);
  }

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

/// FNV-1a (32 bit) of [bytes], as 8 hex digits: a cheap content hash, not a security one.
String _fnv1a(Uint8List bytes) {
  var hash = 0x811C9DC5;
  for (final b in bytes) {
    hash = ((hash ^ b) * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}
