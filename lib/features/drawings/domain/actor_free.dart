// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'drawing.dart';
import 'drawing_library.dart';
import 'figure.dart';
import 'ids.dart';

/// Dilation of the actors' union mask before filling, in drawing pixels: covers the outline's
/// anti-aliased edge and a little paper around it.
const actorMaskDilation = 4;

/// Inpainting radius (Telea), in drawing pixels.
const inpaintRadius = 5.0;

/// A hole (connected part of the dilated mask) larger than this share of the sheet is blended
/// toward the paper colour after inpainting, so a large area doesn't fill with smears.
const bigHoleShare = 0.03;

/// One figure to paint out: its box in the drawing and its mask (8-bit PNG of the box size).
typedef ActorCutout = ({PixelBox box, Uint8List maskPng});

/// Paints figures out of a drawing (implemented with OpenCV in `data/`).
abstract interface class ActorRemover {
  /// [drawingJpeg] with the [actors] painted out, as JPEG of the same size: the union of their
  /// masks dilated by [actorMaskDilation] is filled by inpainting ([inpaintRadius]); holes
  /// larger than [bigHoleShare] of the sheet are blended toward the paper colour (the median of
  /// the pixels outside the mask). Pixels outside the dilated mask stay as they are.
  Future<Uint8List> removeActors(
      Uint8List drawingJpeg, List<ActorCutout> actors);
}

/// Actor-free backdrops: a scanned drawing with its characters and props painted out, kept in
/// the library as a [WithoutActors] drawing.
///
/// Made on first request and kept until the source's figures change: the library deletes a
/// drawing's actor-free versions whenever its actors may have changed (see
/// [DrawingLibrary.saveFigures] and [DrawingLibrary.updateFigure]), so the next request makes a
/// fresh one.
final class ActorFreeBackdrops {
  ActorFreeBackdrops(this._library, this._remover);

  final DrawingLibrary _library;
  final ActorRemover _remover;
  final _pending = <DrawingId, Future<Drawing?>>{};

  /// The actor-free version of [source], made now if there is none; null if [source] is
  /// unknown, not a scanned drawing, has no characters or props, or its image is missing.
  Future<Drawing?> forDrawing(DrawingId source) {
    // Concurrent requests for one drawing share one run, so it is made only once.
    // (A block body: whenComplete would wait for a returned future, here the run itself.)
    return _pending[source] ??= _make(source).whenComplete(() {
      _pending.remove(source);
    });
  }

  /// The existing actor-free version of [source], without making one.
  Future<Drawing?> existing(DrawingId source) async {
    for (final drawing in await _library.drawings()) {
      if (drawing.origin == WithoutActors(source)) return drawing;
    }
    return null;
  }

  Future<Drawing?> _make(DrawingId source) async {
    final drawing = await _library.drawing(source);
    if (drawing == null || drawing.origin is! Scanned) return null;
    final actors = [
      for (final figure in await _library.figures(drawing: source))
        if (figure.kind.isActor) figure,
    ];
    if (actors.isEmpty) return null;
    final found = await existing(source);
    if (found != null) return found;
    final jpeg = await _library.drawingBytes(source);
    if (jpeg == null) return null;
    final cutouts = <ActorCutout>[];
    for (final actor in actors) {
      final mask = await _library.maskBytes(actor.id);
      // A figure whose mask file is missing can't be painted out; the rest still are.
      if (mask != null) cutouts.add((box: actor.box, maskPng: mask));
    }
    if (cutouts.isEmpty) return null;
    final painted = await _remover.removeActors(jpeg, cutouts);
    return _library.addDrawing(painted, origin: WithoutActors(source));
  }
}
