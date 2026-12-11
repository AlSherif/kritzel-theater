// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/backdrop_handover.dart';
import '../domain/background_plates.dart';
import '../domain/drawing.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import '../domain/metadata.dart';
import '../domain/saved_backdrop.dart';
import '../domain/scenery_layout.dart';
import '../domain/stage_layout.dart';
import '../domain/tags.dart';
import 'drawing_files.dart';
import 'drawing_images.dart';
import 'drawings_database.dart';
import 'metadata_codec.dart';
import 'opencv_metadata.dart';
import 'row_codec.dart';

/// [DrawingLibrary] on a drift database (`drawings.sqlite`) plus a file folder (ADR-0004).
///
/// Files are written before the rows that point to them and deleted after the rows are gone, so
/// a crash leaves at most an unreferenced file, never a row pointing to a half file.
class DriftDrawingLibrary implements DrawingLibrary, BackdropHandover {
  DriftDrawingLibrary(
    this._db,
    this._files, {
    DrawingInspector inspect = inspectDrawing,
    DrawingMeasurer? measure,
    StoredMeasurer? measurePlate,
    Random? random,
    DateTime Function() clock = DateTime.now,
  })  : _inspect = inspect,
        _measure = measure,
        _measurePlate = measurePlate,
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
      measure: measureDrawingInBackground,
      measurePlate: measureStoredInBackground,
    );
  }

  final DrawingsDatabase _db;
  final DrawingFiles _files;
  final DrawingInspector _inspect;

  /// Measures added drawings (ADR-0014); null: they are left unmeasured (tests).
  final DrawingMeasurer? _measure;

  /// Measures stored plates (ADR-0014, ADR-0015); null: left for the background measuring.
  final StoredMeasurer? _measurePlate;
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
    if (origin is BackdropImage) {
      throw ArgumentError('A flat image is stored with storeFlatImage');
    }
    if (origin case WithoutActors(:final source)) {
      if (await this.drawing(source) == null) {
        throw ArgumentError('Unknown source drawing: ${source.value}');
      }
    }
    final drawing = await _insertDrawing(jpeg, origin, (drawing) async {
      // After the inspection, not beside it: one full decode at a time.
      final measured = await _measureOrNull(jpeg);
      await _db.transaction(() async {
        await _db.into(_db.drawings).insert(drawingToRow(drawing));
        if (measured != null) {
          await _db.into(_db.drawingMetadataEntries).insert(
              DrawingMetadataEntriesCompanion.insert(
                  drawingId: drawing.id.value,
                  measuredJson: Value(encodeMeasuredDrawing(measured)),
                  measuredVersion: const Value(measuredVersion),
                  updatedAt: _now()));
        }
      });
    });
    _changed();
    return drawing;
  }

  /// The drawing's measurement, or null if measuring isn't set up or failed (the background
  /// measuring tries again).
  Future<MeasuredDrawing?> _measureOrNull(Uint8List jpeg) async {
    final measure = _measure;
    if (measure == null) return null;
    try {
      return await measure(jpeg);
    } on Object {
      return null;
    }
  }

  /// Writes [jpeg] and its thumbnail, then [insert]s the row (deleting the files if that
  /// fails).
  Future<Drawing> _insertDrawing(Uint8List jpeg, DrawingOrigin origin,
      Future<void> Function(Drawing drawing) insert) async {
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
      await insert(drawing);
    } catch (_) {
      await _files.delete([image, thumbnail]);
      rethrow;
    }
    return drawing;
  }

  /// The backdrop each flat image belongs to.
  Future<Map<String, BackdropId>> _flatOwners() async => {
        for (final row in await (_db.select(_db.backdrops)
              ..where((t) => t.flatDrawingId.isNotNull()))
            .get())
          row.flatDrawingId!: BackdropId(row.id),
      };

  @override
  Future<List<Drawing>> drawings() async {
    final rows = await (_db.select(_db.drawings)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .get();
    final owners = await _flatOwners();
    return [
      for (final row in rows) drawingFromRow(row, flatOf: owners[row.id]),
    ];
  }

  @override
  Future<Drawing?> drawing(DrawingId id) async {
    final row = await (_db.select(_db.drawings)
          ..where((t) => t.id.equals(id.value)))
        .getSingleOrNull();
    if (row == null) return null;
    final owner = await (_db.select(_db.backdrops)
          ..where((t) => t.flatDrawingId.equals(id.value)))
        .getSingleOrNull();
    return drawingFromRow(row,
        flatOf: owner == null ? null : BackdropId(owner.id));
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
      // Backdrops based on these drawings go with them (by cascade), and so do their flat
      // images.
      final flats = await (_db.select(_db.backdrops)
            ..where((t) =>
                t.sourceDrawingId.isIn(drawingIds) &
                t.flatDrawingId.isNotNull()))
          .map((row) => row.flatDrawingId!)
          .get();
      drawingIds.addAll(flats.where((f) => !drawingIds.contains(f)));
      final figureIds = await (_db.select(_db.figures)
            ..where((t) => t.drawingId.isIn(drawingIds)))
          .map((row) => row.id)
          .get();
      // Figures go with their drawings (and derived drawings with their source) by cascade.
      await (_db.delete(_db.drawings)..where((t) => t.id.isIn(drawingIds)))
          .go();
      await _removeFromBackdrops(figureIds.toSet());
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
        final [sprite, mask, _] = await _files.figureFiles(ids[i]);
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
              role: drafts[i].role,
              name: drafts[i].name,
              speaks: drafts[i].speaks,
              orientation: drafts[i].orientation,
              box: drafts[i].box,
              createdAt: existing[ids[i]]?.createdAt ?? now,
              tags: existing[ids[i]]?.tags ?? const [],
            ),
        ];
        final removed =
            existing.keys.where((id) => !keptIds.contains(id)).toSet();
        // The kept figures' metadata, re-inserted below: the delete takes it along by cascade.
        final previous = {
          for (final row in await (_db.select(_db.figureMetadataEntries)
                ..where((t) =>
                    t.figureId.isIn([for (final id in keptIds) id.value])))
              .get())
            row.figureId: row,
        };
        // Delete and re-insert, so row order follows the drafts. Plates stay.
        await (_db.delete(_db.figures)
              ..where(
                  (t) => t.drawingId.equals(drawing.value) & t.plate.isNull()))
            .go();
        // (The delete took the kept figures' tags along by cascade.)
        await _db.batch((batch) {
          batch.insertAll(_db.figures, saved.map(figureToRow).toList());
          batch.insertAll(_db.figureTags, [
            for (final figure in saved)
              for (final tag in figure.tags)
                FigureTagsCompanion.insert(figureId: figure.id.value, tag: tag),
          ]);
          // A kept figure keeps its description; its measured look is the new cut's (none:
          // measured again in the background).
          batch.insertAll(_db.figureMetadataEntries, [
            for (var i = 0; i < drafts.length; i++)
              if (_figureMetadataRow(
                      ids[i], drafts[i].measured, previous[ids[i].value], now)
                  case final row?)
                row,
          ]);
        });
        await _removeFromBackdrops({for (final id in removed) id.value});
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

  FigureMetadataEntriesCompanion? _figureMetadataRow(FigureId id,
      MeasuredLook? measured, FigureMetadataRow? previous, DateTime now) {
    if (measured == null && previous?.descriptionJson == null) return null;
    return FigureMetadataEntriesCompanion.insert(
      figureId: id.value,
      measuredJson:
          Value(measured == null ? null : encodeMeasuredLook(measured)),
      measuredVersion: Value(measured == null ? null : measuredVersion),
      descriptionJson: Value(previous?.descriptionJson),
      descriptionSource: Value(previous?.descriptionSource),
      updatedAt: now,
    );
  }

  @override
  Future<List<Figure>> addFigures(
      DrawingId drawing, List<FigureDraft> drafts) async {
    final ids = [for (final _ in drafts) FigureId(newRandomId(_random))];
    final staged = <(File, File)>[];
    var derived = <String>[];
    final List<Figure> added;
    try {
      for (final draft in drafts) {
        if (draft.id != null) {
          throw ArgumentError('Added figures are new: ${draft.id!.value}');
        }
      }
      for (var i = 0; i < drafts.length; i++) {
        final [sprite, mask, _] = await _files.figureFiles(ids[i]);
        staged.add((await _files.stage(sprite, drafts[i].spritePng), sprite));
        staged.add((await _files.stage(mask, drafts[i].maskPng), mask));
      }
      added = await _db.transaction(() async {
        final owner = await this.drawing(drawing);
        if (owner == null) {
          throw ArgumentError('Unknown drawing: ${drawing.value}');
        }
        for (final draft in drafts) {
          if (!draft.box.fitsIn(owner.widthPx, owner.heightPx)) {
            throw ArgumentError(
                '${draft.box} lies outside the ${owner.widthPx} × ${owner.heightPx} drawing');
          }
        }
        final now = _now();
        final added = [
          for (var i = 0; i < drafts.length; i++)
            Figure(
              id: ids[i],
              drawing: drawing,
              role: drafts[i].role,
              name: drafts[i].name,
              speaks: drafts[i].speaks,
              orientation: drafts[i].orientation,
              box: drafts[i].box,
              createdAt: now,
            ),
        ];
        await _db.batch((batch) {
          batch.insertAll(_db.figures, added.map(figureToRow).toList());
          batch.insertAll(_db.figureMetadataEntries, [
            for (var i = 0; i < drafts.length; i++)
              if (_figureMetadataRow(ids[i], drafts[i].measured, null, now)
                  case final row?)
                row,
          ]);
        });
        if (added.isNotEmpty) derived = await _deleteActorFreeRows(drawing);
        return added;
      });
    } catch (_) {
      await _files.discard([for (final (temp, _) in staged) temp]);
      rethrow;
    }
    for (final (temp, file) in staged) {
      await _files.commit(temp, file);
    }
    await _deleteDrawingFiles(derived);
    if (added.isNotEmpty) _changed();
    return added;
  }

  @override
  Future<Figure> storePlate(
      DrawingId drawing, Uint8List jpeg, PlateRecipe recipe,
      {FigureId? replace}) async {
    if (!_isJpeg(jpeg)) throw ArgumentError('Not a JPEG image');
    final owner = await this.drawing(drawing);
    if (owner == null || owner.origin is! Scanned) {
      throw ArgumentError('Not a scanned drawing: ${drawing.value}');
    }
    final inspected = await _inspect(jpeg);
    if (inspected.width != owner.widthPx ||
        inspected.height != owner.heightPx) {
      throw ArgumentError('A plate (${inspected.width} × ${inspected.height}) '
          'has its drawing\'s size (${owner.widthPx} × ${owner.heightPx})');
    }
    final measured = await _measurePlateOrNull(drawing, owner, jpeg);
    final newId = FigureId(newRandomId(_random));
    // The id is known only inside the transaction (an automatic plate replaces the existing
    // one), so the file is staged under a fresh name and committed to the right one afterwards.
    final staged = await _files.stage(await _files.plateSprite(newId), jpeg);
    final Figure stored;
    try {
      stored = await _db.transaction(() async {
        final plates = await figures(drawing: drawing, withPlates: true);
        final automatic = plates.where((f) => f.isAutomaticPlate).firstOrNull;
        Figure? previous;
        if (replace != null) {
          previous =
              plates.where((f) => f.id == replace && f.isPlate).firstOrNull;
          if (previous == null) {
            throw ArgumentError(
                'Not a plate of this drawing: ${replace.value}');
          }
        } else if (recipe is AllCutOutsRemoved) {
          previous = automatic;
        }
        if (previous != null &&
            previous.isAutomaticPlate != (recipe is AllCutOutsRemoved)) {
          throw ArgumentError('The automatic plate keeps its recipe');
        }
        if (previous == null &&
            recipe is AllCutOutsRemoved &&
            automatic != null) {
          throw ArgumentError('The drawing has an automatic plate');
        }
        final now = _now();
        final plate = Figure(
          id: previous?.id ?? newId,
          drawing: drawing,
          role: SuggestedRole.scenery,
          name: previous?.name,
          speaks: false,
          orientation: FigureOrientation.none,
          box: PixelBox(
              x: 0, y: 0, width: owner.widthPx, height: owner.heightPx),
          createdAt: previous?.createdAt ?? now,
          tags: previous?.tags ?? const [],
          plate: recipe,
        );
        // An upsert, not a replace: replacing the row would delete its tags and metadata by
        // cascade.
        await _db.into(_db.figures).insertOnConflictUpdate(figureToRow(plate));
        // The new sprite's look replaces the old one; a description stays.
        final json = measured == null ? null : encodeMeasuredLook(measured);
        await _db.into(_db.figureMetadataEntries).insert(
              FigureMetadataEntriesCompanion.insert(
                figureId: plate.id.value,
                measuredJson: Value(json),
                measuredVersion:
                    Value(measured == null ? null : measuredVersion),
                updatedAt: now,
              ),
              onConflict: DoUpdate((_) => FigureMetadataEntriesCompanion(
                    measuredJson: Value(json),
                    measuredVersion:
                        Value(measured == null ? null : measuredVersion),
                    updatedAt: Value(now),
                  )),
            );
        return plate;
      });
    } catch (_) {
      await _files.discard([staged]);
      rethrow;
    }
    final file = await _files.plateSprite(stored.id);
    await _files.commit(staged, file);
    // Deleted between the transaction and the commit: no file without its row.
    if (await figure(stored.id) == null) await _files.delete([file]);
    _changed();
    return stored;
  }

  /// The plate's look, or null if measuring isn't set up or failed (the background measuring
  /// tries again).
  Future<MeasuredLook?> _measurePlateOrNull(
      DrawingId drawing, Drawing owner, Uint8List jpeg) async {
    final measure = _measurePlate;
    if (measure == null) return null;
    try {
      final source = await drawingBytes(drawing);
      if (source == null) return null;
      final box =
          PixelBox(x: 0, y: 0, width: owner.widthPx, height: owner.heightPx);
      final result =
          await measure((jpeg: source, drawing: false, sprites: [(box, jpeg)]));
      return result.figures.single;
    } on Object {
      return null;
    }
  }

  @override
  Future<List<Figure>> figures(
      {DrawingId? drawing,
      SuggestedRole? role,
      bool withPlates = false}) async {
    final query = _db.select(_db.figures)
      ..orderBy([(t) => OrderingTerm.asc(t.rowId)]);
    if (drawing != null) {
      query.where((t) => t.drawingId.equals(drawing.value));
    }
    if (!withPlates) query.where((t) => t.plate.isNull());
    final rows = await query.get();
    final tags = await _figureTags(drawing == null ? null : rows);
    final all =
        rows.map((row) => figureFromRow(row, tags: tags[row.id] ?? const []));
    return (role == null ? all : all.where((f) => f.role == role)).toList();
  }

  @override
  Future<Figure?> figure(FigureId id) async {
    final row = await (_db.select(_db.figures)
          ..where((t) => t.id.equals(id.value)))
        .getSingleOrNull();
    if (row == null) return null;
    return figureFromRow(row, tags: (await _figureTags([row]))[row.id] ?? []);
  }

  /// The tags of the figures of [rows] (null: of every figure), by figure id.
  Future<Map<String, List<String>>> _figureTags(List<FigureRow>? rows) async {
    final query = _db.select(_db.figureTags);
    if (rows != null) {
      query.where((t) => t.figureId.isIn([for (final row in rows) row.id]));
    }
    final tags = <String, List<String>>{};
    for (final row in await query.get()) {
      (tags[row.figureId] ??= []).add(row.tag);
    }
    return tags;
  }

  /// The tags of the backdrops of [rows] (null: of every backdrop), by backdrop id.
  Future<Map<String, List<String>>> _backdropTags(
      List<BackdropRow>? rows) async {
    final query = _db.select(_db.backdropTags);
    if (rows != null) {
      query.where((t) => t.backdropId.isIn([for (final row in rows) row.id]));
    }
    final tags = <String, List<String>>{};
    for (final row in await query.get()) {
      (tags[row.backdropId] ??= []).add(row.tag);
    }
    return tags;
  }

  @override
  Future<Uint8List?> spriteBytes(FigureId id) async =>
      // A cut-out has a PNG, a plate a JPEG; never both.
      await _files.read(await _files.sprite(id)) ??
      await _files.read(await _files.plateSprite(id));

  @override
  Future<Uint8List?> maskBytes(FigureId id) async =>
      _files.read(await _files.mask(id));

  @override
  Future<Figure> updateFigure(FigureId id,
      {SuggestedRole? role,
      String? name,
      bool? speaks,
      FigureOrientation? orientation}) async {
    var derived = <String>[];
    final updated = await _db.transaction(() async {
      final current = await figure(id);
      if (current == null) throw ArgumentError('Unknown figure: ${id.value}');
      if (current.isPlate &&
          (role != null || speaks != null || orientation != null)) {
        throw ArgumentError('A background plate keeps its role and view');
      }
      final updated = current.withChanges(
          role: role, name: name, speaks: speaks, orientation: orientation);
      await (_db.update(_db.figures)..where((t) => t.id.equals(id.value)))
          .write(figureToRow(updated));
      if (updated.role.isActor != current.role.isActor) {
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
      if (current.isAutomaticPlate) {
        throw ArgumentError('The automatic plate goes with its drawing');
      }
      await (_db.delete(_db.figures)..where((t) => t.id.equals(id.value))).go();
      await _removeFromBackdrops({id.value});
      if (current.role.isActor) {
        derived = await _deleteActorFreeRows(current.drawing);
      }
      return true;
    });
    if (!deleted) return;
    await _files.delete(await _files.figureFiles(id));
    await _deleteDrawingFiles(derived);
    _changed();
  }

  // Saved backdrops.

  @override
  Future<SavedBackdrop> saveBackdrop({
    BackdropId? id,
    String? name,
    required BackdropBase base,
    required List<LayoutItem> items,
  }) async {
    var oldFlat = <String>[];
    final saved = await _db.transaction(() async {
      final ids = {for (final item in items) item.figure.value};
      final known = (await (_db.select(_db.figures)
                ..where((t) => t.id.isIn(ids)))
              .map((row) => row.id)
              .get())
          .toSet();
      for (final item in items) {
        if (!known.contains(item.figure.value)) {
          throw ArgumentError('Unknown figure: ${item.figure.value}');
        }
      }
      var stored = base;
      if (base case DrawingBase(:final drawing, :final choices)) {
        final source = await this.drawing(drawing);
        if (source == null || source.origin is! Scanned) {
          throw ArgumentError('Not a scanned drawing: ${drawing.value}');
        }
        final own = {
          for (final f in await figures(drawing: drawing)) f.id,
        };
        final existing = (await (_db.select(_db.figures)
                  ..where((t) => t.id.isIn([
                        for (final f in choices.keys) f.value,
                      ])))
                .map((row) => row.id)
                .get())
            .toSet();
        for (final figure in choices.keys) {
          if (!own.contains(figure) && existing.contains(figure.value)) {
            throw ArgumentError('Not a figure of the base: ${figure.value}');
          }
        }
        // A choice for a figure deleted meanwhile is dropped (the editor may hold it).
        stored = DrawingBase(drawing, {
          for (final MapEntry(:key, :value) in choices.entries)
            if (own.contains(key)) key: value,
        });
      }
      final previous = id == null ? null : await backdrop(id);
      if (id != null && previous == null) {
        throw ArgumentError('Unknown backdrop: ${id.value}');
      }
      final now = _now();
      final saved = SavedBackdrop(
        id: id ?? BackdropId(newRandomId(_random)),
        name: name,
        base: stored,
        // A new backdrop gets new item ids, so a copied recipe shares none with its source.
        items: previous == null
            ? [for (final item in items) item.copied()]
            : items,
        createdAt: previous?.createdAt ?? now,
        updatedAt: _later(now, previous?.updatedAt),
        // Tags aren't part of the recipe: an edit keeps them, a copy starts without.
        tags: previous?.tags ?? const [],
      );
      // An upsert, not a replace: replacing the row would delete its tags by cascade.
      await _db
          .into(_db.backdrops)
          .insertOnConflictUpdate(backdropToRow(saved));
      if (previous?.flat case final flat?) {
        oldFlat = [flat.value];
        await (_db.delete(_db.drawings)..where((t) => t.id.equals(flat.value)))
            .go();
      }
      return saved;
    });
    await _deleteDrawingFiles(oldFlat);
    _changed();
    return saved;
  }

  /// [now], or just after [previous] if the clock didn't move on, so every recipe change has
  /// its own time ([storeFlatImage] compares it).
  DateTime _later(DateTime now, DateTime? previous) =>
      previous == null || now.isAfter(previous)
          ? now
          : previous.add(const Duration(milliseconds: 1));

  @override
  Future<SavedBackdrop> renameBackdrop(BackdropId id, String? name) async {
    final renamed = await _db.transaction(() async {
      final current = await backdrop(id);
      if (current == null) throw ArgumentError('Unknown backdrop: ${id.value}');
      final renamed = current.withChanges(name: name ?? '');
      await (_db.update(_db.backdrops)..where((t) => t.id.equals(id.value)))
          .write(BackdropsCompanion(name: Value(renamed.name)));
      return renamed;
    });
    _changed();
    return renamed;
  }

  @override
  Future<List<SavedBackdrop>> backdrops() async {
    final rows = await (_db.select(_db.backdrops)
          ..orderBy([
            (t) => OrderingTerm.desc(t.createdAt),
            (t) => OrderingTerm.desc(t.rowId),
          ]))
        .get();
    final tags = await _backdropTags(null);
    return [
      for (final row in rows)
        backdropFromRow(row, tags: tags[row.id] ?? const []),
    ];
  }

  @override
  Future<SavedBackdrop?> backdrop(BackdropId id) async {
    final row = await (_db.select(_db.backdrops)
          ..where((t) => t.id.equals(id.value)))
        .getSingleOrNull();
    if (row == null) return null;
    return backdropFromRow(row,
        tags: (await _backdropTags([row]))[row.id] ?? const []);
  }

  @override
  Future<Drawing?> storeFlatImage(BackdropId id, Uint8List jpeg,
      {required DateTime recipeOf}) async {
    if (!_isJpeg(jpeg)) throw ArgumentError('Not a JPEG image');
    var oldFlat = <String>[];
    final Drawing stored;
    try {
      stored = await _insertDrawing(jpeg, BackdropImage(id), (drawing) async {
        await _db.transaction(() async {
          final current = await backdrop(id);
          if (current == null ||
              !current.updatedAt.isAtSameMomentAs(recipeOf)) {
            throw const _Stale();
          }
          await _db.into(_db.drawings).insert(drawingToRow(drawing));
          await (_db.update(_db.backdrops)..where((t) => t.id.equals(id.value)))
              .write(
                  BackdropsCompanion(flatDrawingId: Value(drawing.id.value)));
          if (current.flat case final flat?) {
            oldFlat = [flat.value];
            await (_db.delete(_db.drawings)
                  ..where((t) => t.id.equals(flat.value)))
                .go();
          }
        });
      });
    } on _Stale {
      return null;
    }
    await _deleteDrawingFiles(oldFlat);
    _changed();
    return stored;
  }

  @override
  Future<void> deleteBackdrop(BackdropId id) async {
    final flat = await _db.transaction(() async {
      final current = await backdrop(id);
      if (current == null) return null;
      await (_db.delete(_db.backdrops)..where((t) => t.id.equals(id.value)))
          .go();
      if (current.flat case final flat?) {
        await (_db.delete(_db.drawings)..where((t) => t.id.equals(flat.value)))
            .go();
        return [flat.value];
      }
      return <String>[];
    });
    if (flat == null) return;
    await _deleteDrawingFiles(flat);
    _changed();
  }

  // Handover of saved backdrops to stories (ADR-0015).

  @override
  Future<List<LegacyBackdrop>> pending() async {
    final pending = <LegacyBackdrop>[];
    for (final backdrop in (await backdrops()).reversed) {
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
                  role: switch (figure.role) {
                    SuggestedRole.actor => StartingRole.actor,
                    SuggestedRole.prop => StartingRole.prop,
                    SuggestedRole.scenery => StartingRole.scenery,
                  },
                  speaks: figure.speaks,
                );
      final LegacyBase base;
      switch (backdrop.base) {
        case PaperBase(:final fill):
          base = LegacyPaper(fill);
        case final DrawingBase drawingBase:
          final source = await drawing(drawingBase.drawing);
          if (source == null) continue;
          base = LegacyDrawing(drawingBase.drawing, [
            for (final figure in await figures(drawing: drawingBase.drawing))
              if (drawingBase.choiceFor(figure) == BaseFigureChoice.keep)
                if (originalPlace(source, figure)
                    case (:final x, :final y, :final scale))
                  legacy(figure,
                      x: x,
                      y: y,
                      scale: scale,
                      facing: figure.orientation.drawnLook)!,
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
            if (legacy(await figure(item.figure),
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

  @override
  Future<void> finish(BackdropId id) => deleteBackdrop(id);

  // Tags.

  @override
  Future<Figure> setFigureTags(FigureId id, List<String> tags) async {
    final updated = await _db.transaction(() async {
      final current = await figure(id);
      if (current == null) throw ArgumentError('Unknown figure: ${id.value}');
      final updated = current.withChanges(tags: tags);
      await (_db.delete(_db.figureTags)
            ..where((t) => t.figureId.equals(id.value)))
          .go();
      await _db.batch((batch) => batch.insertAll(_db.figureTags, [
            for (final tag in updated.tags)
              FigureTagsCompanion.insert(figureId: id.value, tag: tag),
          ]));
      return updated;
    });
    _changed();
    return updated;
  }

  @override
  Future<SavedBackdrop> setBackdropTags(
      BackdropId id, List<String> tags) async {
    final updated = await _db.transaction(() async {
      final current = await backdrop(id);
      if (current == null) throw ArgumentError('Unknown backdrop: ${id.value}');
      final updated = current.withChanges(tags: tags);
      await (_db.delete(_db.backdropTags)
            ..where((t) => t.backdropId.equals(id.value)))
          .go();
      await _db.batch((batch) => batch.insertAll(_db.backdropTags, [
            for (final tag in updated.tags)
              BackdropTagsCompanion.insert(backdropId: id.value, tag: tag),
          ]));
      return updated;
    });
    _changed();
    return updated;
  }

  @override
  Future<List<TagCount>> allTags() async {
    // An item's tags are unique case-insensitively, so each row is one item carrying the tag.
    final figureTags = await _db.select(_db.figureTags).get();
    final backdropTags = await _db.select(_db.backdropTags).get();
    return countTags([
      for (final row in figureTags) [row.tag],
      for (final row in backdropTags) [row.tag],
    ]);
  }

  // Metadata.

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async {
    final row = await (_db.select(_db.figureMetadataEntries)
          ..where((t) => t.figureId.equals(id.value)))
        .getSingleOrNull();
    return row == null ? null : figureMetadataFromRow(row);
  }

  @override
  Future<DrawingMetadata?> drawingMetadata(DrawingId id) async {
    final row = await (_db.select(_db.drawingMetadataEntries)
          ..where((t) => t.drawingId.equals(id.value)))
        .getSingleOrNull();
    return row == null ? null : drawingMetadataFromRow(row);
  }

  /// For the background measuring ([MetadataBackfill]): per drawing (oldest first; never a
  /// saved backdrop's flat image) whether it and which of its figures have no measurement of
  /// the current rules. Drawings with nothing to measure are left out.
  Future<List<PendingMeasuring>> pendingMeasuring() async {
    final drawingRows = await (_db.select(_db.drawings)
          ..where((t) => t.origin.equals(backdropImageOrigin).not())
          ..orderBy([
            (t) => OrderingTerm.asc(t.createdAt),
            (t) => OrderingTerm.asc(t.rowId),
          ]))
        .get();
    final drawingMeasured = {
      for (final row in await _db.select(_db.drawingMetadataEntries).get())
        if (!needsMeasuring(row.measuredJson, row.measuredVersion))
          row.drawingId,
    };
    final figureMeasured = {
      for (final row in await _db.select(_db.figureMetadataEntries).get())
        if (!needsMeasuring(row.measuredJson, row.measuredVersion))
          row.figureId,
    };
    final figuresByDrawing = <String, List<Figure>>{};
    for (final figure in await figures(withPlates: true)) {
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
  /// has no measurement of the current rules (a save or add meanwhile wrote a newer one) and
  /// still exists; a figure's only if its box is still the measured cut's (a re-cut figure is
  /// measured again); a stored description is kept.
  Future<void> storeMeasurements(DrawingId drawing,
      {MeasuredDrawing? measured,
      Map<FigureId, MeasuredCut> figures = const {}}) async {
    var wrote = false;
    await _db.transaction(() async {
      final now = _now();
      if (measured != null && await this.drawing(drawing) != null) {
        final row = await (_db.select(_db.drawingMetadataEntries)
              ..where((t) => t.drawingId.equals(drawing.value)))
            .getSingleOrNull();
        if (row == null ||
            needsMeasuring(row.measuredJson, row.measuredVersion)) {
          await _db.into(_db.drawingMetadataEntries).insert(
                DrawingMetadataEntriesCompanion.insert(
                  drawingId: drawing.value,
                  measuredJson: Value(encodeMeasuredDrawing(measured)),
                  measuredVersion: const Value(measuredVersion),
                  updatedAt: now,
                ),
                onConflict: DoUpdate((_) => DrawingMetadataEntriesCompanion(
                      measuredJson: Value(encodeMeasuredDrawing(measured)),
                      measuredVersion: const Value(measuredVersion),
                      updatedAt: Value(now),
                    )),
              );
          wrote = true;
        }
      }
      if (figures.isEmpty) return;
      // A figure re-cut since it was measured has another box: its old look is not stored.
      final existing = {
        for (final row in await (_db.select(_db.figures)
              ..where((t) =>
                  t.drawingId.equals(drawing.value) &
                  t.id.isIn([for (final id in figures.keys) id.value])))
            .get())
          if (figureFromRow(row).box == figures[FigureId(row.id)]?.box) row.id,
      };
      final rows = {
        for (final row in await (_db.select(_db.figureMetadataEntries)
              ..where((t) => t.figureId.isIn(existing)))
            .get())
          row.figureId: row,
      };
      for (final MapEntry(key: id, value: (:look, box: _)) in figures.entries) {
        if (!existing.contains(id.value)) continue;
        final row = rows[id.value];
        if (row != null &&
            !needsMeasuring(row.measuredJson, row.measuredVersion)) {
          continue;
        }
        final json = encodeMeasuredLook(look);
        await _db.into(_db.figureMetadataEntries).insert(
              FigureMetadataEntriesCompanion.insert(
                figureId: id.value,
                measuredJson: Value(json),
                measuredVersion: const Value(measuredVersion),
                updatedAt: now,
              ),
              onConflict: DoUpdate((_) => FigureMetadataEntriesCompanion(
                    measuredJson: Value(json),
                    measuredVersion: const Value(measuredVersion),
                    updatedAt: Value(now),
                  )),
            );
        wrote = true;
      }
    });
    if (wrote) _changed();
  }

  // Everything.

  @override
  Future<void> deleteAll() async {
    await _db.transaction(() async {
      await _db.delete(_db.figureMetadataEntries).go();
      await _db.delete(_db.drawingMetadataEntries).go();
      await _db.delete(_db.backdropTags).go();
      await _db.delete(_db.figureTags).go();
      await _db.delete(_db.backdrops).go();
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

  /// Removes the items showing [figureIds] from every backdrop's recipe. Its flat image (a
  /// snapshot) and recipe time stay.
  Future<void> _removeFromBackdrops(Set<String> figureIds) async {
    if (figureIds.isEmpty) return;
    for (final row in await _db.select(_db.backdrops).get()) {
      final backdrop = backdropFromRow(row);
      final kept = [
        for (final item in backdrop.items)
          if (!figureIds.contains(item.figure.value)) item,
      ];
      // A deleted figure's keep/remove choice goes too.
      final base = switch (backdrop.base) {
        DrawingBase(:final drawing, :final choices)
            when choices.keys.any((f) => figureIds.contains(f.value)) =>
          DrawingBase(drawing, {
            for (final MapEntry(:key, :value) in choices.entries)
              if (!figureIds.contains(key.value)) key: value,
          }),
        final unchanged => unchanged,
      };
      if (kept.length == backdrop.items.length &&
          identical(base, backdrop.base)) {
        continue;
      }
      final changed = SavedBackdrop(
        id: backdrop.id,
        name: backdrop.name,
        base: base,
        items: kept,
        flat: backdrop.flat,
        createdAt: backdrop.createdAt,
        updatedAt: backdrop.updatedAt,
      );
      await (_db.update(_db.backdrops)..where((t) => t.id.equals(row.id)))
          .write(backdropToRow(changed));
    }
  }
}

/// A figure's background measurement and the box of the cut it measured.
typedef MeasuredCut = ({MeasuredLook look, PixelBox box});

/// A drawing with something to measure ([DriftDrawingLibrary.pendingMeasuring]).
typedef PendingMeasuring = ({
  DrawingId drawing,
  bool measureDrawing,
  List<Figure> figures,
});

/// Thrown inside [DriftDrawingLibrary.storeFlatImage]'s transaction when the recipe changed.
final class _Stale implements Exception {
  const _Stale();
}

/// Whether [bytes] start like a JPEG file (SOI marker).
bool _isJpeg(Uint8List bytes) =>
    bytes.length > 3 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xD8 &&
    bytes[2] == 0xFF;
