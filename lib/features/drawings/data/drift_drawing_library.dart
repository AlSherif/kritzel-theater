// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/ids.dart';
import '../domain/scenery_layout.dart';
import 'drawing_files.dart';
import 'drawing_images.dart';
import 'drawings_database.dart';
import 'row_codec.dart';

/// [DrawingLibrary] on a drift database (`drawings.sqlite`) plus a file folder (ADR-0004).
///
/// Files are written before the rows that point to them and deleted after the rows are gone, so
/// a crash leaves at most an unreferenced file, never a row pointing to a half file.
class DriftDrawingLibrary implements DrawingLibrary {
  DriftDrawingLibrary(
    this._db,
    this._files, {
    DrawingInspector inspect = inspectDrawing,
    Random? random,
    DateTime Function() clock = DateTime.now,
  })  : _inspect = inspect,
        _random = random ?? Random.secure(),
        _clock = clock;

  /// The library in the app's documents folder: `drawings.sqlite` and `drawings/`.
  factory DriftDrawingLibrary.onDevice() {
    final documents = getApplicationDocumentsDirectory;
    return DriftDrawingLibrary(
      DrawingsDatabase(LazyDatabase(() async {
        final dir = await documents();
        return NativeDatabase.createInBackground(
          File('${dir.path}/drawings.sqlite'),
          // The system temp folder may be out of reach in the app sandbox (Android).
          setup: (db) => db.execute('PRAGMA temp_store = MEMORY'),
        );
      })),
      DrawingFiles(
          () async => Directory('${(await documents()).path}/drawings')),
    );
  }

  final DrawingsDatabase _db;
  final DrawingFiles _files;
  final DrawingInspector _inspect;
  final Random _random;
  final DateTime Function() _clock;
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  DateTime _now() => _clock().toUtc();

  void _changed() {
    // A write that finishes after [close] has nobody left to tell.
    if (!_changes.isClosed) _changes.add(null);
  }

  /// Closes the database and the [changes] stream.
  Future<void> close() async {
    await _changes.close();
    await _db.close();
  }

  // Drawings.

  @override
  Future<Drawing> addDrawing(Uint8List jpeg,
      {DrawingOrigin origin = const Scanned()}) async {
    if (!_isJpeg(jpeg)) throw ArgumentError('Not a JPEG image');
    if (origin case WithoutActors(:final source)) {
      if (await this.drawing(source) == null) {
        throw ArgumentError('Unknown source drawing: ${source.value}');
      }
    }
    final inspected = await _inspect(jpeg);
    final drawing = Drawing(
      id: DrawingId(newRandomId(_random)),
      createdAt: _now(),
      widthPx: inspected.width,
      heightPx: inspected.height,
      origin: origin,
    );
    final image = await _files.drawing(drawing.id);
    final thumbnail = await _files.thumbnail(drawing.id);
    await _files.write(image, jpeg);
    await _files.write(thumbnail, inspected.thumbnailPng);
    try {
      await _db.into(_db.drawings).insert(drawingToRow(drawing));
    } catch (_) {
      await _files.delete([image, thumbnail]);
      rethrow;
    }
    _changed();
    return drawing;
  }

  @override
  Future<List<Drawing>> drawings() async {
    final rows = await (_db.select(_db.drawings)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .get();
    return rows.map(drawingFromRow).toList();
  }

  @override
  Future<Drawing?> drawing(DrawingId id) async {
    final row = await (_db.select(_db.drawings)
          ..where((t) => t.id.equals(id.value)))
        .getSingleOrNull();
    return row == null ? null : drawingFromRow(row);
  }

  @override
  Future<Uint8List?> drawingBytes(DrawingId id) async =>
      _files.read(await _files.drawing(id));

  @override
  Future<Uint8List?> thumbnailBytes(DrawingId id) async =>
      _files.read(await _files.thumbnail(id));

  @override
  Future<void> deleteDrawing(DrawingId id) async {
    final (drawingIds, figureIds) = await _db.transaction(() async {
      final drawingIds = <String>[];
      var frontier = [id.value];
      while (frontier.isNotEmpty) {
        final found = await (_db.select(_db.drawings)
              ..where((t) => t.id.isIn(frontier)))
            .map((row) => row.id)
            .get();
        drawingIds.addAll(found);
        frontier = await (_db.select(_db.drawings)
              ..where((t) => t.sourceId.isIn(found)))
            .map((row) => row.id)
            .get();
      }
      final figureIds = await (_db.select(_db.figures)
            ..where((t) => t.drawingId.isIn(drawingIds)))
          .map((row) => row.id)
          .get();
      // Figures go with their drawings (and derived drawings with their source) by cascade.
      await (_db.delete(_db.drawings)..where((t) => t.id.isIn(drawingIds)))
          .go();
      await _removeFromLayouts(figureIds.toSet());
      return (drawingIds, figureIds);
    });
    if (drawingIds.isEmpty) return;
    for (final drawing in drawingIds) {
      await _files.delete(await _files.drawingFiles(DrawingId(drawing)));
    }
    for (final figure in figureIds) {
      await _files.delete(await _files.figureFiles(FigureId(figure)));
    }
    _changed();
  }

  // Figures.

  @override
  Future<List<Figure>> saveFigures(
      DrawingId drawing, List<FigureDraft> drafts) async {
    // Every file is staged first and only moved into place after the rows are committed, so a
    // failed save changes no file of a kept figure.
    final ids = [
      for (final draft in drafts) draft.id ?? FigureId(newRandomId(_random)),
    ];
    final staged = <(File, File)>[];
    var derived = <String>[];
    final List<Figure> saved;
    final Set<FigureId> removed;
    try {
      for (var i = 0; i < drafts.length; i++) {
        final [sprite, mask] = await _files.figureFiles(ids[i]);
        staged.add((await _files.stage(sprite, drafts[i].spritePng), sprite));
        staged.add((await _files.stage(mask, drafts[i].maskPng), mask));
      }
      (saved, removed) = await _db.transaction(() async {
        // Read and check inside the transaction, so overlapping saves of one drawing see each
        // other's figures.
        final owner = await this.drawing(drawing);
        if (owner == null) {
          throw ArgumentError('Unknown drawing: ${drawing.value}');
        }
        final existing = {
          for (final figure in await figures(drawing: drawing))
            figure.id: figure,
        };
        final keptIds = <FigureId>{};
        for (final draft in drafts) {
          if (!draft.box.fitsIn(owner.widthPx, owner.heightPx)) {
            throw ArgumentError(
                '${draft.box} lies outside the ${owner.widthPx} × ${owner.heightPx} drawing');
          }
          if (draft.id case final id?) {
            if (!existing.containsKey(id)) {
              throw ArgumentError('Not a figure of this drawing: ${id.value}');
            }
            if (!keptIds.add(id)) {
              throw ArgumentError('Figure listed twice: ${id.value}');
            }
          }
        }
        final now = _now();
        final saved = [
          for (var i = 0; i < drafts.length; i++)
            Figure(
              id: ids[i],
              drawing: drawing,
              kind: drafts[i].kind,
              name: drafts[i].name,
              canSpeak: drafts[i].canSpeak,
              facing: drafts[i].facing,
              box: drafts[i].box,
              createdAt: existing[ids[i]]?.createdAt ?? now,
            ),
        ];
        final removed =
            existing.keys.where((id) => !keptIds.contains(id)).toSet();
        // Delete and re-insert, so row order follows the drafts.
        await (_db.delete(_db.figures)
              ..where((t) => t.drawingId.equals(drawing.value)))
            .go();
        await _db.batch((batch) =>
            batch.insertAll(_db.figures, saved.map(figureToRow).toList()));
        await _removeFromLayouts({
          for (final id in removed) id.value,
          for (final figure in saved)
            if (!figure.kind.canBeScenery) figure.id.value,
        });
        // Every save rewrites the masks, so the actor-free versions are out of date.
        derived = await _deleteActorFreeRows(drawing);
        return (saved, removed);
      });
    } catch (_) {
      await _files.discard([for (final (temp, _) in staged) temp]);
      rethrow;
    }
    for (final (temp, file) in staged) {
      await _files.commit(temp, file);
    }
    for (final id in removed) {
      await _files.delete(await _files.figureFiles(id));
    }
    await _deleteDrawingFiles(derived);
    _changed();
    return saved;
  }

  @override
  Future<List<Figure>> figures({DrawingId? drawing, FigureKind? kind}) async {
    final query = _db.select(_db.figures)
      ..orderBy([(t) => OrderingTerm.asc(t.rowId)]);
    if (drawing != null) {
      query.where((t) => t.drawingId.equals(drawing.value));
    }
    final rows = await query.get();
    final all = rows.map(figureFromRow);
    return (kind == null ? all : all.where((f) => f.kind == kind)).toList();
  }

  @override
  Future<Figure?> figure(FigureId id) async {
    final row = await (_db.select(_db.figures)
          ..where((t) => t.id.equals(id.value)))
        .getSingleOrNull();
    return row == null ? null : figureFromRow(row);
  }

  @override
  Future<Uint8List?> spriteBytes(FigureId id) async =>
      _files.read(await _files.sprite(id));

  @override
  Future<Uint8List?> maskBytes(FigureId id) async =>
      _files.read(await _files.mask(id));

  @override
  Future<Figure> updateFigure(FigureId id,
      {FigureKind? kind,
      String? name,
      bool? canSpeak,
      FigureFacing? facing}) async {
    var derived = <String>[];
    final updated = await _db.transaction(() async {
      final current = await figure(id);
      if (current == null) throw ArgumentError('Unknown figure: ${id.value}');
      final updated = current.withChanges(
          kind: kind, name: name, canSpeak: canSpeak, facing: facing);
      await (_db.update(_db.figures)..where((t) => t.id.equals(id.value)))
          .write(figureToRow(updated));
      if (!updated.kind.canBeScenery) await _removeFromLayouts({id.value});
      if (updated.kind.isActor != current.kind.isActor) {
        derived = await _deleteActorFreeRows(current.drawing);
      }
      return updated;
    });
    await _deleteDrawingFiles(derived);
    _changed();
    return updated;
  }

  @override
  Future<void> deleteFigure(FigureId id) async {
    var derived = <String>[];
    final deleted = await _db.transaction(() async {
      final current = await figure(id);
      if (current == null) return false;
      await (_db.delete(_db.figures)..where((t) => t.id.equals(id.value))).go();
      await _removeFromLayouts({id.value});
      if (current.kind.isActor) {
        derived = await _deleteActorFreeRows(current.drawing);
      }
      return true;
    });
    if (!deleted) return;
    await _files.delete(await _files.figureFiles(id));
    await _deleteDrawingFiles(derived);
    _changed();
  }

  // Scenery layouts.

  @override
  Future<SceneryLayout> saveLayout({
    LayoutId? id,
    String? name,
    required LayoutFill fill,
    required List<LayoutItem> items,
  }) async {
    final saved = await _db.transaction(() async {
      final ids = {for (final item in items) item.figure.value};
      final kinds = {
        for (final figure in await (_db.select(_db.figures)
              ..where((t) => t.id.isIn(ids)))
            .map(figureFromRow)
            .get())
          figure.id: figure.kind,
      };
      for (final item in items) {
        final kind = kinds[item.figure];
        if (kind == null) {
          throw ArgumentError('Unknown figure: ${item.figure.value}');
        }
        if (!kind.canBeScenery) {
          throw ArgumentError(
              'Only props and scenery can be placed: ${item.figure.value}');
        }
      }
      final previous = id == null ? null : await layout(id);
      final saved = SceneryLayout(
        id: id ?? LayoutId(newRandomId(_random)),
        name: name,
        fill: fill,
        items: items,
        createdAt: previous?.createdAt ?? _now(),
      );
      await _db
          .into(_db.sceneryLayouts)
          .insertOnConflictUpdate(layoutToRow(saved));
      return saved;
    });
    _changed();
    return saved;
  }

  @override
  Future<List<SceneryLayout>> layouts() async {
    final rows = await (_db.select(_db.sceneryLayouts)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .get();
    return rows.map(layoutFromRow).toList();
  }

  @override
  Future<SceneryLayout?> layout(LayoutId id) async {
    final row = await (_db.select(_db.sceneryLayouts)
          ..where((t) => t.id.equals(id.value)))
        .getSingleOrNull();
    return row == null ? null : layoutFromRow(row);
  }

  @override
  Future<void> deleteLayout(LayoutId id) async {
    final deleted = await (_db.delete(_db.sceneryLayouts)
          ..where((t) => t.id.equals(id.value)))
        .go();
    if (deleted > 0) _changed();
  }

  // Everything.

  @override
  Future<void> deleteAll() async {
    await _db.transaction(() async {
      await _db.delete(_db.sceneryLayouts).go();
      await _db.delete(_db.figures).go();
      await _db.delete(_db.drawings).go();
    });
    await _files.deleteAll();
    _changed();
  }

  /// Deletes the rows of [source]'s actor-free drawings (they have no figures); returns their
  /// ids, whose files the caller deletes after the transaction.
  Future<List<String>> _deleteActorFreeRows(DrawingId source) async {
    final ids = await (_db.select(_db.drawings)
          ..where((t) => t.sourceId.equals(source.value)))
        .map((row) => row.id)
        .get();
    if (ids.isNotEmpty) {
      await (_db.delete(_db.drawings)..where((t) => t.id.isIn(ids))).go();
    }
    return ids;
  }

  Future<void> _deleteDrawingFiles(List<String> drawingIds) async {
    for (final drawing in drawingIds) {
      await _files.delete(await _files.drawingFiles(DrawingId(drawing)));
    }
  }

  /// Removes the items showing [figureIds] from every layout.
  Future<void> _removeFromLayouts(Set<String> figureIds) async {
    if (figureIds.isEmpty) return;
    for (final row in await _db.select(_db.sceneryLayouts).get()) {
      final layout = layoutFromRow(row);
      final kept = [
        for (final item in layout.items)
          if (!figureIds.contains(item.figure.value)) item,
      ];
      if (kept.length == layout.items.length) continue;
      final changed = SceneryLayout(
        id: layout.id,
        name: layout.name,
        fill: layout.fill,
        items: kept,
        createdAt: layout.createdAt,
      );
      await (_db.update(_db.sceneryLayouts)..where((t) => t.id.equals(row.id)))
          .write(layoutToRow(changed));
    }
  }
}

/// Whether [bytes] start like a JPEG file (SOI marker).
bool _isJpeg(Uint8List bytes) =>
    bytes.length > 3 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xD8 &&
    bytes[2] == 0xFF;
