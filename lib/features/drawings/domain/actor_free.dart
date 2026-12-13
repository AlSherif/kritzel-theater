// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'figure.dart';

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
