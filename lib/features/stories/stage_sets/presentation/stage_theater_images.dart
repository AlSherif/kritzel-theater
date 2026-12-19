// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

import '../domain/stage_set_library.dart';

/// [TheaterImages] from the family's library: a `FigureRef` names the drawings module's
/// `FigureId` with the same string, and a sprite comes with its figure's orientation
/// ([spriteOrientation]). A `DrawingRef` is first looked up as a stage set's flat image (stored,
/// or one of the in-memory [previews]), then as a drawings `DrawingId`. Missing ones read as
/// null.
///
/// A drawing's main colours ([palette], for the stage effects) are those given in [palettes]
/// (a resolved screen's flat image: its plate's drawing's colours), else the colours the
/// drawings library measured for the drawing; none for a paper screen or an unmeasured drawing.
final class StageTheaterImages implements TheaterImages {
  const StageTheaterImages(this._library, this._stageSets,
      {Map<String, Uint8List> previews = const {},
      Map<DrawingRef, List<int>> palettes = const {}})
      : _previews = previews,
        _palettes = palettes;

  final FigureCatalog _library;
  final StageSetLibrary _stageSets;
  final Map<String, Uint8List> _previews;
  final Map<DrawingRef, List<int>> _palettes;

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
  Future<Uint8List?> drawing(DrawingRef drawing) async =>
      await _stageSets.flatBytes(FlatId(drawing.id)) ??
      _previews[drawing.id] ??
      await _library.drawingBytes(DrawingId(drawing.id));

  @override
  Future<List<int>?> palette(DrawingRef drawing) async =>
      _palettes[drawing] ??
      await drawingColours(_library, DrawingId(drawing.id));
}

/// The main colours (ARGB, most important first) the drawings library measured for [drawing];
/// null when it has none.
Future<List<int>?> drawingColours(
    FigureCatalog library, DrawingId drawing) async {
  final measured = (await library.drawingMetadata(drawing))?.measured;
  return measured == null ? null : [for (final c in measured.colours) c.argb];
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
