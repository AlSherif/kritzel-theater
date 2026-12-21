// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart';

import '../domain/apply_rules.dart';
import '../domain/drawing_analysis.dart';
import '../domain/ids.dart';
import '../domain/stored_analysis.dart';
import 'drawings_database.dart';
import 'figure_assessment_codec.dart';
import 'library_access.dart';
import 'metadata_access.dart';

part 'figure_assessment_access.g.dart';

/// The assessment record per figure in `drawings.sqlite` (plan ask-the-ai-again; one accessor
/// per concern, architecture review A11) and the rule that applies it to the figure. Only this
/// accessor queries the record's table. It opens no transaction: [DriftDrawingLibrary] runs it
/// inside one.
@DriftAccessor(tables: [FigureAssessments])
class FigureAssessmentAccess extends DatabaseAccessor<DrawingsDatabase>
    with _$FigureAssessmentAccessMixin {
  FigureAssessmentAccess(
      super.attachedDatabase, this._library, this._metadata, this._scanOf);

  final LibraryAccess _library;
  final MetadataAccess _metadata;

  /// The scan record of a drawing (for the "before" of a field the scan set last).
  final Future<StoredAnalysis?> Function(DrawingId drawing) _scanOf;

  Future<FigureAssessmentRow?> _row(FigureId id) =>
      (select(figureAssessments)..where((t) => t.figureId.equals(id.value)))
          .getSingleOrNull();

  Future<StoredAssessment?> record(FigureId id) async {
    final row = await _row(id);
    return row == null ? null : storedAssessmentFromRow(row);
  }

  /// Deletes figure [id]'s record unless a newer version wrote it (`ScanRecordAccess.applyTo`).
  Future<void> supersede(FigureId id) async {
    if (await newer(id)) return;
    await (delete(figureAssessments)..where((t) => t.figureId.equals(id.value)))
        .go();
  }

  /// Whether figure [id]'s assessment record was written by a newer version.
  Future<bool> newer(FigureId id) async {
    final row = await _row(id);
    return row != null && isNewerAssessmentRecord(row);
  }

  /// [DrawingLibrary.applyFigureAssessment].
  Future<StoredAssessment> apply(FigureId id, FigureAssessment assessment,
      {required DateTime assessedAt, required DateTime now}) async {
    final figure = await _library.readFigure(id);
    if (figure == null) throw ArgumentError('Unknown figure: ${id.value}');
    if (figure.isPlate) {
      throw ArgumentError('A background plate is not assessed: ${id.value}');
    }
    // A record of a newer version is never replaced (architecture review A8).
    if (await newer(id)) {
      throw StateError('The assessment record was written by a newer version');
    }
    final previous = latestApplied(id,
        scan: await _scanOf(figure.drawing), assessment: await record(id));
    final result = applyAssessment(figure,
        (await _metadata.figureMetadata(id))?.description, assessment, previous,
        descriptionReadable: !await _metadata.figureDescriptionUnreadable(id));
    if (result.figure case final updated?) {
      await _library.writeFigure(updated);
    }
    if (result.description case final description?) {
      await _metadata.writeFigureDescription(id, description, now);
    }
    final stored = StoredAssessment(
        assessment: assessment,
        assessedAt: assessedAt,
        applied: result.applied);
    await into(figureAssessments)
        .insertOnConflictUpdate(storedAssessmentToRow(id, stored));
    return stored;
  }

  /// Deletes every record.
  Future<void> deleteAll() => delete(figureAssessments).go();

  /// The records of [ids] as rows, to be written again with [restore] after a save replaced
  /// the figures' rows (the replace takes them along by cascade). Rows are kept as they are, so
  /// a newer version's record survives unread.
  Future<List<FigureAssessmentRow>> rowsOf(Iterable<FigureId> ids) =>
      (select(figureAssessments)
            ..where((t) => t.figureId.isIn([for (final id in ids) id.value])))
          .get();

  /// Writes [rows] back (see [rowsOf]).
  Future<void> restore(List<FigureAssessmentRow> rows) => batch(
      (batch) => batch.insertAllOnConflictUpdate(figureAssessments, rows));
}
