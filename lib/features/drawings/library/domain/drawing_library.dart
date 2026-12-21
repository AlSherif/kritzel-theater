// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/resources/resources.dart';

import 'background_plates.dart';
import 'drawing.dart';
import 'drawing_analysis.dart';
import 'figure.dart';
import 'figure_catalog.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'metadata.dart';
import 'stored_analysis.dart';

/// The family's library: drawings and the figures cut out of them (background plates
/// included), kept on the device. Implemented in `data/` (drift database plus files); screens and tests reach it through
/// `drawingLibraryProvider`. Its reads are the [FigureCatalog] other modules get; the writes
/// stay inside `drawings`.
///
/// Bytes of a record whose file is missing read as null (show a placeholder), never as an error.
/// Invalid input (an unknown id, a box outside its drawing) throws an [ArgumentError]. A
/// figure's default role never limits where it is used: any figure may be placed in a stage set,
/// where it starts with that role (ADR-0015 as amended 2026-12-11).
abstract interface class DrawingLibrary implements FigureCatalog {
  // Drawings.

  /// Stores a cropped drawing ([jpeg], as captured), its thumbnail and, where measuring is set
  /// up, its measurement (a failed measurement is left for the background measuring at the next start). Throws an [ArgumentError]
  /// if [jpeg] is not a readable JPEG image or [origin] is a [WithoutActors] or [BackdropImage]
  /// (only M2.5 had those).
  Future<Drawing> addDrawing(Uint8List jpeg,
      {DrawingOrigin origin = const Scanned()});

  /// A small version of the drawing (long side at most 512 px) for lists and story cards.
  Future<Uint8List?> thumbnailBytes(DrawingId id);

  /// Deletes the drawing, its figures (its background plates included), the drawings derived
  /// from it ([WithoutActors]) with their figures, and the legacy saved backdrops based on it
  /// with their flat images. Stage sets that show its figures are not touched (they skip missing
  /// figures). Unknown ids are ignored.
  Future<void> deleteDrawing(DrawingId id);

  // Figures.

  /// Replaces the cut-outs of [drawing] with [drafts], in this order; its background plates
  /// ([Figure.plate]) stay as they are. A draft with an id keeps
  /// that figure (it must belong to [drawing]); figures without a draft are deleted. Each box must lie inside the drawing. A kept figure keeps its tags and
  /// metadata description; its measured look becomes the draft's [FigureDraft.measured] (none:
  /// measured in the background at the next start). The family's marks
  /// ([Figure.familyEdited]) are the draft's [FigureDraft.familyEdited]; a kept figure also keeps
  /// its own and gets one for every field whose value the draft changes. The "found by the AI"
  /// mark ([Figure.foundByAi]) is the draft's; a kept figure keeps its own.
  Future<List<Figure>> saveFigures(DrawingId drawing, List<FigureDraft> drafts);

  /// Appends [drafts] as new figures of [drawing] ("Cut more from this image"), in this order,
  /// measured like [saveFigures]. Every draft is new (no [FigureDraft.id]) and its box lies
  /// inside the drawing; the existing figures, their tags and metadata stay untouched.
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

  /// The figure's mask (8-bit alpha PNG of its box size); null for a background plate.
  Future<Uint8List?> maskBytes(FigureId id);

  /// Changes a figure's fields ([Figure.withChanges]). [byFamily] (the family's edits in the
  /// figure sheet) marks every field whose value changes as set by the family
  /// ([Figure.familyEdited]): the AI scan never overwrites it. Throws an [ArgumentError] for an
  /// unknown id, and for a default role, "makes sounds" or orientation change of a background
  /// plate (only its name changes).
  Future<Figure> updateFigure(FigureId id,
      {DefaultRole? defaultRole,
      String? name,
      bool? makesSounds,
      FigureOrientation? orientation,
      bool byFamily = true});

  /// Deletes the figure, its tags and its files (stage sets that show it skip it). Unknown ids
  /// are ignored. Throws an [ArgumentError] for a drawing's automatic background plate
  /// ([AllCutOutsRemoved]), which goes only with its drawing.
  Future<void> deleteFigure(FigureId id);

  /// "Not a figure: back to the background" (plan exploration-fixes, Decision 1): deletes the
  /// figure as [deleteFigure] does and, in the same transaction, records its matched finding as
  /// rejected in its drawing's scan record ([AppliedAnalysis.rejected]), so it is never offered
  /// again for that analysis. Unknown ids are ignored. Throws an [ArgumentError] for the
  /// automatic plate and for a figure not matched to a finding (those go through
  /// [deleteFigure]), and a [StateError] when the scan record was written by a newer app
  /// version (architecture review A8); nothing is deleted then.
  Future<void> putBackIntoBackground(FigureId id);

  // Tags: the family's words for organising, never sent anywhere.

  /// Replaces the tags of figure [id] with [tags] (normalized, [normalizeTags]). Throws an
  /// [ArgumentError] for an unknown id.
  Future<Figure> setFigureTags(FigureId id, List<String> tags);

  // Metadata (ADR-0014): describes, never acted on. The measured look is written only by the
  // library itself (at save, at add and in the background); descriptions by the AI scan and the
  // family.

  /// Stores the figure's [description]. [byFamily] (the family's edit) marks every field whose
  /// value changes as the family's ([FigureDescription.editedByFamily]); otherwise (the AI)
  /// only the fields the family hasn't changed are written ([FigureDescription.mergedWith]).
  /// Throws an [ArgumentError] for an unknown id, and a [StateError] when the stored
  /// description was written by a newer app version ([figureMetadata] reads what it understands
  /// of it, ADR-0026): it is left as it is, since writing would replace the fields this version
  /// can't read.
  Future<FigureDescription> setFigureDescription(
      FigureId id, FigureDescription description,
      {bool byFamily = true});

  /// Stores the drawing's [description], like [setFigureDescription].
  Future<DrawingDescription> setDrawingDescription(
      DrawingId id, DrawingDescription description,
      {bool byFamily = true});

  // The AI scan's record (ADR-0017 as amended by plan ai-scan).

  /// The drawing's scan record, or null if it was never analysed (an unknown id, or a record
  /// this app can't read, reads as none).
  Future<StoredAnalysis?> analysis(DrawingId id);

  /// Stores [analysis] of [drawing] (made at [analysedAt], default now) as its scan record,
  /// replacing an earlier one, and applies it in one transaction: the drawing's description, and
  /// for each of its figures (plates included) matched to a finding by box ([matchFindings])
  /// the name, default role, "makes sounds", orientation (not on a plate) and description. A
  /// field the family set itself is never overwritten (a name also when it is still the name
  /// the previous analysis set); a value the AI left out changes nothing. The record keeps,
  /// per changed field, the value before and the AI's, and the findings left unmatched. Throws
  /// an [ArgumentError] for an unknown drawing, and a [StateError] when its scan record was
  /// written by a newer app version (it is left as it is; architecture review A8).
  Future<StoredAnalysis> applyAnalysis(
      DrawingId drawing, DrawingAnalysis analysis,
      {DateTime? analysedAt});

  /// Whether an analysis of [drawing] could be stored now: false when its scan record was
  /// written by a newer app version ([applyAnalysis] would refuse it). Asked before a paid send,
  /// so nothing is paid for that can't be kept (architecture review A8).
  Future<bool> canStoreAnalysis(DrawingId drawing);

  /// Applies the stored record of [drawing] to the figures of [matches] (figure → finding
  /// index), as [applyAnalysis] does: for figures saved after the analysis (the review of new
  /// photos matches them before the family sees them). A figure the record already lists, a
  /// finding already matched or out of range, and a figure of another drawing are left out.
  /// Returns the updated record, or null if the drawing has none.
  Future<StoredAnalysis?> applyAnalysisTo(
      DrawingId drawing, Map<FigureId, int> matches);

  // Parts (plan figure-parts): asked for one figure at a time, only when the family asks.

  /// The figure's parts record, or null if its parts were never asked for (an unknown id, or a
  /// record this app can't read, reads as none).
  Future<StoredParts?> partsRecord(FigureId id);

  /// Stores [parts] of figure [id] (asked at [analysedAt], default now) as its parts record,
  /// replacing an earlier one, and writes them as the parts of its description, as the AI's, in
  /// one transaction. A run is always asked for, so it replaces the parts the family changed
  /// too; the record keeps the parts before ([StoredParts.firstBefore]) for the undo. The other
  /// fields of the description stay. Throws an [ArgumentError] for an unknown id or a
  /// background plate, and a [StateError] when the stored description or the parts record was
  /// written by a newer app version (both are left as they are, like [setFigureDescription]).
  Future<StoredParts> applyParts(FigureId id, FigureParts parts,
      {DateTime? analysedAt});

  /// Whether parts of figure [id] could be stored now: false when its description or its parts
  /// record was written by a newer app version ([applyParts] would refuse them). Asked before
  /// a paid send.
  Future<bool> canStoreParts(FigureId id);

  // Assessments (plan ask-the-ai-again): one figure asked again, only when the family asks.

  /// The figure's assessment record, or null if it was never asked again (an unknown id, or a
  /// record this app can't read, reads as none).
  Future<StoredAssessment?> assessmentRecord(FigureId id);

  /// Stores [assessment] of figure [id] (answered at [assessedAt], default now) as its
  /// assessment record, replacing an earlier one, and applies it in one transaction by the scan's
  /// rules ([applyAnalysis]): the name, default role, "makes sounds", orientation and description
  /// fields the family didn't set (the family's name always stays; a value the AI left out
  /// changes nothing). The record keeps, per changed field, the value before and the AI's; a
  /// field that still held the AI's last value ([latestApplied]: the scan's or an earlier
  /// assessment's) keeps the value from before the AI as its "before". A description written by
  /// a newer app version is left as it is (as by [applyAnalysis]). Throws an [ArgumentError] for
  /// an unknown id or a background plate, and a [StateError] when the assessment record was
  /// written by a newer app version (it is left as it is).
  Future<StoredAssessment> applyFigureAssessment(
      FigureId id, FigureAssessment assessment,
      {DateTime? assessedAt});

  /// Whether an assessment of figure [id] could be stored now: false when its assessment record
  /// was written by a newer app version ([applyFigureAssessment] would refuse it). Asked before
  /// a paid send.
  Future<bool> canStoreAssessment(FigureId id);

  // Everything.

  /// Deletes every drawing, figure, legacy backdrop and file of the library.
  Future<void> deleteAll();
}
