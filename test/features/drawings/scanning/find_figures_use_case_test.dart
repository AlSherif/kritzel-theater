// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/analyze_drawing_use_case.dart'
    as ai;
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/find_parts_use_case.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing.dart'
    show DrawingOrigin, Scanned;
import 'package:kritzel_theater/features/drawings/library/library_model.dart';
import 'package:kritzel_theater/features/drawings/review/domain/figure_proposals_use_case.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/review/domain/segmenter.dart';
import 'package:kritzel_theater/features/drawings/scanning/domain/find_figures_use_case.dart';
import 'package:kritzel_theater/features/drawings/scanning/domain/paper_corners.dart';
import 'package:kritzel_theater/features/drawings/scanning/domain/scan_ports.dart';
import 'package:kritzel_theater/features/drawings/scanning/domain/straighten_photo_use_case.dart';

import '../../../support/masks.dart';
import '../ai_scan/fake_analyzer.dart';

// The chain "find the figures in a photo" (plan one-tap-story, T1): plan 1's step use cases on
// fakes of their ports; success, a failed scan cutting locally, the model's failure taking the
// fallback, a stop after a step, a run without saving, and the hint going with the scan.

const _size = 40;
final _jpeg = Uint8List.fromList([0xFF, 0xD8, 1]);

final _drawing = Drawing(
    id: DrawingId('d1'),
    createdAt: DateTime.utc(2026, 12, 20),
    widthPx: _size,
    heightPx: _size);

Candidate _candidate(int x0, int y0, int x1, int y1) => Candidate(
    box: PixelBox(x: x0, y: y0, width: x1 - x0, height: y1 - y0),
    mask: rect(x1 - x0, y1 - y0, 0, 0, x1 - x0, y1 - y0));

class _Segmenter implements Segmenter {
  bool fail = false;
  Completer<void>? gate;

  @override
  Future<List<Candidate>> segment(Uint8List drawingJpeg) async {
    if (gate case final gate?) await gate.future;
    if (fail) throw ArgumentError('Not a readable image');
    return [_candidate(2, 2, 12, 12)];
  }
}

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

/// Serves each finding's box as its mask, or fails.
final class _BoxModel implements FigureModel {
  _BoxModel({this.fail = false});

  final bool fail;

  @override
  Future<bool> available() async => true;

  @override
  Future<List<Mask?>> cutBoxes(ReviewImage image, List<NormRect> boxes,
      {bool Function()? cancelled}) async {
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

class _Library implements DrawingLibrary {
  StoredAnalysis? record;
  final added = <List<FigureDraft>>[];
  final added2 = <Uint8List>[];

  @override
  Future<Drawing> addDrawing(Uint8List jpeg,
      {DrawingOrigin origin = const Scanned()}) async {
    added2.add(jpeg);
    return _drawing;
  }

  @override
  Future<Uint8List?> drawingBytes(DrawingId id) async => _jpeg;

  @override
  Future<bool> canStoreAnalysis(DrawingId drawing) async => true;

  @override
  Future<StoredAnalysis> applyAnalysis(DrawingId id, DrawingAnalysis analysis,
      {DateTime? analysedAt}) async {
    return record = StoredAnalysis(
        analysis: analysis,
        analysedAt: DateTime.utc(2026, 12, 20),
        applied: AppliedAnalysis(
            unmatched: [for (var i = 0; i < analysis.figures.length; i++) i]));
  }

  @override
  Future<StoredAnalysis?> analysis(DrawingId id) async => record;

  /// The drawing's saved figures, and those of them that have a parts record.
  var saved = const <Figure>[];
  final withParts = <FigureId>{};

  @override
  Future<List<Figure>> figures(
          {DrawingId? drawing, bool withPlates = false}) async =>
      saved;

  @override
  Future<StoredParts?> partsRecord(FigureId id) async =>
      withParts.contains(id) || partsApplied.containsKey(id)
          ? StoredParts(
              result: FigureParts(
                  formatVersion: 1,
                  model: 'test/model',
                  language: 'en',
                  parts: const []),
              analysedAt: DateTime.utc(2026, 12, 20))
          : null;

  @override
  Future<List<Figure>> addFigures(
      DrawingId drawing, List<FigureDraft> drafts) async {
    added.add(drafts);
    return [
      for (final (i, d) in drafts.indexed)
        Figure(
            id: FigureId('f$i'),
            drawing: drawing,
            name: d.name,
            defaultRole: d.defaultRole,
            box: d.box,
            createdAt: DateTime.utc(2026, 12, 20))
    ];
  }

  final matches = <Map<FigureId, int>>[];

  /// The saved figures as the library reads them back (after the scan's roles applied): large
  /// enough for parts, with [roleAfterScan].
  DefaultRole roleAfterScan = DefaultRole.actor;
  final partsApplied = <FigureId, FigureParts>{};
  bool failReadBack = false;

  @override
  Future<Figure?> figure(FigureId id) async => failReadBack
      ? throw StateError('read failed')
      : Figure(
          id: id,
          drawing: _drawing.id,
          name: 'Mimi',
          defaultRole: roleAfterScan,
          box: PixelBox(x: 0, y: 0, width: 300, height: 400),
          createdAt: DateTime.utc(2026, 12, 20));

  @override
  Future<Uint8List?> spriteBytes(FigureId id) async => Uint8List(1);

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async => null;

  @override
  Future<bool> canStoreParts(FigureId id) async => true;

  @override
  Future<StoredParts> applyParts(FigureId id, FigureParts parts,
      {DateTime? analysedAt}) async {
    partsApplied[id] = parts;
    return StoredParts(result: parts, analysedAt: DateTime.utc(2026, 12, 20));
  }

  @override
  Future<StoredAnalysis?> applyAnalysisTo(
      DrawingId drawing, Map<FigureId, int> matches) async {
    this.matches.add(matches);
    return record;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Scanner implements PaperScanner {
  _Scanner({this.found = true});

  final bool found;
  final straightened = <PaperCorners>[];

  @override
  Future<PaperDetection> findPaper(Uint8List photo) async => PaperDetection(
      width: 400,
      height: 300,
      corners: PaperCorners.inset(400, 300, inset: 0.1),
      found: found,
      preview: photo);

  @override
  Future<Uint8List> straighten(Uint8List photo, PaperCorners corners,
      {int maxLongSide = 2048}) async {
    straightened.add(corners);
    return _jpeg;
  }
}

final _cat = FigureFinding(
    box: NormRect(0.05, 0.05, 0.3, 0.3), name: 'Mimi', role: DefaultRole.actor);

void main() {
  late _Library library;
  late _Segmenter segmenter;
  late FakeAnalyzer analyzer;

  FindFiguresChain chain(
          {FigureModel model = noFigureModel,
          PaperScanner? scanner,
          bool parts = false}) =>
      FindFiguresChain(
        findParts:
            parts ? FindParts(analyzer: analyzer, library: library) : null,
        straightenPhoto:
            StraightenPhoto(scanner: scanner ?? _Scanner(), library: library),
        analyzeDrawing: ai.AnalyzeDrawing(analyzer: analyzer, library: library),
        proposals: FigureProposals(
            library: library,
            segmenter: segmenter,
            cutter: _Cutter(),
            model: model),
      );

  setUp(() {
    library = _Library();
    segmenter = _Segmenter();
    analyzer = FakeAnalyzer([
      analysis([_cat])
    ]);
  });

  test('success: scan with the hint, cut with the model, saved', () async {
    final model = _BoxModel();
    final run = chain(model: model)
        .run(_drawing, hint: '  Die Katze heißt Mimi ', language: 'de');
    final events = await run.progress.toList();
    expect(events.map((e) => e.runtimeType), [
      Analysing,
      Analysed,
      Cutting,
      FiguresSaved,
    ]);
    expect((events[1] as Analysed).findings, 1);
    final saved = (events.last as FiguresSaved).figures;
    // The segmenter's figure takes the AI's name for it (the cut assist with the model).
    expect(saved, hasLength(1));
    // The AI's values for it (its name "Mimi") go in through the library.
    expect(library.matches.single, {saved.single.id: 0});
    expect(analyzer.sent.single.hint, 'Die Katze heißt Mimi');
    expect(analyzer.sent.single.language, 'de');
    expect(await run.done, same(events.last));
  });

  test('a failed scan goes on and cuts on the device alone', () async {
    analyzer = FakeAnalyzer([const AnalysisOffline()]);
    final run = chain(model: _BoxModel()).run(_drawing, language: 'en');
    final events = await run.progress.toList();
    expect(events.map((e) => e.runtimeType),
        [Analysing, AnalysisFailed, Cutting, FiguresSaved]);
    expect((events[1] as AnalysisFailed).failure, isA<AnalysisOffline>());
    expect((events.last as FiguresSaved).figures, hasLength(1));
  });

  test('the model failing takes the fallback: still saved', () async {
    final run =
        chain(model: _BoxModel(fail: true)).run(_drawing, language: 'en');
    final end = await run.done;
    expect(end, isA<FiguresSaved>());
    expect((end as FiguresSaved).figures, isNotEmpty);
  });

  test('without analysing: no request, cut and saved', () async {
    final run = chain().run(_drawing, analyze: false, language: 'en');
    final events = await run.progress.toList();
    expect(events.map((e) => e.runtimeType), [Cutting, FiguresSaved]);
    expect(analyzer.sent, isEmpty);
  });

  test('without a look the AI is not asked again; the parts step still runs',
      () async {
    analyzer = FakeAnalyzer([], drawingPartsAnswers: [
      [
        partsAnswer(['arm'])
      ]
    ]);
    final run = chain(model: _BoxModel(), parts: true)
        .run(_drawing, look: false, language: 'en');
    final events = await run.progress.toList();
    expect(events.map((e) => e.runtimeType),
        [Cutting, FindingParts, PartsFound, FiguresSaved]);
    expect(analyzer.sent, isEmpty);
  });

  group('only the parts of a saved picture (plan one-tap-from-anywhere)', () {
    Figure saved(String id, DefaultRole role) => Figure(
        id: FigureId(id),
        drawing: _drawing.id,
        name: id,
        defaultRole: role,
        box: PixelBox(x: 0, y: 0, width: 300, height: 400),
        createdAt: DateTime.utc(2026, 12, 20));

    test('asks for the actors that have none, and saves no figure', () async {
      analyzer = FakeAnalyzer([], drawingPartsAnswers: [
        [
          partsAnswer(['arm'], costUsd: 0.0003)
        ]
      ]);
      library.saved = [
        saved('has', DefaultRole.actor),
        saved('lacks', DefaultRole.actor),
        saved('tree', DefaultRole.fixed),
      ];
      library.withParts.add(const FigureId('has'));
      final run = chain(parts: true).findParts(_drawing, language: 'en');
      final events = await run.progress.toList();
      expect(events.map((e) => e.runtimeType),
          [FindingParts, PartsFound, FiguresSaved]);
      expect((events.first as FindingParts).actors, 1);
      expect((events.last as FiguresSaved).figures, isEmpty);
      expect(library.added, isEmpty);
      expect(library.partsApplied.keys, [const FigureId('lacks')]);
    });

    test('nothing to ask: ends at once', () async {
      library.saved = [saved('has', DefaultRole.actor)];
      library.withParts.add(const FigureId('has'));
      final events = await chain(parts: true)
          .findParts(_drawing, language: 'en')
          .progress
          .toList();
      expect(events.map((e) => e.runtimeType), [FiguresSaved]);
      // Without a parts step too.
      expect(await chain().findParts(_drawing, language: 'en').done,
          isA<FiguresSaved>());
    });
  });

  test('stopped after the scan: its answer is stored, nothing is cut',
      () async {
    analyzer.gate = Completer<void>();
    final run = chain().run(_drawing, language: 'en');
    await Future<void>.delayed(Duration.zero);
    run.cancel();
    analyzer.gate!.complete();
    expect(await run.done, isA<FindStopped>());
    expect(library.record, isNotNull);
    expect(library.added, isEmpty);
  });

  test('stopped while cutting: nothing is saved', () async {
    segmenter.gate = Completer<void>();
    final run = chain().run(_drawing, analyze: false, language: 'en');
    await Future<void>.delayed(Duration.zero);
    run.cancel();
    segmenter.gate!.complete();
    expect(await run.done, isA<FindStopped>());
    expect(library.added, isEmpty);
  });

  test('save off: counts the figures, stores none', () async {
    final run =
        chain(model: _BoxModel()).run(_drawing, language: 'en', save: false);
    final end = await run.done;
    expect(end, isA<FiguresFound>());
    expect((end as FiguresFound).count, 1);
    expect(library.added, isEmpty);
  });

  test('a failing segmenter ends with FindFailed', () async {
    segmenter.fail = true;
    final run = chain().run(_drawing, analyze: false, language: 'en');
    expect(await run.done, isA<FindFailed>());
  });

  test('the estimate sums the scans with the hint; straighten keeps corners',
      () async {
    final c = chain();
    expect(await c.estimate([_drawing, _drawing], hint: 'Mimi', language: 'de'),
        closeTo(0.008, 1e-9));
    final scanner = _Scanner(found: false);
    final notFound = await chain(scanner: scanner).straighten(_jpeg);
    expect(notFound, isA<PaperNotFound>());
    final corners = PaperCorners.inset(400, 300, inset: 0.2);
    final done =
        await chain(scanner: scanner).straighten(_jpeg, corners: corners);
    expect(done, isA<Straightened>());
    expect(scanner.straightened.single, corners);
  });

  group('the parts step (plan mouths)', () {
    // The one-tap chain asks per drawing (oneTapPartsAsking).
    setUp(() => analyzer = FakeAnalyzer([
          analysis([_cat])
        ], drawingPartsAnswers: [
          [
            partsAnswer(['arm'],
                mouth: NormRect(0.4, 0.2, 0.6, 0.3), costUsd: 0.0003)
          ]
        ]));

    test('after the save, every actor gets its parts and mouth', () async {
      final run =
          chain(model: _BoxModel(), parts: true).run(_drawing, language: 'de');
      final events = await run.progress.toList();
      expect(events.map((e) => e.runtimeType), [
        Analysing,
        Analysed,
        Cutting,
        FindingParts,
        PartsFound,
        FiguresSaved,
      ]);
      final found = events[4] as PartsFound;
      expect((found.found, found.partly), (1, false));
      expect(found.spentUsd, closeTo(0.0003, 1e-12));
      expect(library.partsApplied.values.single.mouth,
          NormRect(0.4, 0.2, 0.6, 0.3));
    });

    test('scenery (fixed after the scan) is not asked', () async {
      library.roleAfterScan = DefaultRole.fixed;
      final events = await chain(model: _BoxModel(), parts: true)
          .run(_drawing, language: 'de')
          .progress
          .toList();
      expect(events.whereType<FindingParts>(), isEmpty);
      expect(analyzer.drawingPartsSent, isEmpty);
    });

    test('a failed request still ends with the figures saved', () async {
      analyzer = FakeAnalyzer([
        analysis([_cat])
      ], drawingPartsAnswers: [
        const AnalysisNoCredit()
      ]);
      final run =
          chain(model: _BoxModel(), parts: true).run(_drawing, language: 'en');
      final events = await run.progress.toList();
      expect((events[4] as PartsFound).partly, isTrue);
      expect(await run.done, isA<FiguresSaved>());
    });

    test('a parts step that throws still ends with the figures saved',
        () async {
      library.failReadBack = true;
      final run =
          chain(model: _BoxModel(), parts: true).run(_drawing, language: 'en');
      final events = await run.progress.toList();
      expect(events.whereType<PartsFound>().single.partly, isTrue);
      expect(await run.done, isA<FiguresSaved>());
    });

    test('without analysing there is no parts step', () async {
      final events = await chain(model: _BoxModel(), parts: true)
          .run(_drawing, analyze: false, language: 'en')
          .progress
          .toList();
      expect(events.map((e) => e.runtimeType), [Cutting, FiguresSaved]);
      expect(analyzer.drawingPartsSent, isEmpty);
    });

    test('a stop during the parts step ends the run stopped; sent answers kept',
        () async {
      final run =
          chain(model: _BoxModel(), parts: true).run(_drawing, language: 'en');
      final listening = run.progress.listen((e) {
        if (e is FindingParts) run.cancel();
      });
      expect(await run.done, isA<FindStopped>());
      await listening.cancel();
      // Stopped before or after the drawing's request (the use case's tests stop it while one
      // runs): every answer that came is stored.
      expect(library.partsApplied, hasLength(analyzer.drawingPartsSent.length));
    });

    test('the estimate adds the parts bound per picture', () async {
      expect(
          await chain(parts: true)
              .estimate([_drawing, _drawing], hint: 'Mimi', language: 'de'),
          // Per drawing: two requests of up to eight actors bound twelve per picture.
          closeTo(2 * (0.004 + 0.002 * 2), 1e-9));
      expect(await chain().partsBoundUsd(language: 'de'), 0);
    });
  });
}
