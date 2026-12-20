// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/resources/resources.dart'
    show SampleFiles;

import 'drawing_analysis.dart';
import 'figure.dart';
import 'ids.dart';

/// A cut-out of a sample drawing: its fixed [id], the [draft] the review saves for it (the
/// values before the AI's, the family's marks; `draftOf`) and the finding of the drawing's scan
/// record it shows ([finding]; null for none), which the library applies after the save as the
/// review does.
typedef SampleCutOut = ({FigureId id, FigureDraft draft, int? finding});

/// A background plate of a sample drawing: its fixed [id], the opaque [jpeg] of the drawing's
/// size and the cut-outs it paints out ([removed]); one that paints out every cut-out is the
/// drawing's automatic plate (`AllCutOutsRemoved`), the others are made on request
/// (`ChosenRemoved`).
typedef SamplePlate = ({FigureId id, Uint8List jpeg, Set<FigureId> removed});

/// One sample drawing of the app's sample pack (plan sample-stories): a scanned drawing with a
/// fixed [id], its image ([jpeg], as captured), the AI scan's record ([analysis], made at
/// [analysedAt]; null: never analysed), its [cutOuts] in save order and the [plates] its sample
/// stage sets stand on. Without an automatic plate among them the library paints one, as for
/// every scanned drawing without one.
final class SampleDrawing {
  SampleDrawing({
    required this.id,
    required this.jpeg,
    this.analysis,
    this.analysedAt,
    List<SampleCutOut> cutOuts = const [],
    List<SamplePlate> plates = const [],
  })  : cutOuts = List.unmodifiable(cutOuts),
        plates = List.unmodifiable(plates) {
    if ((analysis == null) != (analysedAt == null)) {
      throw ArgumentError('An analysis comes with its time');
    }
    final ids = {for (final c in cutOuts) c.id};
    if (ids.length != cutOuts.length) {
      throw ArgumentError('A cut-out is listed twice');
    }
    for (final plate in plates) {
      if (ids.contains(plate.id) ||
          plate.removed.isEmpty ||
          plate.removed.any((r) => !ids.contains(r))) {
        throw ArgumentError('A plate paints out some of its own cut-outs');
      }
    }
    if ({for (final p in plates) p.id}.length != plates.length ||
        plates.where((p) => p.removed.length == ids.length).length > 1) {
      throw ArgumentError('Plates are listed once, the automatic one at most');
    }
    for (final c in cutOuts) {
      if (c.draft.id != null) throw ArgumentError('A sample cut-out is new');
      final finding = c.finding;
      if (finding != null &&
          (analysis == null ||
              finding < 0 ||
              finding >= analysis!.figures.length)) {
        throw ArgumentError('No finding $finding in the analysis');
      }
    }
  }

  final DrawingId id;
  final Uint8List jpeg;
  final DrawingAnalysis? analysis;
  final DateTime? analysedAt;
  final List<SampleCutOut> cutOuts;
  final List<SamplePlate> plates;
}

/// Installs `drawings`' part of the app's sample pack (plan sample-stories, Decision 2): the
/// sample drawings with their cut-outs, plates, descriptions and scan records, each under its
/// fixed id. The composition root runs it once per new pack after the first frame; `drawings`
/// writes only its own data (ADR-0004).
abstract interface class SampleDrawings {
  /// Installs the sample drawings [ids] from [files] (the pack's `drawings/` folder: per drawing
  /// `<id>.json` and the images it names). A drawing already in the library is left as it is,
  /// never overwritten (the family may have changed it). Returns the ids of [ids] that are in
  /// the library now (installed or already there); one that failed (a missing or broken file,
  /// a store error) is left out and nothing of it stays.
  Future<Set<String>> install(SampleFiles files, Iterable<String> ids);
}
