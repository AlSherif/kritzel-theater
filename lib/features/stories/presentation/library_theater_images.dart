// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

/// [TheaterImages] from the family's library: a `FigureRef` / `DrawingRef` names the
/// drawings module's `FigureId` / `DrawingId` with the same string; a sprite comes with its
/// figure's orientation ([spriteOrientation]). Missing ones read as null.
final class LibraryTheaterImages implements TheaterImages {
  const LibraryTheaterImages(this._library);

  final DrawingLibrary _library;

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
    final id = FigureId(figure.id);
    final bytes = await _library.spriteBytes(id);
    if (bytes == null) return null;
    final found = await _library.figure(id);
    return FigureImage(bytes,
        orientation: found == null
            ? SpriteOrientation.sideRight
            : spriteOrientation(found.orientation));
  }

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) =>
      _library.drawingBytes(DrawingId(drawing.id));
}

/// A figure's orientation as the theater's sprite orientation (ADR-0012).
SpriteOrientation spriteOrientation(FigureOrientation orientation) =>
    SpriteOrientation(
      switch (orientation.view) {
        FigureView.side => SpriteView.side,
        FigureView.top => SpriteView.top,
        FigureView.front => SpriteView.front,
        FigureView.none => SpriteView.none,
      },
      orientation.headingDeg,
    );

/// A wanted look on stage as the script's facing.
Facing scriptFacing(StageFacing facing) =>
    facing == StageFacing.left ? Facing.left : Facing.right;
