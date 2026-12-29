// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_segmenter.dart'
    show segmentSync;
import 'package:kritzel_theater/features/drawings/review/domain/cut_assist.dart'
    show CutAssistRules;
import 'package:kritzel_theater/features/drawings/review/domain/figure_proposals_use_case.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/review/domain/segmenter.dart';

import '../../../eval/cut_out/cut_out_paths.dart';
import '../../../eval/cut_out/recorded_model.dart';
import '../../../support/masks.dart';
import '../../../support/test_photos.dart';
import '../../../support/sync_cutter.dart';

// The review's steps as a use case (plan chain-use-cases, T2): fakes for the ports, and one real
// photo with the recorded scan answer and the model's recorded host masks (plan cut-out-fix) for
// the model path and the fallback, compared with the cut assist the eval measures.

const _size = 40;
final _jpeg = Uint8List.fromList([0xFF, 0xD8, 1]);

Drawing _drawing({int width = _size, int height = _size}) => Drawing(
    id: DrawingId('d1'),
    createdAt: DateTime.utc(2026, 12, 20),
    widthPx: width,
    heightPx: height);

/// A candidate covering x0..x1 × y0..y1 of the drawing.
Candidate _candidate(int x0, int y0, int x1, int y1) => Candidate(
    box: PixelBox(x: x0, y: y0, width: x1 - x0, height: y1 - y0),
    mask: rect(x1 - x0, y1 - y0, 0, 0, x1 - x0, y1 - y0));

class _Segmenter implements Segmenter {
  _Segmenter(this.candidates);

  final List<Candidate> candidates;
  bool fail = false;
  int calls = 0;

  @override
  Future<List<Candidate>> segment(Uint8List drawingJpeg) async {
    calls++;
    if (fail) throw ArgumentError('Not a readable image');
    return candidates;
  }
}

/// Works at the drawing's size; a cut is the mask's box with stand-in PNGs.
final class _Cutter implements FigureCutter {
  @override
  Future<ReviewImage> prepare(Uint8List drawing,
          {int maxLongSide = reviewLongSide}) async =>
      ReviewImage(width: _size, height: _size, bytes: drawing);

  @override
  Future<List<FigureCut?>> cutOut(
          Uint8List drawing, List<Mask> workMasks) async =>
      [
        for (final m in workMasks)
          if (m.bounds case final b?)
            FigureCut(box: b, spritePng: Uint8List(1), maskPng: Uint8List(1))
          else
            null
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Library implements DrawingLibrary {
  _Library({this.bytes, this.record});

  Uint8List? bytes;
  StoredAnalysis? record;
  List<Figure> saved = const [];
  final savedDrafts = <List<FigureDraft>>[];
  final addedDrafts = <List<FigureDraft>>[];
  final applied = <Map<FigureId, int>>[];

  @override
  Future<Uint8List?> drawingBytes(DrawingId id) async => bytes;

  @override
  Future<List<Figure>> figures(
          {DrawingId? drawing, bool withPlates = false}) async =>
      saved;

  @override
  Future<StoredAnalysis?> analysis(DrawingId id) async => record;

  List<Figure> _stored(List<FigureDraft> drafts) => [
        for (final (i, d) in drafts.indexed)
          Figure(
              id: FigureId('f$i'),
              drawing: DrawingId('d1'),
              defaultRole: d.defaultRole,
              box: d.box,
              createdAt: DateTime.utc(2026, 12, 20))
      ];

  @override
  Future<List<Figure>> saveFigures(
      DrawingId drawing, List<FigureDraft> drafts) async {
    savedDrafts.add(drafts);
    return _stored(drafts);
  }

  @override
  Future<List<Figure>> addFigures(
      DrawingId drawing, List<FigureDraft> drafts) async {
    addedDrafts.add(drafts);
    return _stored(drafts);
  }

  @override
  Future<StoredAnalysis?> applyAnalysisTo(
      DrawingId drawing, Map<FigureId, int> matches) async {
    applied.add(matches);
    return record;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Serves the box itself as each finding's mask, or fails.
final class _BoxModel implements FigureModel {
  _BoxModel({this.fail = false, this.onRun, this.delay = Duration.zero});

  final bool fail;

  /// Called as the model starts its run.
  final void Function()? onRun;

  /// How long a run takes.
  final Duration delay;
  final cancelledSeen = <bool>[];

  /// The last run's stop signal, asked again after the run.
  bool Function()? lastCancelled;

  @override
  Future<bool> available() async => true;

  @override
  Future<List<Mask?>> cutBoxes(ReviewImage image, List<NormRect> boxes,
      {bool Function()? cancelled}) async {
    onRun?.call();
    cancelledSeen.add(cancelled?.call() ?? false);
    lastCancelled = cancelled;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (fail) throw StateError('model failed');
    return [
      for (final b in boxes)
        () {
          final p = b.toPixels(image.width, image.height);
          return rect(image.width, image.height, p.x, p.y, p.x + p.width,
              p.y + p.height);
        }()
    ];
  }
}

StoredAnalysis _record(List<FigureFinding> findings) => StoredAnalysis(
    analysis: DrawingAnalysis(
        formatVersion: 2,
        model: 'test/model',
        language: 'en',
        drawing: DrawingFindings(title: 'Hi'),
        figures: findings),
    analysedAt: DateTime.utc(2026, 12, 20),
    applied: AppliedAnalysis(
        unmatched: [for (var i = 0; i < findings.length; i++) i]));

void main() {
  group('with fakes', () {
    late _Library library;
    late _Segmenter segmenter;
    FigureProposals useCase(
            {FigureModel model = noFigureModel,
            Duration modelTimeout = CutAssistRules.modelTimeout}) =>
        FigureProposals(
            library: library,
            segmenter: segmenter,
            cutter: _Cutter(),
            model: model,
            modelTimeout: modelTimeout);

    setUp(() {
      library = _Library(bytes: _jpeg);
      segmenter =
          _Segmenter([_candidate(2, 2, 12, 12), _candidate(20, 20, 30, 34)]);
    });

    test('prepare: the stored image, the working image and the saved figures',
        () async {
      final prepared = await useCase().prepare(_drawing());
      expect(prepared.bytes, _jpeg);
      expect(prepared.image.width, _size);
      expect(prepared.saved, isEmpty);
    });

    test('prepare: a missing drawing file throws', () async {
      library.bytes = null;
      await expectLater(useCase().prepare(_drawing()), throwsStateError);
    });

    test('proposals: the candidates as figures, keys from firstKey', () async {
      final u = useCase();
      final prepared = await u.prepare(_drawing());
      final figures = await u.proposeFigures(_drawing(), prepared, firstKey: 3);
      expect([for (final f in figures!) f.key], [3, 4]);
      expect(figures.first.mask.bounds, isNotNull);
    });

    test('proposals: figures matching a reference are left out', () async {
      final u = useCase();
      final prepared = await u.prepare(_drawing());
      final reference =
          ReviewFigure.suggested(0, rect(_size, _size, 2, 2, 12, 12));
      final figures = await u.proposeFigures(_drawing(), prepared,
          firstKey: 1, references: [reference]);
      expect(figures, hasLength(1));
      expect(figures!.single.mask.bounds!.x, 20);
    });

    test('proposals: a previous figure\'s name is carried over', () async {
      final u = useCase();
      final prepared = await u.prepare(_drawing());
      final previous = ReviewFigure(
          key: 0,
          mask: rect(_size, _size, 2, 2, 12, 12),
          defaultRole: DefaultRole.actor,
          name: 'Kasper');
      final figures = await u.proposeFigures(_drawing(), prepared,
          firstKey: 1, previous: [previous]);
      expect([for (final f in figures!) f.name], ['Kasper', '']);
    });

    test('proposals: with the AI scan, the findings name the figures',
        () async {
      library.record = _record([
        FigureFinding(
            box: NormRect(0.05, 0.05, 0.3, 0.3),
            name: 'Cat',
            role: DefaultRole.actor),
      ]);
      final u = useCase(model: _BoxModel());
      final prepared = await u.prepare(_drawing());
      final figures = await u.proposeFigures(_drawing(), prepared);
      expect(figures!.where((f) => f.ai != null), hasLength(1));
      expect(figures.firstWhere((f) => f.ai != null).name, 'Cat');
    });

    test(
        'proposals: a failing model or cut: the figures still take the AI\'s names',
        () async {
      library.record = _record([
        FigureFinding(
            box: NormRect(0.05, 0.05, 0.3, 0.3),
            name: 'Cat',
            role: DefaultRole.actor),
      ]);
      final model = _BoxModel(fail: true);
      final u = useCase(model: model);
      final prepared = await u.prepare(_drawing());
      final figures = await u.proposeFigures(_drawing(), prepared);
      expect(model.cancelledSeen, [false]);
      expect(figures!.firstWhere((f) => f.ai != null).name, 'Cat');
    });

    test('proposals: the model has the time per drawing it is given', () async {
      library.record = _record([
        FigureFinding(
            box: NormRect(0.05, 0.05, 0.3, 0.3),
            name: 'Cat',
            role: DefaultRole.actor),
      ]);
      final hurried = _BoxModel(delay: const Duration(milliseconds: 200));
      final u = useCase(
          model: hurried, modelTimeout: const Duration(milliseconds: 20));
      final prepared = await u.prepare(_drawing());
      final cut = await u.proposeFigures(_drawing(), prepared);
      // Out of time: told to stop, and the boxes are cut without it.
      expect(hurried.lastCancelled!(), isTrue);
      expect(cut!.firstWhere((f) => f.ai != null).name, 'Cat');

      final given = _BoxModel(delay: const Duration(milliseconds: 200));
      await useCase(model: given, modelTimeout: const Duration(seconds: 30))
          .proposeFigures(_drawing(), prepared);
      expect(given.lastCancelled!(), isFalse);
    });

    test('proposals: aiFoundOnly keeps only the figures with a finding',
        () async {
      library.record = _record([
        FigureFinding(
            box: NormRect(0.5, 0.5, 0.75, 0.85),
            name: 'Dog',
            role: DefaultRole.actor),
      ]);
      final u = useCase(model: _BoxModel());
      final prepared = await u.prepare(_drawing());
      final figures =
          await u.proposeFigures(_drawing(), prepared, aiFoundOnly: true);
      expect(figures, isNotEmpty);
      expect(figures!.every((f) => f.ai != null), isTrue);
    });

    test('proposals: cancelled returns null and reaches the model', () async {
      library.record = _record([
        FigureFinding(
            box: NormRect(0.05, 0.05, 0.3, 0.3),
            name: 'Cat',
            role: DefaultRole.actor),
      ]);
      final u = useCase();
      final prepared = await u.prepare(_drawing());
      expect(
          await u.proposeFigures(_drawing(), prepared, cancelled: () => true),
          isNull);

      var stop = false;
      final model = _BoxModel(onRun: () => stop = true);
      final withModel = useCase(model: model);
      // Cancelled while the model runs: the model sees it, the result is null.
      expect(
          await withModel.proposeFigures(_drawing(), prepared,
              cancelled: () => stop),
          isNull);
      expect(model.cancelledSeen, [true]);
    });

    test('proposals: a failing segmenter throws', () async {
      segmenter.fail = true;
      final u = useCase();
      final prepared = await u.prepare(_drawing());
      await expectLater(
          u.proposeFigures(_drawing(), prepared), throwsArgumentError);
    });

    test('save: edit replaces, more adds, empty masks are left out', () async {
      final u = useCase();
      final figures = [
        ReviewFigure.suggested(0, rect(_size, _size, 2, 2, 12, 12)),
        ReviewFigure.suggested(1, Mask.empty(_size, _size)),
      ];
      final edit = await u.saveFigures(_drawing(), _jpeg, figures,
          mode: ReviewMode.edit);
      expect(edit.count, 1);
      expect(library.savedDrafts.single, hasLength(1));

      final more = await u.saveFigures(_drawing(), _jpeg, figures.sublist(1),
          mode: ReviewMode.more);
      expect(more.count, 0);
      expect(library.addedDrafts, isEmpty);
      expect(library.applied, isEmpty);
    });

    test('save: the AI\'s findings are applied to the stored figures',
        () async {
      library.record = _record([
        FigureFinding(
            box: NormRect(0.05, 0.05, 0.3, 0.3),
            name: 'Cat',
            role: DefaultRole.actor),
      ]);
      final u = useCase(model: _BoxModel());
      final prepared = await u.prepare(_drawing());
      final figures = (await u.proposeFigures(_drawing(), prepared))!;
      final saved = await u.saveFigures(_drawing(), _jpeg, figures,
          mode: ReviewMode.more);
      expect(saved.count, figures.length);
      final ai = figures.indexWhere((f) => f.ai != null);
      expect(library.applied.single, {FigureId('f$ai'): 0});
    });
  });

  group('on a test photo with the recorded answers', () {
    // The tanks photo: six actors, items and background (plan replace-real-drawings). On the
    // knights photo the fallback's mask of finding 4 differs from the eval's by one pixel (7736
    // vs 7737 px; a follow-up in TASKS.md).
    final truth = loadTruth().firstWhere(
        (t) => t.name == 'sea-animals-in-tanks',
        orElse: () => loadTruth().first);
    final analysis = recordedScan(recordedModels.first.dir, truth.name);

    test('model path and fallback: the same figures as the cut assist alone',
        () async {
      final run = SheetRun.of(truth);
      final library =
          _Library(bytes: run.drawing, record: _record(analysis!.figures));
      final drawing =
          _drawing(width: run.drawingWidth, height: run.drawingHeight);
      final segmenter = _Segmenter(segmentSync(run.drawing));
      final recorded =
          RecordedFigureModel(modelMasksDir, truth.name, analysis.figures);
      for (final model in [recorded, noFigureModel]) {
        final u = FigureProposals(
            library: library,
            segmenter: segmenter,
            cutter: SyncCutter(),
            model: model);
        final prepared = await u.prepare(drawing);
        final proposed = (await u.proposeFigures(drawing, prepared))!;
        final expected = await run.assisted(analysis,
            model: identical(model, noFigureModel) ? null : model);
        expect([for (final f in proposed) rowsOf(f.mask)],
            [for (final f in expected) rowsOf(f.mask)]);
        expect([for (final f in proposed) f.ai?.finding],
            [for (final f in expected) f.ai?.finding]);
      }
      expect(recorded.asked, isNotEmpty);
    }, skip: analysis == null ? 'no recorded answer' : false);
  });
}
