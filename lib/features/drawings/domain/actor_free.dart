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

/// A hole (connected part of the dilated mask) whose distance-transform maximum is at most this
/// many drawing pixels is thin (a stroke, a narrow figure) and inpainted; a larger one is filled
/// patch by patch from its surroundings (ADR-0015).
const thinHoleDepth = 6.0;

/// One figure to paint out: its box in the drawing and its mask (8-bit PNG of the box size).
typedef ActorCutout = ({PixelBox box, Uint8List maskPng});

/// Paints figures out of a drawing (implemented with OpenCV in `data/`).
abstract interface class ActorRemover {
  /// [drawingJpeg] with the [actors] painted out, as JPEG of the same size: the union of their
  /// masks dilated by [actorMaskDilation] is filled from the surrounding pixels; no colour is
  /// assumed. A thin hole ([thinHoleDepth]) is inpainted ([inpaintRadius]), so lines and
  /// colours continue across it; a larger one is filled patch by patch with the best-matching
  /// pixels around it, so colours and patterns run through it. Inside every hole the copied
  /// texture is then faded toward the smooth colour of the surroundings, so copied line snippets
  /// don't stand out. Pixels outside the dilated mask stay as they are; the result is
  /// deterministic.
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
    if (!(await _library.figures(drawing: source))
        .any((figure) => figure.role.isActor)) {
      return null;
    }
    final found = await existing(source);
    if (found != null) return found;
    final jpeg = await _library.drawingBytes(source);
    if (jpeg == null) return null;
    // The figures may change while the slow inpainting runs (the review saves): then the
    // result is dropped and made again from the new figures.
    for (var attempt = 0; attempt < 3; attempt++) {
      final cutouts = await _cutouts(source);
      if (cutouts.isEmpty) return null;
      final painted = await _remover.removeActors(jpeg, cutouts);
      if (!_sameCutouts(cutouts, await _cutouts(source))) continue;
      return _library.addDrawing(painted, origin: WithoutActors(source));
    }
    return null;
  }

  /// The actors of [source] that can be painted out (and so placed in its original setup):
  /// those whose mask file exists.
  Future<List<ActorCutout>> _cutouts(DrawingId source) async {
    final cutouts = <ActorCutout>[];
    for (final figure in await _library.figures(drawing: source)) {
      if (!figure.role.isActor) continue;
      final mask = await _library.maskBytes(figure.id);
      if (mask != null) cutouts.add((box: figure.box, maskPng: mask));
    }
    return cutouts;
  }

  static bool _sameCutouts(List<ActorCutout> a, List<ActorCutout> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].box != b[i].box) return false;
      final x = a[i].maskPng, y = b[i].maskPng;
      if (x.length != y.length) return false;
      for (var j = 0; j < x.length; j++) {
        if (x[j] != y[j]) return false;
      }
    }
    return true;
  }
}
