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
import '../domain/drawing_analysis.dart';
import '../domain/drawing_library.dart';
import '../domain/figure.dart';
import '../domain/finding_match.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import '../domain/metadata.dart';
import '../domain/saved_backdrop.dart';
import '../domain/stage_layout.dart';
import '../domain/stored_analysis.dart';
import '../domain/tags.dart';
import 'drawing_files.dart';
import 'drawing_images.dart';
import 'drawings_database.dart';
import 'analysis_codec.dart';
import 'metadata_codec.dart';
import 'parts_record_codec.dart';
import 'imaging/opencv_metadata.dart';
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
      throw ArgumentError('Only M2.5 saved backdrops had flat images');
    }
    if (origin is WithoutActors) {
      throw ArgumentError('Actor-free drawings are no longer made');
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
    await _files.write(thumbnail, inspected.thumbnail);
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
    final analysed = {
      for (final row in await (_db.selectOnly(_db.drawingAnalyses)
            ..addColumns([
              _db.drawingAnalyses.drawingId,
              _db.drawingAnalyses.analysedAt
            ]))
          .get())
        row.read(_db.drawingAnalyses.drawingId)!:
            row.read(_db.drawingAnalyses.analysedAt),
    };
    return [
      for (final row in rows)
        drawingFromRow(row,
            flatOf: owners[row.id], analysedAt: analysed[row.id]),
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
    final analysis = await (_db.select(_db.drawingAnalyses)
          ..where((t) => t.drawingId.equals(id.value)))
        .getSingleOrNull();
    return drawingFromRow(row,
        flatOf: owner == null ? null : BackdropId(owner.id),
        analysedAt: analysis?.analysedAt);
  }

  @override
  Future<Uint8List?> drawingBytes(DrawingId id) async =>
      _files.read(await _files.drawing(id));

  @override
  Future<Uint8List?> thumbnailBytes(DrawingId id) async {
    final jpeg = await _files.thumbnail(id);
    return await _files.read(jpeg) ??
        await _files.read(await _files.legacyThumbnail(id)) ??
        // Converted between the two reads (ThumbnailBackfill writes the JPEG first).
        await _files.read(jpeg);
  }

  /// The drawings whose thumbnail is still an old PNG (plan scan-session), oldest first.
  Future<List<DrawingId>> legacyThumbnails() async {
    final found = <DrawingId>[];
    for (final drawing in (await drawings()).reversed) {
      if (await (await _files.legacyThumbnail(drawing.id)).exists()) {
        found.add(drawing.id);
      }
    }
    return found;
  }

  /// Makes [id]'s thumbnail again as JPEG from the stored drawing and deletes the old PNG.
  /// Returns false (the PNG stays) if the drawing or its file is gone or there is no PNG.
  Future<bool> convertLegacyThumbnail(DrawingId id) async {
    final legacy = await _files.legacyThumbnail(id);
    if (!await legacy.exists()) return false;
    final jpeg = await drawingBytes(id);
    if (jpeg == null || await drawing(id) == null) return false;
    final inspected = await _inspect(jpeg);
    await _files.write(await _files.thumbnail(id), inspected.thumbnail);
    // Deleted meanwhile: its files go too.
    if (await drawing(id) == null) {
      await _files.delete(await _files.drawingFiles(id));
      return false;
    }
    await _files.delete([legacy]);
    return true;
  }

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
            _withMarks(
                Figure(
                  id: ids[i],
                  drawing: drawing,
                  defaultRole: drafts[i].defaultRole,
                  name: drafts[i].name,
                  makesSounds: drafts[i].makesSounds,
                  orientation: drafts[i].orientation,
                  box: drafts[i].box,
                  createdAt: existing[ids[i]]?.createdAt ?? now,
                  tags: existing[ids[i]]?.tags ?? const [],
                ),
                drafts[i].familyEdited,
                existing[ids[i]]),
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
    _changed();
    return saved;
  }

  /// [figure] with the family's marks: [marks] (the draft's), and for a kept figure
  /// ([previous]) its own plus every field whose value changes.
  static Figure _withMarks(
          Figure figure, Set<FigureField> marks, Figure? previous) =>
      figure.withFamilyEdited({
        ...marks,
        if (previous != null) ...previous.familyEdited,
        if (previous != null) ...previous.changedFields(figure),
      });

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
              defaultRole: drafts[i].defaultRole,
              name: drafts[i].name,
              makesSounds: drafts[i].makesSounds,
              orientation: drafts[i].orientation,
              box: drafts[i].box,
              createdAt: now,
              familyEdited: drafts[i].familyEdited,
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
        return added;
      });
    } catch (_) {
      await _files.discard([for (final (temp, _) in staged) temp]);
      rethrow;
    }
    for (final (temp, file) in staged) {
      await _files.commit(temp, file);
    }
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
          defaultRole: DefaultRole.fixed,
          name: previous?.name,
          makesSounds: false,
          orientation: FigureOrientation.none,
          box: PixelBox(
              x: 0, y: 0, width: owner.widthPx, height: owner.heightPx),
          createdAt: previous?.createdAt ?? now,
          tags: previous?.tags ?? const [],
          plate: recipe,
          // The family's name stays theirs (the AI scan never overwrites it).
          familyEdited: previous?.familyEdited ?? const {},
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
      {DrawingId? drawing, bool withPlates = false}) async {
    final query = _db.select(_db.figures)
      ..orderBy([(t) => OrderingTerm.asc(t.rowId)]);
    if (drawing != null) {
      query.where((t) => t.drawingId.equals(drawing.value));
    }
    if (!withPlates) query.where((t) => t.plate.isNull());
    final rows = await query.get();
    final tags = await _figureTags(drawing == null ? null : rows);
    return [
      for (final row in rows)
        figureFromRow(row, tags: tags[row.id] ?? const []),
    ];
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
      {DefaultRole? defaultRole,
      String? name,
      bool? makesSounds,
      FigureOrientation? orientation,
      bool byFamily = true}) async {
    final updated = await _db.transaction(() async {
      final current = await figure(id);
      if (current == null) throw ArgumentError('Unknown figure: ${id.value}');
      if (current.isPlate &&
          (defaultRole != null || makesSounds != null || orientation != null)) {
        throw ArgumentError('A background plate keeps its role and view');
      }
      final updated = current.withChanges(
          defaultRole: defaultRole,
          name: name,
          makesSounds: makesSounds,
          orientation: orientation,
          byFamily: byFamily);
      await (_db.update(_db.figures)..where((t) => t.id.equals(id.value)))
          .write(figureToRow(updated));
      return updated;
    });
    _changed();
    return updated;
  }

  @override
  Future<void> deleteFigure(FigureId id) async {
    final deleted = await _db.transaction(() async {
      final current = await figure(id);
      if (current == null) return false;
      if (current.isAutomaticPlate) {
        throw ArgumentError('The automatic plate goes with its drawing');
      }
      await (_db.delete(_db.figures)..where((t) => t.id.equals(id.value))).go();
      return true;
    });
    if (!deleted) return;
    await _files.delete(await _files.figureFiles(id));
    _changed();
  }

  // Legacy saved backdrops (ADR-0013), read only by the handover.

  Future<List<SavedBackdrop>> _legacyBackdrops() async {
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

  Future<SavedBackdrop?> _legacyBackdrop(BackdropId id) async {
    final row = await (_db.select(_db.backdrops)
          ..where((t) => t.id.equals(id.value)))
        .getSingleOrNull();
    if (row == null) return null;
    return backdropFromRow(row,
        tags: (await _backdropTags([row]))[row.id] ?? const []);
  }

  Future<void> _deleteLegacyBackdrop(BackdropId id) async {
    final flat = await _db.transaction(() async {
      final current = await _legacyBackdrop(id);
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
          final source = await drawing(drawingBase.drawing);
          if (source == null) continue;
          final kept = [
            for (final figure in await figures(drawing: drawingBase.drawing))
              if (drawingBase.choiceFor(figure) == BaseFigureChoice.keep)
                figure,
          ];
          final byId = {for (final figure in kept) figure.id: figure};
          base = LegacyDrawing(drawingBase.drawing, [
            for (final place in originalPlaces(source, kept))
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
  Future<void> finish(BackdropId id) => _deleteLegacyBackdrop(id);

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
  Future<List<TagCount>> allTags() async {
    // An item's tags are unique case-insensitively, so each row is one item carrying the tag.
    final figureTags = await _db.select(_db.figureTags).get();
    return countTags([
      for (final row in figureTags) [row.tag],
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

  /// Whether [id]'s stored description can't be read by this version (a newer format).
  Future<bool> _figureDescriptionUnreadable(FigureId id) async {
    final row = await (_db.select(_db.figureMetadataEntries)
          ..where((t) => t.figureId.equals(id.value)))
        .getSingleOrNull();
    return row?.descriptionJson != null &&
        figureMetadataFromRow(row!).description == null;
  }

  /// Whether [id]'s stored description can't be read by this version (a newer format).
  Future<bool> _drawingDescriptionUnreadable(DrawingId id) async {
    final row = await (_db.select(_db.drawingMetadataEntries)
          ..where((t) => t.drawingId.equals(id.value)))
        .getSingleOrNull();
    return row?.descriptionJson != null &&
        drawingMetadataFromRow(row!).description == null;
  }

  @override
  Future<FigureDescription> setFigureDescription(
      FigureId id, FigureDescription description,
      {bool byFamily = true}) async {
    final stored = await _db.transaction(() async {
      if (await figure(id) == null) {
        throw ArgumentError('Unknown figure: ${id.value}');
      }
      // A description this version can't read (a newer format) is never replaced: the write
      // would lose every field it couldn't read (code review of PR #86).
      if (await _figureDescriptionUnreadable(id)) {
        throw StateError('The description was written by a newer version');
      }
      final previous = (await figureMetadata(id))?.description;
      final next = byFamily
          ? description.copyWith(
              source: previous?.source ?? DescriptionSource.family,
              editedByFamily: {
                  ...?previous?.editedByFamily,
                  ...previous == null
                      ? {
                          for (final f in FigureDescriptionField.values)
                            if (description.has(f)) f
                        }
                      : previous.changedFields(description),
                })
          : (previous?.mergedWith(description) ?? description);
      await _writeFigureDescription(id, next);
      return next;
    });
    _changed();
    return stored;
  }

  @override
  Future<DrawingDescription> setDrawingDescription(
      DrawingId id, DrawingDescription description,
      {bool byFamily = true}) async {
    final stored = await _db.transaction(() async {
      if (await drawing(id) == null) {
        throw ArgumentError('Unknown drawing: ${id.value}');
      }
      // As for a figure: a description this version can't read is never replaced.
      if (await _drawingDescriptionUnreadable(id)) {
        throw StateError('The description was written by a newer version');
      }
      final previous = (await drawingMetadata(id))?.description;
      final next = byFamily
          ? description.copyWith(
              source: previous?.source ?? DescriptionSource.family,
              editedByFamily: {
                  ...?previous?.editedByFamily,
                  ...previous == null
                      ? {
                          for (final f in DrawingDescriptionField.values)
                            if (description.has(f)) f
                        }
                      : previous.changedFields(description),
                })
          : (previous?.mergedWith(description) ?? description);
      await _writeDrawingDescription(id, next);
      return next;
    });
    _changed();
    return stored;
  }

  Future<void> _writeFigureDescription(
      FigureId id, FigureDescription description) async {
    final (json, source) = encodeFigureDescription(description);
    final now = _now();
    await _db.into(_db.figureMetadataEntries).insert(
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

  Future<void> _writeDrawingDescription(
      DrawingId id, DrawingDescription description) async {
    final (json, source) = encodeDrawingDescription(description);
    final now = _now();
    await _db.into(_db.drawingMetadataEntries).insert(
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

  // The AI scan's record.

  @override
  Future<StoredAnalysis?> analysis(DrawingId id) async {
    final row = await (_db.select(_db.drawingAnalyses)
          ..where((t) => t.drawingId.equals(id.value)))
        .getSingleOrNull();
    final stored = row == null ? null : storedAnalysisFromRow(row);
    if (stored == null) return null;
    // A finding whose figure was deleted since is open again, so a new cut of it can take it
    // (code review).
    final ids = {
      for (final f in await figures(drawing: id, withPlates: true)) f.id
    };
    final applied = stored.applied;
    final gone = [
      for (final f in applied.figures)
        if (!ids.contains(f.figure)) f
    ];
    if (gone.isEmpty) return stored;
    return StoredAnalysis(
      analysis: stored.analysis,
      analysedAt: stored.analysedAt,
      applied: AppliedAnalysis(
        drawing: applied.drawing,
        figures: [
          for (final f in applied.figures)
            if (ids.contains(f.figure)) f
        ],
        unmatched: [
          ...applied.unmatched,
          for (final f in gone) f.finding,
        ]..sort(),
      ),
    );
  }

  @override
  Future<StoredAnalysis> applyAnalysis(
      DrawingId drawing, DrawingAnalysis analysis,
      {DateTime? analysedAt}) async {
    final stored = await _db.transaction(() async {
      final owner = await this.drawing(drawing);
      if (owner == null) {
        throw ArgumentError('Unknown drawing: ${drawing.value}');
      }
      final previous = await this.analysis(drawing);
      // Plates aren't matched: their box is the whole drawing, which would take any big
      // finding away from the figure it means (code review).
      final figures = await this.figures(drawing: drawing);
      final matches = matchFindings([
        for (final f in figures)
          normalizedBox(f.box, owner.widthPx, owner.heightPx),
      ], [
        for (final f in analysis.figures) f.box
      ]);
      final before = (await drawingMetadata(drawing))?.description;
      final described = DrawingDescription.of(analysis.drawing);
      // A description this version can't read (a newer format) is left as it is.
      final after = !DrawingDescriptionField.values.any(described.has) ||
              await _drawingDescriptionUnreadable(drawing)
          ? before
          : before?.mergedWith(described) ?? described;
      // While a field still holds the previous analysis's value, its "before" stays the value
      // from before the AI first changed it.
      final first = previous?.applied.firstBeforeDrawing(before) ?? before;
      final drawingChange =
          after == before && first == before ? null : Change(first, after);
      if (drawingChange != null) {
        await _writeDrawingDescription(drawing, after!);
      }
      final applied = <AppliedFigure>[];
      for (final (i, figure) in figures.indexed) {
        final finding = matches[i];
        if (finding == null) continue;
        applied.add(await _applyFinding(figure, analysis.figures[finding],
            finding, previous?.applied.of(figure.id)));
      }
      final used = matches.values.toSet();
      final stored = StoredAnalysis(
        analysis: analysis,
        analysedAt: (analysedAt ?? _clock()).toUtc(),
        applied: AppliedAnalysis(
          drawing: drawingChange,
          figures: applied,
          unmatched: [
            for (var j = 0; j < analysis.figures.length; j++)
              if (!used.contains(j)) j,
          ],
        ),
      );
      await _db
          .into(_db.drawingAnalyses)
          .insertOnConflictUpdate(storedAnalysisToRow(drawing, stored));
      return stored;
    });
    _changed();
    return stored;
  }

  @override
  Future<StoredAnalysis?> applyAnalysisTo(
      DrawingId drawing, Map<FigureId, int> matches) async {
    final stored = await _db.transaction(() async {
      final record = await analysis(drawing);
      if (record == null) return null;
      final findings = record.analysis.figures;
      final applied = [...record.applied.figures];
      final used = {for (final f in applied) f.finding};
      for (final MapEntry(key: id, value: finding) in matches.entries) {
        if (finding < 0 ||
            finding >= findings.length ||
            used.contains(finding) ||
            record.applied.of(id) != null) {
          continue;
        }
        final figure = await this.figure(id);
        if (figure == null || figure.drawing != drawing) continue;
        applied
            .add(await _applyFinding(figure, findings[finding], finding, null));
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
        ),
      );
      await _db
          .into(_db.drawingAnalyses)
          .insertOnConflictUpdate(storedAnalysisToRow(drawing, updated));
      return updated;
    });
    if (stored != null) _changed();
    return stored;
  }

  /// Applies [finding] (index [index]) to [figure] inside the running transaction: the fields
  /// the family didn't set (a name also when it is still the name the [previous] analysis set)
  /// and the description's fields the family didn't change. Returns what changed; a field that
  /// still holds the [previous] analysis's value keeps the value from before that analysis as
  /// its "before" ([AppliedFigure.firstBefore]).
  Future<AppliedFigure> _applyFinding(Figure figure, FigureFinding finding,
      int index, AppliedFigure? previous) async {
    final previousAiName = previous?.aiName;
    final edited = figure.familyEdited;
    final aiName = normalizeName(finding.name);
    final nameIsAis = previousAiName != null && figure.name == previousAiName;
    final takeName = aiName != null &&
        aiName != figure.name &&
        (!edited.contains(FigureField.name) || nameIsAis);
    var role = figure.defaultRole;
    bool? sounds;
    var orientation = figure.orientation;
    if (!figure.isPlate) {
      if (finding.role case final r?
          when !edited.contains(FigureField.defaultRole)) {
        role = r;
      }
      if (finding.makesSounds case final s?
          when !edited.contains(FigureField.makesSounds)) {
        sounds = s;
      } else if (edited.contains(FigureField.makesSounds)) {
        sounds = figure.makesSounds;
      }
      if (finding.orientation case final o?
          when !edited.contains(FigureField.orientation)) {
        orientation = o;
      }
    }
    var updated = figure.withChanges(
      name: takeName ? aiName : null,
      defaultRole: role,
      makesSounds: sounds,
      orientation: orientation,
    );
    if (takeName && nameIsAis) {
      // The name was the previous analysis's: the new one is the AI's too.
      updated = updated.withFamilyEdited(
          {...updated.familyEdited}..remove(FigureField.name));
    }
    final changed = figure.changedFields(updated);
    final fields = <FigureField, Change<Object?>>{
      for (final field in FigureField.values)
        if (changed.contains(field) ||
            (previous?.canUndo(figure, field) ?? false))
          field: Change(
              previous == null
                  ? figureFieldValue(figure, field)
                  : previous.firstBefore(figure, field),
              figureFieldValue(updated, field)),
    };
    if (changed.isNotEmpty) {
      await (_db.update(_db.figures)
            ..where((t) => t.id.equals(figure.id.value)))
          .write(figureToRow(updated));
    }
    final before = (await figureMetadata(figure.id))?.description;
    final described = FigureDescription.of(finding);
    // A description this version can't read (a newer format) is left as it is.
    final empty = !FigureDescriptionField.values.any(described.has) ||
        await _figureDescriptionUnreadable(figure.id);
    final after = empty ? before : before?.mergedWith(described) ?? described;
    final first = previous?.firstBeforeDescription(before) ?? before;
    final descriptionChange =
        after == before && first == before ? null : Change(first, after);
    if (after != before) {
      await _writeFigureDescription(figure.id, after!);
    }
    return AppliedFigure(
        figure: figure.id,
        finding: index,
        fields: fields,
        description: descriptionChange);
  }

  // Parts (plan figure-parts).

  @override
  Future<StoredParts?> partsRecord(FigureId id) async {
    final row = await (_db.select(_db.figurePartAnalyses)
          ..where((t) => t.figureId.equals(id.value)))
        .getSingleOrNull();
    return row == null ? null : storedPartsFromRow(row);
  }

  @override
  Future<StoredParts> applyParts(FigureId id, FigureParts parts,
      {DateTime? analysedAt}) async {
    final stored = await _db.transaction(() async {
      final figure = await this.figure(id);
      if (figure == null) throw ArgumentError('Unknown figure: ${id.value}');
      if (figure.isPlate) {
        throw ArgumentError('A background plate has no parts: ${id.value}');
      }
      if (await _figureDescriptionUnreadable(id)) {
        throw StateError('The description was written by a newer version');
      }
      final current = (await figureMetadata(id))?.description;
      final previous = await partsRecord(id);
      final stored = StoredParts(
        result: parts,
        analysedAt: (analysedAt ?? _clock()).toUtc(),
        before: previous?.firstBefore(current) ?? current?.parts ?? const [],
      );
      // Asked for, so it replaces the parts the family changed too (their mark goes).
      final base = current ?? FigureDescription(source: DescriptionSource.ai);
      await _writeFigureDescription(
          id,
          base
              .withFieldFrom(
                  FigureDescriptionField.parts,
                  FigureDescription(
                      parts: parts.parts, source: DescriptionSource.ai))
              .copyWith(editedByFamily: {
            for (final f in base.editedByFamily)
              if (f != FigureDescriptionField.parts) f,
          }));
      await _db
          .into(_db.figurePartAnalyses)
          .insertOnConflictUpdate(storedPartsToRow(id, stored));
      return stored;
    });
    _changed();
    return stored;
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
      await _db.delete(_db.drawingAnalyses).go();
      await _db.delete(_db.figurePartAnalyses).go();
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

  /// Deletes the M2.5 actor-free drawings (`without_actors`; they have no figures) and their
  /// files: nothing uses them since plates replaced them (ADR-0015, plan default-roles). Runs
  /// when the library is first used; idempotent. Returns how many were deleted.
  Future<int> removeActorFreeDrawings() async {
    final ids = await _db.transaction(() async {
      final ids = await (_db.select(_db.drawings)
            ..where((t) => t.origin.equals(withoutActorsOrigin)))
          .map((row) => row.id)
          .get();
      if (ids.isNotEmpty) {
        await (_db.delete(_db.drawings)..where((t) => t.id.isIn(ids))).go();
      }
      return ids;
    });
    if (ids.isEmpty) return 0;
    await _deleteDrawingFiles(ids);
    _changed();
    return ids.length;
  }

  Future<void> _deleteDrawingFiles(List<String> drawingIds) async {
    for (final drawing in drawingIds) {
      await _files.delete(await _files.drawingFiles(DrawingId(drawing)));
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

/// Whether [bytes] start like a JPEG file (SOI marker).
bool _isJpeg(Uint8List bytes) =>
    bytes.length > 3 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xD8 &&
    bytes[2] == 0xFF;
