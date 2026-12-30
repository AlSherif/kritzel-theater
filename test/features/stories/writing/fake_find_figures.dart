// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart'
    show AnalysisOffline;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';

/// Answers each run as the chain does: the AI scan (stored, or failing), then an actor and the
/// scenery cut and saved; cancel ends after the running step. [hold] keeps the cut of every
/// picture waiting until completed. With [parts], a run that analyses reports the parts step
/// ([partsFor]: what each picture's step reports; default: every actor found, nothing spent).
class FakeFindFigures implements FindFigures {
  FakeFindFigures(this.h);

  final LibraryTabHarness h;
  final hints = <String?>[];
  final analysed = <bool>[];
  final failScan = <int>{};
  Completer<void>? hold;
  double? scanCost = 0.004;

  /// The parts bound per picture ([partsBoundUsd]); null: can't be estimated.
  double? partsBound = 0.006;

  /// Whether runs that analyse have a parts step.
  bool parts = false;

  /// The parts step's report per picture index.
  final partsFor = <int, PartsFound>{};

  /// The pictures only the parts step ran on ([findParts]).
  final partsOnly = <DrawingId>[];

  /// The budget each run was given.
  final partsBudgets = <double?>[];

  /// How many of the next photos without corners have no paper found (the crop step).
  int paperNotFound = 0;

  /// The corners each straighten was given (null: found by the app).
  final corners = <PaperCorners?>[];

  /// Stores every readable photo as a drawing; an empty photo is unreadable.
  @override
  Future<StraightenOutcome?> straighten(Uint8List photo,
      {PaperCorners? corners, bool Function()? cancelled}) async {
    this.corners.add(corners);
    if (photo.isEmpty) return const PhotoUnreadable();
    if (corners == null && paperNotFound > 0) {
      paperNotFound--;
      return PaperNotFound(PaperDetection(
          width: 300,
          height: 200,
          corners: PaperCorners.inset(300, 200, inset: 0.1),
          found: false,
          preview: libraryTestPng));
    }
    return Straightened(await h.library.addDrawing(libraryTestJpeg));
  }

  @override
  Future<double?> estimate(List<Drawing> drawings,
          {String? hint, required String language}) async =>
      scanCost == null
          ? null
          : (scanCost! + (parts ? partsBound ?? 0 : 0)) * drawings.length;

  @override
  Future<double?> partsBoundUsd({required String language}) async =>
      parts ? partsBound : 0;

  @override
  FindFiguresRun findParts(Drawing drawing,
      {required String language, double? partsBudgetUsd}) {
    partsOnly.add(drawing.id);
    partsBudgets.add(partsBudgetUsd);
    final run = FindFiguresRun(drawing);
    unawaited(() async {
      if (parts) {
        run.report(const FindingParts(1));
        run.report(partsFor[hints.length + partsOnly.length - 1] ??
            const PartsFound(found: 1));
        if (run.cancelled) return run.finish(const FindStopped());
      }
      return run.finish(FiguresSaved(const []));
    }());
    return run;
  }

  @override
  FindFiguresRun run(Drawing drawing,
      {bool analyze = true,
      bool look = true,
      String? hint,
      required String language,
      bool save = true,
      double? partsBudgetUsd}) {
    final index = hints.length;
    hints.add(hint);
    analysed.add(analyze && look);
    partsBudgets.add(partsBudgetUsd);
    final run = FindFiguresRun(drawing);
    unawaited(() async {
      if (analyze && look) {
        run.report(const Analysing());
        if (failScan.contains(index)) {
          run.report(const AnalysisFailed(AnalysisOffline()));
        } else {
          await h.library.applyAnalysis(
              drawing.id,
              DrawingAnalysis(
                  formatVersion: 2,
                  model: 'test/model',
                  language: language,
                  drawing: DrawingFindings(
                      title: 'Garden',
                      stageSetTitle: 'In the garden',
                      setting: 'a garden'),
                  figures: const []));
          run.report(const Analysed(2));
        }
        if (run.cancelled) return run.finish(const FindStopped());
      }
      run.report(const Cutting());
      if (hold case final hold?) await hold.future;
      if (run.cancelled) return run.finish(const FindStopped());
      final saved = await h.library.saveFigures(drawing.id, [
        h.draft(DefaultRole.actor, index == 0 ? 'Mimi' : 'Rex', height: 120),
        h.draft(DefaultRole.fixed, 'Tree', height: 180, x: 80),
      ]);
      if (analyze && parts) {
        run.report(const FindingParts(1));
        run.report(partsFor[index] ?? const PartsFound(found: 1));
        if (run.cancelled) return run.finish(const FindStopped());
      }
      return run.finish(FiguresSaved(saved));
    }());
    return run;
  }
}
