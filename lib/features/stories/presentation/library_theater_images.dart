// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

/// [TheaterImages] from the family's library: a `FigureRef` / `DrawingRef` names the
/// drawings module's `FigureId` / `DrawingId` with the same string. Missing ones read as null.
final class LibraryTheaterImages implements TheaterImages {
  const LibraryTheaterImages(this._library);

  final DrawingLibrary _library;

  @override
  Future<Uint8List?> figure(FigureRef figure) =>
      _library.spriteBytes(FigureId(figure.id));

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) =>
      _library.drawingBytes(DrawingId(drawing.id));
}
