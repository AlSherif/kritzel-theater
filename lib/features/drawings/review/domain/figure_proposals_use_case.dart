// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import '../../library/library_model.dart';
import 'cut_assist.dart';
import 'review.dart';
import 'review_ports.dart';
import 'segmenter.dart';

/// What a review round does with the drawing's figures.
enum ReviewMode {
  /// "Edit cut-outs": the saved figures are edited (or found, if none are saved); save
  /// replaces them.
  edit,

  /// "Cut more from this image": the saved figures are shown as references outside the
  /// session; fresh candidates (without those matching a saved figure) are edited and save
  /// adds them.
  more,
}

/// A drawing made ready for finding and cutting figures ([FigureProposals.prepare]).
final class PreparedDrawing {
  const PreparedDrawing(
      {required this.bytes, required this.image, required this.saved});

  /// The drawing as stored.
  final Uint8List bytes;

  /// The working image; masks have its size.
  final ReviewImage image;

  /// The drawing's saved figures, in the library's order.
  final List<Figure> saved;
}

/// What [FigureProposals.saveFigures] stored.
final class SavedFigures {
  const SavedFigures(this.figures);

  /// The figures stored (in "Cut more" only the new ones), in the order given; a figure whose
  /// mask was empty is left out.
  final List<Figure> figures;

  /// How many figures were stored.
  int get count => figures.length;
}

/// Finding figures in a drawing and saving them, as a use case (ADR-0002 amendment, ADR-0017
/// amendment "The scan's steps are use cases"): the drawing prepared ([prepare]), its saved
/// figures at the working size ([savedFigures]), fresh proposals ([proposeFigures]: the
/// segmenter's candidates, the figures already there left out, the cut assist with the stored
/// AI scan and the on-device model, the fallback without the model), and the save
/// ([saveFigures]: cut out at the drawing's size, stored, the AI's values applied, the
/// automatic background plate refreshed). Masks always come from the device; nothing is
/// logged.
///
/// `ReviewController` calls it for its load, "Find figures again" and save (its editing
/// session, tools and notes stay there); the one-tap chain (plan one-tap-story) calls it
/// without a screen.
final class FigureProposals {
  const FigureProposals({
    required DrawingLibrary library,
    required Segmenter segmenter,
    required FigureCutter cutter,
    FigureModel model = noFigureModel,
    Duration modelTimeout = CutAssistRules.modelTimeout,
    BackgroundPlates? plates,
  })  : _library = library,
        _segmenter = segmenter,
        _cutter = cutter,
        _model = model,
        _modelTimeout = modelTimeout,
        _plates = plates;

  final DrawingLibrary _library;
  final Segmenter _segmenter;
  final FigureCutter _cutter;

  /// The cut assist's on-device model (plan cut-out-fix); never available by default.
  final FigureModel _model;

  /// How long the model has per drawing ([CutAssistRules.modelTimeout]; a device test on a
  /// stalling emulator gives it longer, so it judges the model's cuts, not the fallback's).
  final Duration _modelTimeout;

  /// Re-renders the drawing's automatic background plate after a save (ADR-0015); null: not
  /// done (tests).
  final BackgroundPlates? _plates;

  /// [drawing]'s stored image, its working image and its saved figures. Throws when the file
  /// is missing or can't be read.
  Future<PreparedDrawing> prepare(Drawing drawing) async {
    final bytes = await _library.drawingBytes(drawing.id);
    if (bytes == null) throw StateError('missing drawing file');
    final image = await _cutter.prepare(bytes);
    final saved = await _library.figures(drawing: drawing.id);
    return PreparedDrawing(bytes: bytes, image: image, saved: saved);
  }

  /// The [prepared] drawing's saved figures at the working size, with keys from 0. A missing
  /// mask file is rebuilt from the sprite's alpha; a figure that can't be read throws (leaving
  /// it out would delete it on save).
  Future<List<ReviewFigure>> savedFigures(
      Drawing drawing, PreparedDrawing prepared) async {
    final image = prepared.image;
    final figures = <ReviewFigure>[];
    for (final figure in prepared.saved) {
      final png = await _library.maskBytes(figure.id) ??
          await _library.spriteBytes(figure.id);
      if (png == null) throw StateError('missing figure files');
      final mask = await _cutter.readMask(png);
      if (mask.width != figure.box.width || mask.height != figure.box.height) {
        throw StateError('figure mask of the wrong size');
      }
      figures.add(reviewFigureFromSaved(figures.length, figure, mask,
          drawingWidth: drawing.widthPx,
          drawingHeight: drawing.heightPx,
          width: image.width,
          height: image.height));
    }
    return figures;
  }

  /// Fresh figure proposals for the [prepared] drawing, keys from [firstKey]: the segmenter's
  /// candidates without those matching one of [references] (the saved figures shown beside in
  /// "Cut more"), with the data of the [previous] figure each one matches ("Find figures
  /// again"), then the drawing's stored AI scan for the findings no figure shows (the cut
  /// assist, [assistCut], with the on-device model; on its failure the figures take the AI's
  /// names as before, [withFindings]). With [aiFoundOnly] only the figures showing one of the
  /// AI's findings. Returns null, once the running step ends, when [cancelled] says so (the
  /// model's run stops at its next step). Throws when the segmenter fails.
  Future<List<ReviewFigure>?> proposeFigures(
    Drawing drawing,
    PreparedDrawing prepared, {
    int firstKey = 0,
    List<ReviewFigure> references = const [],
    List<ReviewFigure>? previous,
    bool aiFoundOnly = false,
    bool Function()? cancelled,
  }) async {
    bool stop() => cancelled?.call() ?? false;
    final image = prepared.image;
    final candidates = await _segmenter.segment(prepared.bytes);
    if (stop()) return null;
    var fresh = withoutExisting(
        figuresFromCandidates(candidates,
            drawingWidth: drawing.widthPx,
            drawingHeight: drawing.heightPx,
            width: image.width,
            height: image.height,
            firstKey: firstKey),
        references);
    if (previous != null) fresh = carryOver(fresh, previous);
    final proposed = await _withAnalysis(drawing, fresh, image, references,
        cancelled: cancelled);
    if (stop()) return null;
    return aiFoundOnly
        ? [
            for (final f in proposed)
              if (f.ai != null) f
          ]
        : proposed;
  }

  /// [fresh] figures with the drawing's stored analysis, for the findings no saved figure was
  /// matched to: the cut assist (plan ai-cut-assist, [assistCut]; with the on-device model when
  /// it is in the build, plan cut-out-fix) joins pieces of one finding, splits figures holding
  /// findings, gives the AI's names and roles to the figures matching a finding (plan ai-scan)
  /// and cuts the findings no figure shows inside their boxes; [references] are the saved
  /// figures shown besides. Without an analysis the figures stay as they are.
  Future<List<ReviewFigure>> _withAnalysis(
      Drawing drawing,
      List<ReviewFigure> fresh,
      ReviewImage image,
      List<ReviewFigure> references,
      {bool Function()? cancelled}) async {
    final record = await _library.analysis(drawing.id);
    if (record == null || record.unmatchedFindings.isEmpty) return fresh;
    try {
      return await assistCut(
          fresh, record.analysis.figures, record.unmatchedFindings,
          image: image,
          cutter: _cutter,
          others: references,
          model: _model,
          modelTimeout: _modelTimeout,
          cancelled: cancelled);
    } on Object {
      // The assist only adds to the review: if a split or a cut fails, the figures found on
      // the device take the AI's names as before (no details logged: they could describe the
      // drawing).
      return withFindings(
          fresh, record.analysis.figures, record.unmatchedFindings,
          width: image.width, height: image.height);
    }
  }

  /// Saves [figures] of [drawing] ([bytes]: the drawing as stored) to the library: sprites and
  /// masks at the drawing's size, names, orientation and default roles. In [ReviewMode.edit]
  /// they replace the drawing's figures, in [ReviewMode.more] they are added (none: nothing is
  /// stored). The AI's values go in through the library, which records them (plan ai-scan).
  /// Then the drawing's automatic background plate is re-rendered in the background. Throws
  /// when the cut or the store fails.
  Future<SavedFigures> saveFigures(
      Drawing drawing, Uint8List bytes, List<ReviewFigure> figures,
      {required ReviewMode mode}) async {
    final cuts = await _cutter.cutOut(bytes, [for (final f in figures) f.mask]);
    final kept = [
      for (var i = 0; i < figures.length; i++)
        if (cuts[i] case final cut?) (figures[i], cut),
    ];
    final drafts = [
      for (final (figure, cut) in kept) draftOf(figure, cut),
    ];
    final changed = mode == ReviewMode.edit || drafts.isNotEmpty;
    final List<Figure> stored;
    if (mode == ReviewMode.more) {
      stored = drafts.isEmpty
          ? const []
          : await _library.addFigures(drawing.id, drafts);
    } else {
      stored = await _library.saveFigures(drawing.id, drafts);
    }
    final matches = {
      for (final (i, (figure, _)) in kept.indexed)
        if (figure.ai case final ai?) stored[i].id: ai.finding,
    };
    if (matches.isNotEmpty) {
      await _library.applyAnalysisTo(drawing.id, matches);
    }
    if (_plates case final plates? when changed) {
      // Not awaited: the plate follows in the background; a failure is left to the backfill.
      // A cut-out the review took away shows again on the plates made on request that had
      // painted it out (ADR-0034).
      unawaited(plates
          .refresh(drawing.id)
          .then((_) => plates.forgetGone(drawing.id))
          .then((_) {}, onError: (_) {}));
    }
    return SavedFigures(stored);
  }
}
