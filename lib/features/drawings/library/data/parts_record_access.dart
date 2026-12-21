// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart';

import '../domain/drawing_analysis.dart';
import '../domain/ids.dart';
import '../domain/metadata.dart';
import '../domain/stored_analysis.dart';
import 'drawings_database.dart';
import 'library_access.dart';
import 'metadata_access.dart';
import 'parts_record_codec.dart';

part 'parts_record_access.g.dart';

/// The parts record per figure in `drawings.sqlite` (plan figure-parts; architecture review A11)
/// and the rule that applies it to the figure's description. Only this accessor queries the
/// record's table. It opens no transaction: [DriftDrawingLibrary] runs it inside one.
@DriftAccessor(tables: [FigurePartAnalyses])
class PartsRecordAccess extends DatabaseAccessor<DrawingsDatabase>
    with _$PartsRecordAccessMixin {
  PartsRecordAccess(super.attachedDatabase, this._library, this._metadata);

  final LibraryAccess _library;
  final MetadataAccess _metadata;

  Future<FigurePartAnalysisRow?> _row(FigureId id) =>
      (select(figurePartAnalyses)..where((t) => t.figureId.equals(id.value)))
          .getSingleOrNull();

  Future<StoredParts?> record(FigureId id) async {
    final row = await _row(id);
    return row == null ? null : storedPartsFromRow(row);
  }

  /// Whether figure [id]'s parts record was written by a newer version.
  Future<bool> newer(FigureId id) async {
    final row = await _row(id);
    return row != null && isNewerPartsRecord(row);
  }

  /// [DrawingLibrary.applyParts].
  Future<StoredParts> apply(FigureId id, FigureParts parts,
      {required DateTime analysedAt, required DateTime now}) async {
    final figure = await _library.readFigure(id);
    if (figure == null) throw ArgumentError('Unknown figure: ${id.value}');
    if (figure.isPlate) {
      throw ArgumentError('A background plate has no parts: ${id.value}');
    }
    if (await _metadata.figureDescriptionUnreadable(id)) {
      throw StateError('The description was written by a newer version');
    }
    // A parts record of a newer version is never replaced (architecture review A8).
    if (await newer(id)) {
      throw StateError('The parts record was written by a newer version');
    }
    final current = (await _metadata.figureMetadata(id))?.description;
    final previous = await record(id);
    final before = previous?.firstBefore(current) ??
        (parts: current?.parts ?? const <PartFinding>[], mouth: current?.mouth);
    final stored = StoredParts(
      result: parts,
      analysedAt: analysedAt,
      before: before.parts,
      beforeMouth: before.mouth,
    );
    // Asked for, so it replaces the parts the family changed too (their mark goes).
    final base = current ?? FigureDescription(source: DescriptionSource.ai);
    await _metadata.writeFigureDescription(
        id,
        base
            .withFieldFrom(
                FigureDescriptionField.parts,
                FigureDescription(
                    parts: parts.parts,
                    mouth: parts.mouth,
                    source: DescriptionSource.ai))
            .copyWith(editedByFamily: {
          for (final f in base.editedByFamily)
            if (f != FigureDescriptionField.parts) f,
        }),
        now);
    await into(figurePartAnalyses)
        .insertOnConflictUpdate(storedPartsToRow(id, stored));
    return stored;
  }

  /// Deletes every record.
  Future<void> deleteAll() => delete(figurePartAnalyses).go();
}
