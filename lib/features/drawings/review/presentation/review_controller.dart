// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../library/library.dart';
import '../domain/cut_assist.dart' show CutAssistRules;
import '../domain/figure_proposals_use_case.dart';
import '../domain/mask.dart';
import '../domain/mask_ops.dart';
import '../domain/review.dart';
import '../domain/review_ports.dart';
import '../domain/segmenter.dart';

export '../domain/figure_proposals_use_case.dart' show ReviewMode;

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
    FigureModel model = noFigureModel,
    Duration modelTimeout = CutAssistRules.modelTimeout,
    this.mode = ReviewMode.edit,
    this.aiFoundOnly = false,
    BackgroundPlates? plates,
  })  : assert(!aiFoundOnly || mode == ReviewMode.more),
        _cutter = cutter,
        _proposals = FigureProposals(
            library: library,
            segmenter: segmenter,
            cutter: cutter,
            model: model,
            modelTimeout: modelTimeout,
            plates: plates);

  final Drawing drawing;
  final ReviewMode mode;

  /// "Cut out the figures the AI found" (plan ai-cut-assist): a [ReviewMode.more] round that
  /// proposes only the figures for the AI's open findings (cut in their box, split off a merge,
  /// or a new local figure matching one).
  final bool aiFoundOnly;

  /// The image work of the editing tools (refine, separate).
  final FigureCutter _cutter;

  /// Finding, proposing and saving figures (the use case); the editing session, the tools and
  /// the notes stay here.
  final FigureProposals _proposals;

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

  /// The figures the last successful [save] stored whose cut changed in this review (kept
  /// figures with another mask, [ReviewSession.recut]), as stored (plan ask-the-ai-again).
  List<Figure> get recutSaved => _recutSaved;
  List<Figure> _recutSaved = const [];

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
      final prepared = await _proposals.prepare(drawing);
      final figures = <ReviewFigure>[];
      if (mode == ReviewMode.more) {
        final references = await _proposals.savedFigures(drawing, prepared);
        figures.addAll((await _proposals.proposeFigures(drawing, prepared,
            firstKey: references.length,
            references: references,
            aiFoundOnly: aiFoundOnly))!);
        _references = references;
      } else if (prepared.saved.isNotEmpty) {
        figures.addAll(await _proposals.savedFigures(drawing, prepared));
      } else {
        figures.addAll((await _proposals.proposeFigures(drawing, prepared))!);
      }
      _prepared = prepared;
      _drawingBytes = prepared.bytes;
      _image = prepared.image;
      _session = ReviewSession(figures);
      _phase = ReviewPhase.editing;
    } on Object {
      // No details are logged: they could describe the family's drawing.
      _phase = ReviewPhase.failed;
    }
    _changed();
  }

  /// The drawing as loaded, for "Find figures again".
  PreparedDrawing? _prepared;

  /// "Find figures again": replaces every figure with fresh candidates (one undo step).
  Future<void> findAgain() async {
    final session = _session, prepared = _prepared;
    if (_phase != ReviewPhase.editing || session == null || prepared == null) {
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
      session.replaceAll((await _proposals.proposeFigures(drawing, prepared,
          firstKey: session.takeKey(),
          references: _references,
          previous: session.figures,
          aiFoundOnly: aiFoundOnly))!);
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
      final recut = session.recut;
      final saved = await _proposals
          .saveFigures(drawing, bytes, session.figures, mode: mode);
      session.markSaved();
      _savedCount = saved.count;
      _recutSaved = [
        for (final f in saved.figures)
          if (recut.contains(f.id)) f
      ];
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
