// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/analyze_drawing_use_case.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/library/library_model.dart';

import 'fake_analyzer.dart';

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);

final _drawing = Drawing(
    id: DrawingId('d1'),
    createdAt: DateTime.utc(2026, 12, 20),
    widthPx: 400,
    heightPx: 300);

class _Library implements DrawingLibrary {
  bool canStore = true;
  bool imageGone = false;
  bool failApply = false;
  final applied = <DrawingAnalysis>[];

  @override
  Future<Uint8List?> drawingBytes(DrawingId id) async =>
      imageGone ? null : _jpeg;

  @override
  Future<bool> canStoreAnalysis(DrawingId drawing) async => canStore;

  @override
  Future<StoredAnalysis> applyAnalysis(DrawingId id, DrawingAnalysis analysis,
      {DateTime? analysedAt}) async {
    if (failApply) throw StateError('newer description');
    applied.add(analysis);
    return StoredAnalysis(
        analysis: analysis,
        analysedAt: DateTime.utc(2026, 12, 20),
        applied: AppliedAnalysis());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Library library;
  setUp(() => library = _Library());

  test('sends the drawing in the language, stores and applies the answer',
      () async {
    final analyzer = FakeAnalyzer([analysis(const [])]);
    final outcome = await AnalyzeDrawing(analyzer: analyzer, library: library)(
        _drawing,
        language: 'de');
    expect(outcome, isA<Analysed>());
    expect(analyzer.sent.single.language, 'de');
    expect(analyzer.sent.single.width, 400);
    expect(library.applied, hasLength(1));
  });

  test('an answer that arrives after the caller left is still stored',
      () async {
    final analyzer = FakeAnalyzer([analysis(const [])])
      ..gate = Completer<void>();
    final running = AnalyzeDrawing(analyzer: analyzer, library: library)(
        _drawing,
        language: 'en');
    // The caller leaves (nothing to cancel: the request is paid for).
    analyzer.gate!.complete();
    expect(await running, isA<Analysed>());
    expect(library.applied, hasLength(1));
  });

  test('a failure of the request is returned as it is', () async {
    final analyzer = FakeAnalyzer([const AnalysisOffline()]);
    final outcome = await AnalyzeDrawing(analyzer: analyzer, library: library)(
        _drawing,
        language: 'en');
    expect((outcome as AnalyzeFailed).failure, isA<AnalysisOffline>());
    expect(library.applied, isEmpty);
  });

  test('a record of a newer version: nothing sent, AnalysisNotStored',
      () async {
    library.canStore = false;
    final analyzer = FakeAnalyzer([analysis(const [])]);
    final outcome = await AnalyzeDrawing(analyzer: analyzer, library: library)(
        _drawing,
        language: 'en');
    expect((outcome as AnalyzeFailed).failure, isA<AnalysisNotStored>());
    expect(analyzer.sent, isEmpty);
  });

  test('a description of a newer version on apply: AnalysisNotStored',
      () async {
    library.failApply = true;
    final outcome = await AnalyzeDrawing(
        analyzer: FakeAnalyzer([analysis(const [])]),
        library: library)(_drawing, language: 'en');
    expect((outcome as AnalyzeFailed).failure, isA<AnalysisNotStored>());
  });

  test('a missing image: nothing sent, AnalysisImageUnusable', () async {
    library.imageGone = true;
    final analyzer = FakeAnalyzer([analysis(const [])]);
    final useCase = AnalyzeDrawing(analyzer: analyzer, library: library);
    final outcome = await useCase(_drawing, language: 'en');
    expect((outcome as AnalyzeFailed).failure, isA<AnalysisImageUnusable>());
    expect(analyzer.sent, isEmpty);
    expect(
        await useCase.estimate(() => useCase.inputOf(_drawing, 'en')), isNull);
  });

  test('estimate: the analyzer\'s cost for the input', () async {
    final analyzer = FakeAnalyzer([analysis(const [])]);
    final useCase = AnalyzeDrawing(analyzer: analyzer, library: library);
    final cost = await useCase.estimate(() => useCase.inputOf(_drawing, 'en'));
    expect(cost!.maxUsd, 0.004);
    expect(analyzer.estimates, 1);
  });
}
