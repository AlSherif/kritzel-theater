// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:drift/drift.dart';

import '../domain/backdrop_handover.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import '../domain/saved_backdrop.dart';
import '../domain/stage_layout.dart';
import 'drawings_database.dart';
import 'library_access.dart';
import 'row_codec.dart';

part 'backdrop_handover_access.g.dart';

/// The M2.5 saved backdrops in `drawings.sqlite` (ADR-0013), read only for their handover to
/// `stories` (ADR-0015; architecture review A11), with their tags. Only this accessor queries
/// these tables. It opens no transaction: [DriftDrawingLibrary] runs it inside one.
@DriftAccessor(tables: [Backdrops, BackdropTags])
class BackdropHandoverAccess extends DatabaseAccessor<DrawingsDatabase>
    with _$BackdropHandoverAccessMixin {
  BackdropHandoverAccess(super.attachedDatabase, this._library);

  final LibraryAccess _library;

  /// The backdrop each flat image belongs to, by drawing id.
  Future<Map<String, BackdropId>> flatOwners() async => {
        for (final row in await (select(backdrops)
              ..where((t) => t.flatDrawingId.isNotNull()))
            .get())
          row.flatDrawingId!: BackdropId(row.id),
      };

  /// The backdrop whose flat image [drawing] is, if any.
  Future<BackdropId?> flatOwner(DrawingId drawing) async {
    final row = await (select(backdrops)
          ..where((t) => t.flatDrawingId.equals(drawing.value)))
        .getSingleOrNull();
    return row == null ? null : BackdropId(row.id);
  }

  /// The flat images of the backdrops based on the drawings [drawingIds] (they go with them).
  Future<List<String>> flatsBasedOn(List<String> drawingIds) => (select(
          backdrops)
        ..where((t) =>
            t.sourceDrawingId.isIn(drawingIds) & t.flatDrawingId.isNotNull()))
      .map((row) => row.flatDrawingId!)
      .get();

  Future<List<SavedBackdrop>> _legacyBackdrops() async {
    final rows = await (select(backdrops)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .get();
    final tags = await _tags(null);
    return [
      for (final row in rows)
        backdropFromRow(row, tags: tags[row.id] ?? const []),
    ];
  }

  Future<SavedBackdrop?> _legacyBackdrop(BackdropId id) async {
    final row = await (select(backdrops)..where((t) => t.id.equals(id.value)))
        .getSingleOrNull();
    if (row == null) return null;
    return backdropFromRow(row, tags: (await _tags([row]))[row.id] ?? const []);
  }

  /// The tags of the backdrops of [rows] (null: of every backdrop), by backdrop id.
  Future<Map<String, List<String>>> _tags(List<BackdropRow>? rows) async {
    final query = select(backdropTags);
    if (rows != null) {
      query.where((t) => t.backdropId.isIn([for (final row in rows) row.id]));
    }
    final tags = <String, List<String>>{};
    for (final row in await query.get()) {
      (tags[row.backdropId] ??= []).add(row.tag);
    }
    return tags;
  }

  /// [BackdropHandover.pending]: the saved backdrops still to hand over, oldest first, each
  /// with the figures it still finds.
  Future<List<LegacyBackdrop>> pending() async {
    final pending = <LegacyBackdrop>[];
    for (final backdrop in (await _legacyBackdrops()).reversed) {
      LegacyFigure? legacy(Figure? figure,
              {BackdropItemId? id,
              required double x,
              required double y,
              required double scale,
              required StageFacing facing}) =>
          figure == null
              ? null
              : (
                  id: id,
                  figure: figure.id,
                  x: x,
                  y: y,
                  scale: scale,
                  facing: facing,
                  name: figure.name,
                  role: figure.defaultRole,
                  makesSounds: figure.makesSounds,
                );
      final LegacyBase base;
      switch (backdrop.base) {
        case PaperBase(:final fill):
          base = LegacyPaper(fill);
        case final DrawingBase drawingBase:
          final row = await _library.drawingRow(drawingBase.drawing);
          if (row == null) continue;
          final kept = [
            for (final figure
                in await _library.readFigures(drawing: drawingBase.drawing))
              if (drawingBase.choiceFor(figure) == BaseFigureChoice.keep)
                figure,
          ];
          final byId = {for (final figure in kept) figure.id: figure};
          base = LegacyDrawing(drawingBase.drawing, [
            for (final place in originalPlaces(drawingFromRow(row), kept))
              legacy(byId[place.figure],
                  x: place.x,
                  y: place.y,
                  scale: place.scale,
                  facing: place.facing)!,
          ]);
      }
      pending.add(LegacyBackdrop(
        id: backdrop.id,
        name: backdrop.name,
        tags: backdrop.tags,
        createdAt: backdrop.createdAt,
        updatedAt: backdrop.updatedAt,
        base: base,
        items: [
          for (final item in backdrop.items)
            if (legacy(await _library.readFigure(item.figure),
                    id: item.id,
                    x: item.x,
                    y: item.y,
                    scale: item.scale,
                    facing: item.facing)
                case final found?)
              found,
        ],
      ));
    }
    return pending;
  }

  /// Deletes the saved backdrop [id] and its flat image's row. Returns the flat image's drawing
  /// id (empty: it had none), or null if [id] is unknown; the caller deletes the files.
  Future<List<String>?> deleteBackdrop(BackdropId id) async {
    final current = await _legacyBackdrop(id);
    if (current == null) return null;
    await (delete(backdrops)..where((t) => t.id.equals(id.value))).go();
    if (current.flat case final flat?) {
      await _library.deleteDrawings([flat.value]);
      return [flat.value];
    }
    return const [];
  }

  /// Deletes every saved backdrop and its tags.
  Future<void> deleteAll() async {
    await delete(backdropTags).go();
    await delete(backdrops).go();
  }
}
