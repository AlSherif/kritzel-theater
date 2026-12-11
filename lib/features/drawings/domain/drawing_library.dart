// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'background_plates.dart';
import 'drawing.dart';
import 'figure.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'metadata.dart';
import 'saved_backdrop.dart';
import 'scenery_layout.dart';
import 'tags.dart';

/// The family's library: drawings, the figures cut out of them and saved backdrops, kept on the
/// device. Implemented in `data/` (drift database plus files); screens and tests reach it through
/// `drawingLibraryProvider`.
///
/// Bytes of a record whose file is missing read as null (show a placeholder), never as an error.
/// Invalid input (an unknown id, a box outside its drawing) throws an [ArgumentError]. A
/// figure's suggested role never limits where it is used (ADR-0011): any figure may be placed in
/// a backdrop.
abstract interface class DrawingLibrary {
  /// Emits after every write, so screens can reload.
  Stream<void> get changes;

  // Drawings.

  /// Stores a cropped drawing ([jpeg], as captured), its thumbnail and, where measuring is set
  /// up, its measurement (a failed measurement is left for the background measuring at the next start). Throws an [ArgumentError]
  /// if [jpeg] is not a readable JPEG image, a [WithoutActors] source is unknown or [origin] is
  /// a [BackdropImage] (use [storeFlatImage]).
  Future<Drawing> addDrawing(Uint8List jpeg,
      {DrawingOrigin origin = const Scanned()});

  /// All drawings, newest first.
  Future<List<Drawing>> drawings();

  Future<Drawing?> drawing(DrawingId id);

  /// The drawing as stored (JPEG).
  Future<Uint8List?> drawingBytes(DrawingId id);

  /// A small version of the drawing (long side at most 512 px) for lists and story cards.
  Future<Uint8List?> thumbnailBytes(DrawingId id);

  /// Deletes the drawing, its figures (its background plates included), the drawings derived from it ([WithoutActors]) with their
  /// figures, the saved backdrops based on it ([DrawingBase]) with their flat images, and every
  /// backdrop item that showed one of those figures (without re-rendering). Unknown ids are
  /// ignored.
  Future<void> deleteDrawing(DrawingId id);

  // Figures.

  /// Replaces the cut-outs of [drawing] with [drafts], in this order; its background plates
  /// ([Figure.plate]) stay as they are. A draft with an id keeps
  /// that figure (it must belong to [drawing]); figures without a draft are deleted and removed
  /// from every backdrop's items. Each box must lie inside the drawing. Deletes the drawing's actor-free
  /// versions ([WithoutActors]): its masks were rewritten. A kept figure keeps its tags and
  /// metadata description; its measured look becomes the draft's [FigureDraft.measured] (none:
  /// measured in the background at the next start).
  Future<List<Figure>> saveFigures(DrawingId drawing, List<FigureDraft> drafts);

  /// Appends [drafts] as new figures of [drawing] ("Cut more from this image"), in this order,
  /// measured like [saveFigures]. Every draft is new (no [FigureDraft.id]) and its box lies
  /// inside the drawing; the existing figures, their tags and metadata and the backdrops stay
  /// untouched. Deletes the drawing's actor-free versions ([WithoutActors]) like [saveFigures].
  /// Throws an [ArgumentError] otherwise or for an unknown drawing.
  Future<List<Figure>> addFigures(DrawingId drawing, List<FigureDraft> drafts);

  /// Stores a background plate of the scanned [drawing] (ADR-0015): [jpeg], an opaque JPEG of
  /// the drawing's size, made by [recipe]. A new plate gets a new id; with [replace] the sprite
  /// and recipe of that plate of [drawing] are replaced and its id, name, tags and description
  /// kept. A drawing has at most one [AllCutOutsRemoved] plate: storing one without [replace]
  /// replaces the existing one. Its box is the whole drawing, its view `none`; it is measured
  /// like a figure whose pixels are all opaque (where measuring is set up; otherwise in the
  /// background). Throws an [ArgumentError] for an unknown or not scanned drawing, a [jpeg] that
  /// is not a JPEG of the drawing's size, a [replace] that is not a plate of [drawing], or a
  /// [ChosenRemoved] recipe for the automatic plate.
  Future<Figure> storePlate(
      DrawingId drawing, Uint8List jpeg, PlateRecipe recipe,
      {FigureId? replace});

  /// Figures, optionally only of one [drawing] and/or one suggested [role], in the order they
  /// were saved. Background plates are listed only [withPlates].
  Future<List<Figure>> figures(
      {DrawingId? drawing, SuggestedRole? role, bool withPlates = false});

  Future<Figure?> figure(FigureId id);

  /// The figure's sprite: an RGBA PNG of its box size, or an opaque JPEG for a background
  /// plate.
  Future<Uint8List?> spriteBytes(FigureId id);

  /// The figure's mask (8-bit alpha PNG of its box size); null for a background plate.
  Future<Uint8List?> maskBytes(FigureId id);

  /// Changes a figure's fields ([Figure.withChanges]); backdrops are never touched. Changing
  /// whether it is an actor ([SuggestedRole.isActor]) deletes its drawing's actor-free versions.
  /// Throws an [ArgumentError] for an unknown id, and for a role, speech or orientation change of
  /// a background plate (only its name changes).
  Future<Figure> updateFigure(FigureId id,
      {SuggestedRole? role,
      String? name,
      bool? speaks,
      FigureOrientation? orientation});

  /// Deletes the figure, its tags and its files and removes it from every backdrop's items (flat images
  /// stay as they are: a snapshot); deleting an actor
  /// ([SuggestedRole.isActor]) also deletes its drawing's actor-free versions. Unknown ids are
  /// ignored. Throws an [ArgumentError] for a drawing's automatic background plate
  /// ([AllCutOutsRemoved]), which goes only with its drawing.
  Future<void> deleteFigure(FigureId id);

  // Saved backdrops (ADR-0013).

  /// Stores a backdrop's recipe: a new one without [id] (every item gets a new id, so a copied
  /// recipe never shares ids with its source), or replaces the recipe of the backdrop with [id]
  /// (keeping its creation time and its items' ids; its flat image is deleted, the next
  /// [BackdropFlats.flatImage] renders a new one). Every item must refer to an existing figure,
  /// whatever its suggested role; a [DrawingBase] must name a scanned drawing, and its choices
  /// only that drawing's figures. Throws an [ArgumentError] otherwise or for an unknown [id].
  Future<SavedBackdrop> saveBackdrop({
    BackdropId? id,
    String? name,
    required BackdropBase base,
    required List<LayoutItem> items,
  });

  /// Renames a backdrop; its recipe and flat image stay. Throws an [ArgumentError] for an
  /// unknown id.
  Future<SavedBackdrop> renameBackdrop(BackdropId id, String? name);

  /// All saved backdrops, newest first.
  Future<List<SavedBackdrop>> backdrops();

  Future<SavedBackdrop?> backdrop(BackdropId id);

  /// Stores [jpeg] as the flat image of backdrop [id] (a drawing with the origin
  /// [BackdropImage]) and deletes the previous one, but only if the recipe is still the one of
  /// [recipeOf] ([SavedBackdrop.updatedAt]); null (nothing stored) if it changed or the
  /// backdrop is gone. Throws an [ArgumentError] if [jpeg] is not a readable JPEG image.
  Future<Drawing?> storeFlatImage(BackdropId id, Uint8List jpeg,
      {required DateTime recipeOf});

  /// Deletes the backdrop, its tags and its flat image. Unknown ids are ignored.
  Future<void> deleteBackdrop(BackdropId id);

  // Tags: the family's words for organising, never sent anywhere.

  /// Replaces the tags of figure [id] with [tags] (normalized, [normalizeTags]). Throws an
  /// [ArgumentError] for an unknown id.
  Future<Figure> setFigureTags(FigureId id, List<String> tags);

  /// Replaces the tags of backdrop [id] with [tags] (normalized, [normalizeTags]); its recipe,
  /// [SavedBackdrop.updatedAt] and flat image stay. Throws an [ArgumentError] for an unknown id.
  Future<SavedBackdrop> setBackdropTags(BackdropId id, List<String> tags);

  /// Every tag in use on figures and saved backdrops, with how many items carry it
  /// ([countTags]): for suggestions.
  Future<List<TagCount>> allTags();

  // Metadata (ADR-0014): describes, never acted on. The measured look is written only by the
  // library itself (at save, at add and in the background); descriptions come with M3.

  /// The figure's metadata, or null until something is stored for it (or for an unknown id).
  Future<FigureMetadata?> figureMetadata(FigureId id);

  /// The drawing's metadata, or null until something is stored for it (or for an unknown id).
  /// A saved backdrop's flat image has none.
  Future<DrawingMetadata?> drawingMetadata(DrawingId id);

  // Everything.

  /// Deletes every drawing, figure, backdrop and file of the library.
  Future<void> deleteAll();
}
