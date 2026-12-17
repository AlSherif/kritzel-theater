// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/background_plates.dart';
import '../domain/cut_assist.dart';
import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/mask.dart';
import '../domain/mask_ops.dart';
import '../domain/review.dart';
import '../domain/review_ports.dart';
import '../domain/segmenter.dart';

/// The review's tools; one is active at a time.
enum ReviewTool {
  select,
  cut,
  brushAdd,
  brushErase,
  lassoAdd,
  lassoSubtract,
  lassoNew,

  /// "Tap figures": one tap per figure, then "Separate" splits figures holding two or more.
  tapFigures,

  /// "Copy in" ("Cut more from this image"): a tapped existing figure becomes a new figure with
  /// the same mask.
  copyIn;

  /// Whether a tap (not a stroke) is the tool's input.
  bool get takesTaps => this == select || this == tapFigures || this == copyIn;

  bool get isBrush => this == brushAdd || this == brushErase;
  bool get isLasso =>
      this == lassoAdd || this == lassoSubtract || this == lassoNew;
}

/// Brush sizes: radius on the screen in logical pixels (so zooming in gives finer strokes).
enum BrushSize {
  small(6),
  medium(14),
  large(28);

  const BrushSize(this.screenRadius);
  final double screenRadius;
}

enum ReviewPhase { loading, editing, busy, failed }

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

/// What the hint line says besides the tool's own hint.
enum ReviewNote {
  selectOne,
  selectTwo,
  cutMissed,
  seedsMissed,
  noChange,
  saveFailed,

  /// Removed parts were kept as new figures ([ReviewController.keptParts] of them).
  keptParts,

  /// "Copy in" was tapped where no existing figure is.
  copyMissed,

  /// "Separate" made [ReviewController.separatedParts] figures (usability review U10).
  separated,
}

/// The state of the review of one drawing: loading (saved figures, or segmentation), the
/// [ReviewSession] with the active tool, "refine edge" and save. The editing rules live in the
/// domain session; this adds the ports and the screen state.
class ReviewController extends ChangeNotifier {
  ReviewController({
    required this.drawing,
    required DrawingLibrary library,
    required Segmenter segmenter,
    required FigureCutter cutter,
    this.mode = ReviewMode.edit,
    this.aiFoundOnly = false,
    BackgroundPlates? plates,
  })  : assert(!aiFoundOnly || mode == ReviewMode.more),
        _library = library,
        _segmenter = segmenter,
        _cutter = cutter,
        _plates = plates;

  final Drawing drawing;
  final ReviewMode mode;

  /// "Cut out the figures the AI found" (plan ai-cut-assist): a [ReviewMode.more] round that
  /// proposes only the figures for the AI's open findings (cut in their box, split off a merge,
  /// or a new local figure matching one).
  final bool aiFoundOnly;
  final DrawingLibrary _library;
  final Segmenter _segmenter;
  final FigureCutter _cutter;

  /// Re-renders the drawing's automatic background plate after a save (ADR-0015); null: not
  /// done (tests).
  final BackgroundPlates? _plates;

  List<ReviewFigure> _references = const [];

  /// "Cut more": the drawing's saved figures, shown dimmed and numbered; never saved, deleted or
  /// changed by this round. Empty in [ReviewMode.edit].
  List<ReviewFigure> get references => _references;

  ReviewPhase _phase = ReviewPhase.loading;
  ReviewPhase get phase => _phase;

  Uint8List? _drawingBytes;

  /// The drawing as stored (shown under the outlines).
  Uint8List? get drawingBytes => _drawingBytes;

  ReviewImage? _image;

  /// The working image; masks have its size.
  ReviewImage? get image => _image;

  ReviewSession? _session;
  ReviewSession? get session => _session;

  ReviewTool _tool = ReviewTool.select;
  ReviewTool get tool => _tool;

  BrushSize _brushSize = BrushSize.medium;
  BrushSize get brushSize => _brushSize;

  List<MaskPoint> _seeds = const [];

  /// A finger's reach in working pixels (from the last tap): a seed this close to a figure
  /// counts for it.
  double _seedHitRadius = 0;

  /// "Tap figures": the seeds tapped so far, in working pixels (numbered from 1 on screen).
  List<MaskPoint> get seeds => _seeds;

  ReviewNote? _note;

  /// The result of the last action worth a hint; cleared by the next action.
  ReviewNote? get note => _note;

  /// With [ReviewNote.keptParts]: how many removed parts the last stroke kept as figures.
  int get keptParts => _session?.keptParts ?? 0;

  /// How many figures the last successful [save] stored (new ones in "Cut more").
  int get savedCount => _savedCount;
  int _savedCount = 0;

  /// With [ReviewNote.separated]: how many figures "Separate" made.
  int get separatedParts => _separatedParts;
  int _separatedParts = 0;

  /// Whether the figures changed since they were loaded or last saved.
  bool get isDirty => _session?.isDirty ?? false;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// Loads the drawing and its saved figures, or finds figures if none are saved.
  Future<void> load() async {
    _phase = ReviewPhase.loading;
    _changed();
    try {
      final bytes = await _library.drawingBytes(drawing.id);
      if (bytes == null) throw StateError('missing drawing file');
      final image = await _cutter.prepare(bytes);
      final saved = await _library.figures(drawing: drawing.id);
      final figures = <ReviewFigure>[];
      if (mode == ReviewMode.more) {
        final references = await _savedFigures(saved, image);
        figures.addAll(_proposals(await _withAnalysis(
            withoutExisting(
                await _find(bytes, image, references.length), references),
            image,
            references)));
        _references = references;
      } else if (saved.isNotEmpty) {
        var key = 0;
        for (final figure in saved) {
          // A missing mask file is rebuilt from the sprite's alpha. A figure that can't be
          // read fails the load: leaving it out would delete it on save.
          final png = await _library.maskBytes(figure.id) ??
              await _library.spriteBytes(figure.id);
          if (png == null) throw StateError('missing figure files');
          final mask = await _cutter.readMask(png);
          if (mask.width != figure.box.width ||
              mask.height != figure.box.height) {
            throw StateError('figure mask of the wrong size');
          }
          figures.add(reviewFigureFromSaved(key++, figure, mask,
              drawingWidth: drawing.widthPx,
              drawingHeight: drawing.heightPx,
              width: image.width,
              height: image.height));
        }
      } else {
        figures.addAll(
            await _withAnalysis(await _find(bytes, image, 0), image, const []));
      }
      _drawingBytes = bytes;
      _image = image;
      _session = ReviewSession(figures);
      _phase = ReviewPhase.editing;
    } on Object {
      // No details are logged: they could describe the family's drawing.
      _phase = ReviewPhase.failed;
    }
    _changed();
  }

  /// [fresh] figures with the drawing's stored analysis, for the findings no saved figure was
  /// matched to: the cut assist (plan ai-cut-assist, [assistCut]) joins pieces of one finding,
  /// splits figures holding findings, gives the AI's names and roles to the figures matching a finding (plan ai-scan)
  /// and cuts the findings no figure shows inside their boxes; [references] are the saved
  /// figures shown besides. The family sees it all before saving. Without an analysis the
  /// figures stay as they are.
  Future<List<ReviewFigure>> _withAnalysis(List<ReviewFigure> fresh,
      ReviewImage image, List<ReviewFigure> references) async {
    final record = await _library.analysis(drawing.id);
    if (record == null || record.unmatchedFindings.isEmpty) return fresh;
    try {
      return await assistCut(
          fresh, record.analysis.figures, record.unmatchedFindings,
          image: image, cutter: _cutter, others: references);
    } on Object {
      // The assist only adds to the review: if a split or a cut fails, the figures found on
      // the device take the AI's names as before (no details logged: they could describe the
      // drawing).
      return withFindings(
          fresh, record.analysis.figures, record.unmatchedFindings,
          width: image.width, height: image.height);
    }
  }

  /// [figures], or with [aiFoundOnly] only those showing one of the AI's findings.
  List<ReviewFigure> _proposals(List<ReviewFigure> figures) => aiFoundOnly
      ? [
          for (final f in figures)
            if (f.ai != null) f
        ]
      : figures;

  /// The [saved] figures at the working size, with keys from 0.
  Future<List<ReviewFigure>> _savedFigures(
      List<Figure> saved, ReviewImage image) async {
    final figures = <ReviewFigure>[];
    for (final figure in saved) {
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

  Future<List<ReviewFigure>> _find(
      Uint8List bytes, ReviewImage image, int firstKey) async {
    final candidates = await _segmenter.segment(bytes);
    return figuresFromCandidates(candidates,
        drawingWidth: drawing.widthPx,
        drawingHeight: drawing.heightPx,
        width: image.width,
        height: image.height,
        firstKey: firstKey);
  }

  /// "Find figures again": replaces every figure with fresh candidates (one undo step).
  Future<void> findAgain() async {
    final session = _session, bytes = _drawingBytes, image = _image;
    if (_phase != ReviewPhase.editing ||
        session == null ||
        bytes == null ||
        image == null) {
      return;
    }
    _phase = ReviewPhase.busy;
    _note = null;
    _changed();
    try {
      // Keys from the next free one on; replaceAll moves past the last one used. Figures that
      // match one already there keep its library id, default role and name.
      // New figures that carry over nothing take the AI's open findings too, with the cut
      // assist (plans ai-scan, ai-cut-assist).
      final fresh = await _find(bytes, image, session.takeKey());
      session.replaceAll(_proposals(await _withAnalysis(
          carryOver(withoutExisting(fresh, _references), session.figures),
          image,
          _references)));
    } on Object {
      // Keep the figures as they were.
    }
    _phase = ReviewPhase.editing;
    _changed();
  }

  void setTool(ReviewTool tool) {
    if (tool != _tool) _seeds = const [];
    _tool = tool;
    _note = null;
    _changed();
  }

  void setBrushSize(BrushSize size) {
    _brushSize = size;
    _changed();
  }

  bool get _editing => _phase == ReviewPhase.editing && _session != null;

  /// A tap at ([x], [y]) in working pixels: with the select tool, selects or deselects the
  /// figure there (nothing there: clears the selection).
  ///
  /// With "tap figures", adds a seed there, or removes the seed within [seedHitRadius] (working
  /// pixels) of it.
  void tapAt(double x, double y, {double seedHitRadius = 0}) {
    final session = _session;
    if (!_editing || session == null) return;
    if (_tool == ReviewTool.tapFigures) {
      _seedHitRadius = seedHitRadius;
      final near = _seeds.indexWhere((s) =>
          (s.x - x) * (s.x - x) + (s.y - y) * (s.y - y) <=
          seedHitRadius * seedHitRadius);
      _seeds =
          near >= 0 ? ([..._seeds]..removeAt(near)) : [..._seeds, (x: x, y: y)];
      _note = null;
      _changed();
      return;
    }
    if (_tool == ReviewTool.copyIn) {
      final reference = referenceAt(x.floor(), y.floor());
      _note = reference == null
          ? ReviewNote.copyMissed
          : _noteOf(session.copyIn(reference));
      _changed();
      return;
    }
    final figure = session.figureAt(x.floor(), y.floor());
    if (figure == null) {
      session.selectOnly(null);
    } else {
      session.toggle(figure.key);
    }
    _note = null;
    _changed();
  }

  /// The smallest [references] figure covering ([x], [y]) (working pixels), if any.
  ReviewFigure? referenceAt(int x, int y) {
    ReviewFigure? found;
    for (final r in _references) {
      if (x < 0 || y < 0 || x >= r.mask.width || y >= r.mask.height) continue;
      if (!r.mask.isSet(x, y)) continue;
      if (found == null || r.area < found.area) found = r;
    }
    return found;
  }

  /// A finished stroke of the active tool, in working pixels. [pixelsPerScreenPoint] converts
  /// the brush's screen radius to working pixels (it shrinks as the family zooms in).
  void stroke(List<MaskPoint> points, {required double pixelsPerScreenPoint}) {
    final session = _session, image = _image;
    if (!_editing || session == null || image == null || points.isEmpty) {
      return;
    }
    final radius = _brushSize.screenRadius * pixelsPerScreenPoint;
    final miss = switch (_tool) {
      ReviewTool.select || ReviewTool.tapFigures || ReviewTool.copyIn => null,
      ReviewTool.cut => session.cut(points),
      ReviewTool.brushAdd => session.brush(points, radius, add: true),
      ReviewTool.brushErase => session.brush(points, radius, add: false),
      ReviewTool.lassoAdd => session.lasso(points, add: true),
      ReviewTool.lassoSubtract => session.lasso(points, add: false),
      ReviewTool.lassoNew =>
        session.lassoNew(points, width: image.width, height: image.height),
    };
    _note = miss == null && session.keptParts > 0
        ? ReviewNote.keptParts
        : _noteOf(miss);
    _changed();
  }

  ReviewNote? _noteOf(ReviewMiss? miss) => switch (miss) {
        null => null,
        ReviewMiss.selectOne => ReviewNote.selectOne,
        ReviewMiss.selectTwo => ReviewNote.selectTwo,
        ReviewMiss.cutMissed => ReviewNote.cutMissed,
        ReviewMiss.seedsMissed => ReviewNote.seedsMissed,
        ReviewMiss.noChange => ReviewNote.noChange,
      };

  void merge() => _act((s) => s.merge());

  void delete() => _act((s) => s.delete());

  void undo() => _act((s) {
        s.undo();
        return null;
      });

  void redo() => _act((s) {
        s.redo();
        return null;
      });

  void _act(ReviewMiss? Function(ReviewSession) action) {
    final session = _session;
    if (!_editing || session == null) return;
    _note = _noteOf(action(session));
    _changed();
  }

  /// "Separate": splits every figure holding [seeds] into one part per seed, or a single seed's
  /// part from the rest ([FigureCutter.separate], one undo step), and clears the seeds. Seeds on
  /// paper change nothing ([ReviewNote.seedsMissed] if nothing is separated).
  Future<void> separateSeeds() async {
    final session = _session, image = _image;
    if (!_editing || session == null || image == null) return;
    final groups = session.seedsToSeparate(_seeds, snapRadius: _seedHitRadius);
    if (groups.isEmpty) {
      _note = ReviewNote.seedsMissed;
      _changed();
      return;
    }
    _phase = ReviewPhase.busy;
    _note = null;
    _changed();
    try {
      final parts = <int, List<Mask>>{};
      for (final MapEntry(key: key, value: seeds) in groups.entries) {
        parts[key] =
            await _cutter.separate(image, session.figure(key)!.mask, seeds);
      }
      _note = _noteOf(session.separate(parts));
      if (_note == null) {
        _seeds = const [];
        _separatedParts = parts.values
            .where((p) => p.length >= 2)
            .fold(0, (sum, p) => sum + p.length);
        _note = ReviewNote.separated;
      }
    } on Object {
      _note = ReviewNote.noChange;
    }
    _phase = ReviewPhase.editing;
    _changed();
  }

  /// "Refine edge" on the selected figure (GrabCut, one undo step).
  Future<void> refine() async {
    final session = _session, image = _image;
    if (!_editing || session == null || image == null) return;
    final target = session.selectedFigure;
    if (target == null) {
      _note = ReviewNote.selectOne;
      _changed();
      return;
    }
    _phase = ReviewPhase.busy;
    _note = null;
    _changed();
    try {
      final refined = await _cutter.refineEdge(image, target.mask);
      _note = _noteOf(session.replaceMask(target.key, refined));
    } on Object {
      _note = ReviewNote.noChange;
    }
    _phase = ReviewPhase.editing;
    _changed();
  }

  // Name and orientation of the selected figure.

  void setName(int key, String name) => _act((s) {
        s.setName(key, name);
        return null;
      });

  void setOrientation(int key, FigureOrientation orientation) => _act((s) {
        s.setOrientation(key, orientation);
        return null;
      });

  /// The draft of [figure] cut as [cut]: the review's values, but the values before the AI's in
  /// the fields that still show the AI's (the library applies the finding after the save). A
  /// new figure's typed name and picked orientation are marked as the family's.
  static FigureDraft _draft(ReviewFigure figure, FigureCut cut) {
    final ai = figure.ai;
    bool fromAi(FigureField field) => ai?.fields.contains(field) ?? false;
    final name =
        normalizeName(fromAi(FigureField.name) ? ai!.before.name : figure.name);
    final isNew = figure.savedId == null;
    return FigureDraft(
      id: figure.savedId,
      spritePng: cut.spritePng,
      maskPng: cut.maskPng,
      box: cut.box,
      defaultRole: fromAi(FigureField.defaultRole)
          ? ai!.before.defaultRole
          : figure.defaultRole,
      name: name,
      makesSounds: fromAi(FigureField.makesSounds)
          ? ai!.before.makesSounds
          : figure.makesSounds,
      orientation: fromAi(FigureField.orientation)
          ? ai!.before.orientation
          : figure.orientation,
      measured: cut.look,
      familyEdited: {
        // A field the AI set and the family changed (also a cleared name) is theirs.
        ...?ai?.byFamily,
        if (isNew && name != null && !fromAi(FigureField.name))
          FigureField.name,
        if (isNew &&
            !figure.orientationGuessed &&
            !fromAi(FigureField.orientation))
          FigureField.orientation,
      },
    );
  }

  /// Saves every figure to the library (sprites and masks at the drawing's size, names,
  /// orientation and default roles): in
  /// [ReviewMode.edit] they replace the drawing's figures, in [ReviewMode.more] they are added
  /// (none: nothing is saved). Then the drawing's automatic background plate is re-rendered in
  /// the background. Returns whether it worked.
  Future<bool> save() async {
    final session = _session, bytes = _drawingBytes;
    if (!_editing || session == null || bytes == null) return false;
    _phase = ReviewPhase.busy;
    _note = null;
    _changed();
    try {
      final figures = session.figures;
      final cuts =
          await _cutter.cutOut(bytes, [for (final f in figures) f.mask]);
      final kept = [
        for (var i = 0; i < figures.length; i++)
          if (cuts[i] case final cut?) (figures[i], cut),
      ];
      final drafts = [
        for (final (figure, cut) in kept) _draft(figure, cut),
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
      // The AI's values go in through the library, which records them (plan ai-scan).
      final matches = {
        for (final (i, (figure, _)) in kept.indexed)
          if (figure.ai case final ai?) stored[i].id: ai.finding,
      };
      if (matches.isNotEmpty) {
        await _library.applyAnalysisTo(drawing.id, matches);
      }
      session.markSaved();
      _savedCount = drafts.length;
      if (_plates case final plates? when changed) {
        // Not awaited: the plate follows in the background; a failure is left to the backfill.
        unawaited(plates.refresh(drawing.id).then((_) {}, onError: (_) {}));
      }
      _phase = ReviewPhase.editing;
      _changed();
      return true;
    } on Object {
      _phase = ReviewPhase.editing;
      _note = ReviewNote.saveFailed;
      _changed();
      return false;
    }
  }
}
