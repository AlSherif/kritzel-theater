// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart';

import '../domain/apply_rules.dart';
import '../domain/drawing_analysis.dart';
import '../domain/figure.dart';
import '../domain/finding_match.dart';
import '../domain/ids.dart';
import '../domain/stored_analysis.dart';
import 'analysis_codec.dart';
import 'drawings_database.dart';
import 'library_access.dart';
import 'metadata_access.dart';

part 'scan_record_access.g.dart';

/// The AI scan's record per drawing in `drawings.sqlite` (ADR-0017; architecture review A11) and
/// the rules that apply it to the drawing's figures and descriptions. Only this accessor queries
/// the record's table; figures and metadata it changes through [LibraryAccess] and
/// [MetadataAccess]. It opens no transaction: [DriftDrawingLibrary] runs it inside one.
@DriftAccessor(tables: [DrawingAnalyses])
class ScanRecordAccess extends DatabaseAccessor<DrawingsDatabase>
    with _$ScanRecordAccessMixin {
  ScanRecordAccess(super.attachedDatabase, this._library, this._metadata,
      {Future<StoredAssessment?> Function(FigureId figure)? assessmentOf,
      Future<void> Function(FigureId figure)? supersedeAssessment})
      : _assessmentOf = assessmentOf,
        _supersedeAssessment = supersedeAssessment;

  final LibraryAccess _library;
  final MetadataAccess _metadata;

  /// A figure's assessment record (plan ask-the-ai-again), for the "before" of a field an
  /// assessment set after the previous scan ([latestApplied]); null: none is read.
  final Future<StoredAssessment?> Function(FigureId figure)? _assessmentOf;

  /// Drops a figure's assessment record once [applyTo] applied an older scan's finding over it
  /// (the scan entry then holds the "before"); a record of a newer version stays.
  final Future<void> Function(FigureId figure)? _supersedeAssessment;

  Future<DrawingAnalysisRow?> _row(DrawingId drawing) =>
      (select(drawingAnalyses)..where((t) => t.drawingId.equals(drawing.value)))
          .getSingleOrNull();

  /// When each analysed drawing's record was made, by drawing id.
  Future<Map<String, DateTime>> analysedAtByDrawing() async => {
        for (final row in await (selectOnly(drawingAnalyses)
              ..addColumns(
                  [drawingAnalyses.drawingId, drawingAnalyses.analysedAt]))
            .get())
          row.read(drawingAnalyses.drawingId)!:
              row.read(drawingAnalyses.analysedAt)!,
      };

  /// When [drawing]'s record was made; null if it has none.
  Future<DateTime?> analysedAt(DrawingId drawing) async =>
      (await _row(drawing))?.analysedAt;

  /// [id]'s record, with the findings whose figure was deleted since open again (so a new cut
  /// of it can take it; code review).
  Future<StoredAnalysis?> analysis(DrawingId id) async {
    final row = await _row(id);
    final stored = row == null ? null : storedAnalysisFromRow(row);
    if (stored == null) return null;
    return reopenDeletedFindings(stored, {
      for (final f in await _library.readFigures(drawing: id, withPlates: true))
        f.id
    });
  }

  /// Whether [drawing]'s record was written by a newer version.
  Future<bool> newer(DrawingId drawing) async {
    final row = await _row(drawing);
    return row != null && isNewerAnalysisRecord(row);
  }

  /// Throws a [StateError] if [drawing]'s record was written by a newer version: it is never
  /// replaced (architecture review A8; as the descriptions, plan figure-parts).
  Future<void> refuseNewer(DrawingId drawing) async {
    if (await newer(drawing)) {
      throw StateError('The scan record was written by a newer version');
    }
  }

  Future<void> _write(DrawingId drawing, StoredAnalysis stored) =>
      into(drawingAnalyses)
          .insertOnConflictUpdate(storedAnalysisToRow(drawing, stored));

  /// Deletes [figure] (a cut-out matched to a finding) and records its finding as rejected
  /// ([DrawingLibrary.putBackIntoBackground]). Under a newer version's record the figure is only
  /// deleted: the record is read but never rewritten (ADR-0026), as when it read as none.
  Future<void> putBack(Figure figure) async {
    if (await newer(figure.drawing)) return _library.deleteFigure(figure.id);
    final record = await analysis(figure.drawing);
    final rejected = record == null ? null : rejectFinding(record, figure.id);
    if (rejected == null) {
      throw ArgumentError('Not matched to a finding: ${figure.id.value}');
    }
    await _library.deleteFigure(figure.id);
    await _write(figure.drawing, rejected);
  }

  /// [DrawingLibrary.applyAnalysis] of [drawing] (its row [owner]).
  Future<StoredAnalysis> apply(
      DrawingRow owner, DrawingAnalysis analysis, DateTime analysedAt,
      {required DateTime now}) async {
    final drawing = DrawingId(owner.id);
    await refuseNewer(drawing);
    final previous = await this.analysis(drawing);
    // Plates aren't matched: their box is the whole drawing, which would take any big finding
    // away from the figure it means (code review).
    final figures = await _library.readFigures(drawing: drawing);
    final matches = matchFindings([
      for (final f in figures)
        normalizedBox(f.box, owner.widthPx, owner.heightPx),
    ], [
      for (final f in analysis.figures) f.box
    ]);
    final (:after, change: drawingChange) = applyDrawingFindings(
        (await _metadata.drawingMetadata(drawing))?.description,
        analysis.drawing,
        previous?.applied,
        descriptionReadable:
            !await _metadata.drawingDescriptionUnreadable(drawing));
    if (drawingChange != null) {
      await _metadata.writeDrawingDescription(drawing, after!, now);
    }
    final applied = <AppliedFigure>[];
    for (final (i, figure) in figures.indexed) {
      final finding = matches[i];
      if (finding == null) continue;
      applied.add(await _applyFinding(
          figure,
          analysis.figures[finding],
          finding,
          latestApplied(figure.id,
              scan: previous, assessment: await _assessmentOf?.call(figure.id)),
          now));
    }
    final used = matches.values.toSet();
    final stored = StoredAnalysis(
      analysis: analysis,
      analysedAt: analysedAt,
      applied: AppliedAnalysis(
        drawing: drawingChange,
        figures: applied,
        unmatched: [
          for (var j = 0; j < analysis.figures.length; j++)
            if (!used.contains(j)) j,
        ],
      ),
    );
    await _write(drawing, stored);
    return stored;
  }

  /// [DrawingLibrary.applyAnalysisTo].
  Future<StoredAnalysis?> applyTo(DrawingId drawing, Map<FigureId, int> matches,
      {required DateTime now}) async {
    // A newer version's record is read but never rewritten (ADR-0026): nothing is applied, as
    // when it read as none (architecture review A8).
    if (await newer(drawing)) return null;
    final record = await analysis(drawing);
    if (record == null) return null;
    final findings = record.analysis.figures;
    final applied = [...record.applied.figures];
    final used = {for (final f in applied) f.finding};
    for (final MapEntry(key: id, value: finding) in matches.entries) {
      if (finding < 0 ||
          finding >= findings.length ||
          used.contains(finding) ||
          record.applied.rejected.contains(finding) ||
          record.applied.of(id) != null) {
        continue;
      }
      final figure = await _library.readFigure(id);
      if (figure == null || figure.drawing != drawing) continue;
      // A figure the family asked the AI again about: the scan entry takes the assessment's
      // "before" along and replaces the record, whose time would otherwise look newer than the
      // scan's (plan ask-the-ai-again).
      final assessed = await _assessmentOf?.call(id);
      applied.add(await _applyFinding(figure, findings[finding], finding,
          latestApplied(id, assessment: assessed), now));
      if (assessed != null) await _supersedeAssessment?.call(id);
      used.add(finding);
    }
    final updated = StoredAnalysis(
      analysis: record.analysis,
      analysedAt: record.analysedAt,
      applied: AppliedAnalysis(
        drawing: record.applied.drawing,
        figures: applied,
        unmatched: [
          for (final j in record.applied.unmatched)
            if (!used.contains(j)) j,
        ],
        rejected: record.applied.rejected,
        unknown: record.applied.unknown,
      ),
    );
    await _write(drawing, updated);
    return updated;
  }

  /// Applies [finding] (index [index]) to [figure] by the rules of [applyFinding], and stores
  /// what changed.
  Future<AppliedFigure> _applyFinding(Figure figure, FigureFinding finding,
      int index, AppliedFigure? previous, DateTime now) async {
    final result = applyFinding(
        figure,
        (await _metadata.figureMetadata(figure.id))?.description,
        finding,
        index,
        previous,
        descriptionReadable:
            !await _metadata.figureDescriptionUnreadable(figure.id));
    if (result.figure case final updated?) {
      await _library.writeFigure(updated);
    }
    if (result.description case final description?) {
      await _metadata.writeFigureDescription(figure.id, description, now);
    }
    return result.applied;
  }

  /// Deletes every record.
  Future<void> deleteAll() => delete(drawingAnalyses).go();
}
