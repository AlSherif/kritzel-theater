// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'drawing.dart';
import 'figure.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'scenery_layout.dart';

/// The family's library: drawings, the figures cut out of them and scenery layouts, kept on the
/// device. Implemented in `data/` (drift database plus files); screens and tests reach it through
/// `drawingLibraryProvider`.
///
/// Bytes of a record whose file is missing read as null (show a placeholder), never as an error.
/// Invalid input (an unknown id, a box outside its drawing) throws an [ArgumentError]. A
/// figure's suggested role never limits where it is used (ADR-0011): any figure may be placed in
/// a layout.
abstract interface class DrawingLibrary {
  /// Emits after every write, so screens can reload.
  Stream<void> get changes;

  // Drawings.

  /// Stores a cropped drawing ([jpeg], as captured) and its thumbnail. Throws an [ArgumentError]
  /// if [jpeg] is not a readable JPEG image or a [WithoutActors] source is unknown.
  Future<Drawing> addDrawing(Uint8List jpeg,
      {DrawingOrigin origin = const Scanned()});

  /// All drawings, newest first.
  Future<List<Drawing>> drawings();

  Future<Drawing?> drawing(DrawingId id);

  /// The drawing as stored (JPEG).
  Future<Uint8List?> drawingBytes(DrawingId id);

  /// A small version of the drawing (long side at most 512 px) for lists and story cards.
  Future<Uint8List?> thumbnailBytes(DrawingId id);

  /// Deletes the drawing, its figures, the drawings derived from it ([WithoutActors]) with their
  /// figures, and every layout item that showed one of those figures. Unknown ids are ignored.
  Future<void> deleteDrawing(DrawingId id);

  // Figures.

  /// Replaces the figures of [drawing] with [drafts], in this order. A draft with an id keeps
  /// that figure (it must belong to [drawing]); figures without a draft are deleted and removed
  /// from every layout. Each box must lie inside the drawing. Deletes the drawing's actor-free
  /// versions ([WithoutActors]): its masks were rewritten.
  Future<List<Figure>> saveFigures(DrawingId drawing, List<FigureDraft> drafts);

  /// Figures, optionally only of one [drawing] and/or one suggested [role], in the order they
  /// were saved.
  Future<List<Figure>> figures({DrawingId? drawing, SuggestedRole? role});

  Future<Figure?> figure(FigureId id);

  /// The cut-out figure (RGBA PNG of its box size).
  Future<Uint8List?> spriteBytes(FigureId id);

  /// The figure's mask (8-bit alpha PNG of its box size).
  Future<Uint8List?> maskBytes(FigureId id);

  /// Changes a figure's fields ([Figure.withChanges]); layouts are never touched. Changing
  /// whether it is an actor ([SuggestedRole.isActor]) deletes its drawing's actor-free versions.
  /// Throws an [ArgumentError] for an unknown id.
  Future<Figure> updateFigure(FigureId id,
      {SuggestedRole? role,
      String? name,
      bool? speaks,
      FigureOrientation? orientation});

  /// Deletes the figure and its files and removes it from every layout; deleting an actor
  /// ([SuggestedRole.isActor]) also deletes its drawing's actor-free versions. Unknown ids are
  /// ignored.
  Future<void> deleteFigure(FigureId id);

  // Scenery layouts.

  /// Stores a layout: a new one without [id], or replaces the layout with [id] (keeping its
  /// creation time). Every item must refer to an existing figure, whatever its suggested role.
  Future<SceneryLayout> saveLayout({
    LayoutId? id,
    String? name,
    required LayoutFill fill,
    required List<LayoutItem> items,
  });

  /// All layouts, newest first.
  Future<List<SceneryLayout>> layouts();

  Future<SceneryLayout?> layout(LayoutId id);

  /// Unknown ids are ignored.
  Future<void> deleteLayout(LayoutId id);

  // Everything.

  /// Deletes every drawing, figure, layout and file of the library.
  Future<void> deleteAll();
}
