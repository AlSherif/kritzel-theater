// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart';

import '../domain/apply_rules.dart';
import '../domain/figure.dart';
import '../domain/ids.dart';
import '../domain/metadata.dart';
import 'drawings_database.dart';
import 'library_access.dart';
import 'metadata_codec.dart';

part 'metadata_access.g.dart';

/// The metadata rows of figures and drawings in `drawings.sqlite` (ADR-0014; architecture review
/// A11): descriptions and measured looks. Only this accessor queries these tables. It opens no
/// transaction: its callers run it inside theirs.
@DriftAccessor(tables: [FigureMetadataEntries, DrawingMetadataEntries])
class MetadataAccess extends DatabaseAccessor<DrawingsDatabase>
    with _$MetadataAccessMixin {
  MetadataAccess(super.attachedDatabase);

  Future<FigureMetadataRow?> _figureRow(FigureId id) =>
      (select(figureMetadataEntries)..where((t) => t.figureId.equals(id.value)))
          .getSingleOrNull();

  Future<DrawingMetadataRow?> _drawingRow(DrawingId id) =>
      (select(drawingMetadataEntries)
            ..where((t) => t.drawingId.equals(id.value)))
          .getSingleOrNull();

  Future<FigureMetadata?> figureMetadata(FigureId id) async {
    final row = await _figureRow(id);
    return row == null ? null : figureMetadataFromRow(row);
  }

  Future<DrawingMetadata?> drawingMetadata(DrawingId id) async {
    final row = await _drawingRow(id);
    return row == null ? null : drawingMetadataFromRow(row);
  }

  /// Every figure's and every drawing's metadata, by id: one read each for a whole library.
  Future<({Map<String, FigureMetadata> figures, Map<String, DrawingMetadata> drawings})>
      allMetadata() async => (
            figures: {
              for (final row in await select(figureMetadataEntries).get())
                row.figureId: figureMetadataFromRow(row),
            },
            drawings: {
              for (final row in await select(drawingMetadataEntries).get())
                row.drawingId: drawingMetadataFromRow(row),
            },
          );

  /// Whether [id]'s stored description must not be replaced by this version: it can't be read
  /// (a broken value), or a newer version wrote it (read as far as it is understood, never
  /// rewritten in a lower version; ADR-0026).
  Future<bool> figureDescriptionUnreadable(FigureId id) async {
    final row = await _figureRow(id);
    final json = row?.descriptionJson;
    return json != null &&
        (isNewerDescription(json) ||
            figureMetadataFromRow(row!).description == null);
  }

  /// Whether [id]'s stored description must not be replaced by this version, by the rule of
  /// [figureDescriptionUnreadable].
  Future<bool> drawingDescriptionUnreadable(DrawingId id) async {
    final row = await _drawingRow(id);
    final json = row?.descriptionJson;
    return json != null &&
        (isNewerDescription(json) ||
            drawingMetadataFromRow(row!).description == null);
  }

  Future<void> writeFigureDescription(
      FigureId id, FigureDescription description, DateTime now) async {
    final (json, source) = encodeFigureDescription(description);
    await into(figureMetadataEntries).insert(
      FigureMetadataEntriesCompanion.insert(
        figureId: id.value,
        descriptionJson: Value(json),
        descriptionSource: Value(source),
        updatedAt: now,
      ),
      onConflict: DoUpdate((_) => FigureMetadataEntriesCompanion(
            descriptionJson: Value(json),
            descriptionSource: Value(source),
            updatedAt: Value(now),
          )),
    );
  }

  Future<void> writeDrawingDescription(
      DrawingId id, DrawingDescription description, DateTime now) async {
    final (json, source) = encodeDrawingDescription(description);
    await into(drawingMetadataEntries).insert(
      DrawingMetadataEntriesCompanion.insert(
        drawingId: id.value,
        descriptionJson: Value(json),
        descriptionSource: Value(source),
        updatedAt: now,
      ),
      onConflict: DoUpdate((_) => DrawingMetadataEntriesCompanion(
            descriptionJson: Value(json),
            descriptionSource: Value(source),
            updatedAt: Value(now),
          )),
    );
  }

  /// The description rule of [DrawingLibrary.setFigureDescription] for an existing figure.
  Future<FigureDescription> setFigureDescription(
      FigureId id, FigureDescription description,
      {required bool byFamily, required DateTime now}) async {
    // A description this version can't read (a newer format) is never replaced: the write
    // would lose every field it couldn't read (code review of PR #86).
    if (await figureDescriptionUnreadable(id)) {
      throw StateError('The description was written by a newer version');
    }
    final previous = (await figureMetadata(id))?.description;
    final next = byFamily
        ? figureDescriptionByFamily(previous, description)
        : (previous?.mergedWith(description) ?? description);
    await writeFigureDescription(id, next, now);
    return next;
  }

  /// The description rule of [DrawingLibrary.setDrawingDescription] for an existing drawing.
  Future<DrawingDescription> setDrawingDescription(
      DrawingId id, DrawingDescription description,
      {required bool byFamily, required DateTime now}) async {
    // As for a figure: a description this version can't read is never replaced.
    if (await drawingDescriptionUnreadable(id)) {
      throw StateError('The description was written by a newer version');
    }
    final previous = (await drawingMetadata(id))?.description;
    final next = byFamily
        ? drawingDescriptionByFamily(previous, description)
        : (previous?.mergedWith(description) ?? description);
    await writeDrawingDescription(id, next, now);
    return next;
  }

  /// Inserts the measurement of a new drawing.
  Future<void> insertMeasuredDrawing(
          DrawingId id, MeasuredDrawing measured, DateTime now) =>
      into(drawingMetadataEntries).insert(
          DrawingMetadataEntriesCompanion.insert(
              drawingId: id.value,
              measuredJson: Value(encodeMeasuredDrawing(measured)),
              measuredVersion: const Value(measuredVersion),
              updatedAt: now));

  /// Writes the metadata of added figures: each its cut's look ([looks]; none: measured again in
  /// the background). A figure without a look gets no row.
  Future<void> insertFigureMetadata(
      List<FigureId> ids, List<MeasuredLook?> looks, DateTime now) async {
    final rows = <FigureMetadataEntriesCompanion>[
      for (final (i, id) in ids.indexed)
        if (looks[i] case final measured?)
          FigureMetadataEntriesCompanion.insert(
            figureId: id.value,
            measuredJson: Value(encodeMeasuredLook(measured)),
            measuredVersion: const Value(measuredVersion),
            updatedAt: now,
          ),
    ];
    await batch((batch) => batch.insertAll(figureMetadataEntries, rows));
  }

  /// Writes the looks of a review save's figures [ids] ([looks], each its new cut's; none:
  /// measured again in the background). A [kept] figure keeps its row, description included,
  /// and only its look changes; one without a row gets one only for a look. The others are new
  /// ([insertFigureMetadata]).
  Future<void> writeSavedLooks(
      List<FigureId> ids, List<MeasuredLook?> looks, DateTime now,
      {required Set<FigureId> kept}) async {
    final rows = await figureRows(kept);
    final added = <FigureId>[];
    final addedLooks = <MeasuredLook?>[];
    for (final (i, id) in ids.indexed) {
      if (!kept.contains(id)) {
        added.add(id);
        addedLooks.add(looks[i]);
      } else if (looks[i] != null || rows.containsKey(id.value)) {
        await setMeasuredLook(id, looks[i], now);
      }
    }
    await insertFigureMetadata(added, addedLooks, now);
  }

  /// The metadata rows of the figures [ids], by figure id.
  Future<Map<String, FigureMetadataRow>> figureRows(
          Iterable<FigureId> ids) async =>
      {
        for (final row in await (select(figureMetadataEntries)
              ..where((t) => t.figureId.isIn([for (final id in ids) id.value])))
            .get())
          row.figureId: row,
      };

  /// Sets [id]'s measured look to [look] (null: none yet, measured in the background); a
  /// description stays.
  Future<void> setMeasuredLook(
      FigureId id, MeasuredLook? look, DateTime now) async {
    final json = look == null ? null : encodeMeasuredLook(look);
    final version = Value(look == null ? null : measuredVersion);
    await into(figureMetadataEntries).insert(
      FigureMetadataEntriesCompanion.insert(
        figureId: id.value,
        measuredJson: Value(json),
        measuredVersion: version,
        updatedAt: now,
      ),
      onConflict: DoUpdate((_) => FigureMetadataEntriesCompanion(
            measuredJson: Value(json),
            measuredVersion: version,
            updatedAt: Value(now),
          )),
    );
  }

  // The background measuring ([MetadataBackfill]).

  /// Per drawing (oldest first; never a saved backdrop's flat image) whether it and which of its
  /// figures have no measurement of the current rules. Drawings with nothing to measure are
  /// left out.
  Future<List<PendingMeasuring>> pendingMeasuring(LibraryAccess library) async {
    final drawingRows =
        await library.drawingRows(oldestFirst: true, measurable: true);
    final drawingMeasured = {
      for (final row in await select(drawingMetadataEntries).get())
        if (!needsMeasuring(row.measuredJson, row.measuredVersion))
          row.drawingId,
    };
    final figureMeasured = {
      for (final row in await select(figureMetadataEntries).get())
        if (!needsMeasuring(row.measuredJson, row.measuredVersion))
          row.figureId,
    };
    final figuresByDrawing = <String, List<Figure>>{};
    for (final figure in await library.readFigures(withPlates: true)) {
      if (figureMeasured.contains(figure.id.value)) continue;
      (figuresByDrawing[figure.drawing.value] ??= []).add(figure);
    }
    return [
      for (final row in drawingRows)
        if (!drawingMeasured.contains(row.id) ||
            figuresByDrawing.containsKey(row.id))
          (
            drawing: DrawingId(row.id),
            measureDrawing: !drawingMeasured.contains(row.id),
            figures: figuresByDrawing[row.id] ?? const [],
          ),
    ];
  }

  /// Stores background measurements of [drawing] and of its [figures], each only if it still
  /// has no measurement of the current rules and still exists; a figure's only if its box is
  /// still the measured cut's. A stored description is kept. Returns whether anything was
  /// written.
  Future<bool> storeMeasurements(LibraryAccess library, DrawingId drawing,
      {MeasuredDrawing? measured,
      Map<FigureId, MeasuredCut> figures = const {},
      required DateTime now}) async {
    var wrote = false;
    if (measured != null && await library.drawingRow(drawing) != null) {
      final row = await _drawingRow(drawing);
      if (row == null ||
          needsMeasuring(row.measuredJson, row.measuredVersion)) {
        final json = encodeMeasuredDrawing(measured);
        await into(drawingMetadataEntries).insert(
          DrawingMetadataEntriesCompanion.insert(
            drawingId: drawing.value,
            measuredJson: Value(json),
            measuredVersion: const Value(measuredVersion),
            updatedAt: now,
          ),
          onConflict: DoUpdate((_) => DrawingMetadataEntriesCompanion(
                measuredJson: Value(json),
                measuredVersion: const Value(measuredVersion),
                updatedAt: Value(now),
              )),
        );
        wrote = true;
      }
    }
    if (figures.isEmpty) return wrote;
    // A figure re-cut since it was measured has another box: its old look is not stored.
    final existing = await library.withBoxes(drawing, {
      for (final MapEntry(key: id, value: (look: _, :box)) in figures.entries)
        id: box,
    });
    final rows = await figureRows([for (final id in existing) FigureId(id)]);
    for (final MapEntry(key: id, value: (:look, box: _)) in figures.entries) {
      if (!existing.contains(id.value)) continue;
      final row = rows[id.value];
      if (row != null &&
          !needsMeasuring(row.measuredJson, row.measuredVersion)) {
        continue;
      }
      await setMeasuredLook(id, look, now);
      wrote = true;
    }
    return wrote;
  }

  /// Deletes every metadata row.
  Future<void> deleteAll() async {
    await delete(figureMetadataEntries).go();
    await delete(drawingMetadataEntries).go();
  }
}

/// A figure's background measurement and the box of the cut it measured.
typedef MeasuredCut = ({MeasuredLook look, PixelBox box});

/// A drawing with something to measure ([MetadataAccess.pendingMeasuring]).
typedef PendingMeasuring = ({
  DrawingId drawing,
  bool measureDrawing,
  List<Figure> figures,
});
