// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kritzel_theater/features/resources/resources.dart';

import 'drawing.dart';
import 'drawing_analysis.dart' show AnalysisLimits;
import 'drawing_clouds.dart';
import 'drawing_lights.dart';
import 'figure.dart';
import 'ids.dart';
import 'metadata.dart';

/// What other modules read of the family's library (ADR-0018 Decision 3, review A6 and B5): the
/// drawings and figures with their images and metadata, nothing they could write. `stories`
/// sees the library only through this port; its writes go through their own ports
/// (`BackgroundPlates`, `FlatImages`). Implemented by the library itself (`DrawingLibrary`),
/// reached through `figureCatalogProvider`.
///
/// Bytes of a record whose file is missing read as null (show a placeholder), never as an error.
abstract interface class FigureCatalog {
  /// Emits after every write, so screens can reload.
  Stream<void> get changes;

  /// All drawings, newest first.
  Future<List<Drawing>> drawings();

  Future<Drawing?> drawing(DrawingId id);

  /// The drawing as stored (JPEG).
  Future<Uint8List?> drawingBytes(DrawingId id);

  /// Figures, optionally only of one [drawing], in the order they were saved. Background plates
  /// are listed only [withPlates].
  Future<List<Figure>> figures({DrawingId? drawing, bool withPlates = false});

  Future<Figure?> figure(FigureId id);

  /// The figure's sprite: an RGBA PNG of its box size, or an opaque JPEG for a background
  /// plate.
  Future<Uint8List?> spriteBytes(FigureId id);

  /// Whether the figure has a mask (a cut-out whose mask file exists); false for a background
  /// plate and an unknown id.
  Future<bool> hasMask(FigureId id);

  /// Every tag in use on figures, with how many figures carry it ([countTags]): for
  /// suggestions.
  Future<List<TagCount>> allTags();

  /// The figure's metadata, or null until something is stored for it (or for an unknown id).
  Future<FigureMetadata?> figureMetadata(FigureId id);

  /// The drawing's metadata, or null until something is stored for it (or for an unknown id).
  /// A legacy saved backdrop's flat image has none.
  Future<DrawingMetadata?> drawingMetadata(DrawingId id);

  /// The light sources the AI scan found that a background plate of the drawing still shows
  /// (plan glow-tags, Decision 6: [plateLights]): those of the plate [plate] (its recipe says
  /// which cut-outs it painted out: the automatic plate all of them, a chosen one only its own;
  /// review "Lights & stage" H4), else of the automatic plate; none without a scan record (a
  /// drawing scanned before the light words reads as one without lights), for an unknown
  /// drawing, or for a [plate] that is no plate of it.
  Future<List<DrawingLight>> lights(DrawingId id, {FigureId? plate});

  /// The drawn clouds the AI scan found that a background plate of the drawing still shows
  /// (plan drawn-clouds: [plateClouds], the findings whose kind words name a cloud): those of
  /// the plate [plate] (its recipe says which cut-outs it painted out: the automatic plate all
  /// of them, a chosen one only its own), else of the automatic plate; none without a scan
  /// record, for an unknown drawing, or for a [plate] that is no plate of it.
  Future<List<DrawingCloud>> clouds(DrawingId id, {FigureId? plate});

  /// Every cut-out figure (no background plates) with its metadata and its drawing's, in the
  /// order they were saved: one read for a whole library (plan story-types-b-c, Decision 5; the
  /// writer's pre-selection scores them by their text).
  Future<List<FigureEntry>> figureEntries();

  /// What picture [drawing] already has (ADR-0033, decision 4; plan one-tap-from-anywhere): the
  /// one-tap story asks, and skips the steps a picture needs no more. An unknown drawing has
  /// nothing.
  Future<PictureProgress> progress(DrawingId drawing);
}

/// What a picture already has of the steps that make figures from it (ADR-0033, decision 4):
/// whether the AI looked at it, its cut-out figures and how many of its actors still lack
/// their parts. `drawings` says what is there; the caller decides what to skip.
final class PictureProgress {
  PictureProgress(this.drawing,
      {this.aiLooked = false,
      List<FigureId> figures = const [],
      this.actorsWithoutParts = 0})
      : figures = List.unmodifiable(figures);

  final DrawingId drawing;

  /// A scan record of the picture exists (the AI looked at it).
  final bool aiLooked;

  /// Its cut-out figures in the order they were saved, without background plates.
  final List<FigureId> figures;

  /// Its figures whose parts may be asked for ([isPartsActor]) and that have no parts record.
  final int actorsWithoutParts;

  /// Whether figures were cut out of it.
  bool get isCut => figures.isNotEmpty;
}

/// Whether [figure] is one whose parts and mouth the one-tap chain asks for: a cut-out (not a
/// background plate) that is not fixed scenery and is at least
/// [AnalysisLimits.minPartsLongSide] on its long side.
bool isPartsActor(Figure figure) =>
    !figure.isPlate &&
    figure.defaultRole != DefaultRole.fixed &&
    math.max(figure.box.width, figure.box.height) >=
        AnalysisLimits.minPartsLongSide;

/// A cut-out [figure] with what the library knows of it: its [metadata] and its drawing's
/// ([drawing]); each null until something is stored. Values this version can't read stay in the
/// store (ADR-0026); the entry holds only what it reads.
final class FigureEntry {
  const FigureEntry(this.figure, {this.metadata, this.drawing});

  final Figure figure;
  final FigureMetadata? metadata;
  final DrawingMetadata? drawing;
}
