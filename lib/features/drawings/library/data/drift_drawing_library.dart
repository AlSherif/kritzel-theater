// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show LazyDatabase;
import 'package:drift/native.dart';
import 'dart:typed_data';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/backdrop_handover.dart';
import '../domain/description_vocabulary.dart' show NormRect;
import '../domain/background_plates.dart';
import '../domain/drawing.dart';
import '../domain/drawing_analysis.dart';
import '../domain/drawing_library.dart';
import '../domain/drawing_clouds.dart';
import '../domain/drawing_lights.dart';
import '../domain/figure_catalog.dart';
import '../domain/figure.dart';
import '../domain/figure_deleter.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import '../domain/metadata.dart';
import '../domain/plate_findings.dart' show paintedOut;
import '../domain/sample_drawings.dart';
import '../domain/stored_analysis.dart';
import 'backdrop_handover_access.dart';
import 'drawing_files.dart';
import 'drawing_images.dart';
import 'drawings_database.dart';
import 'figure_assessment_access.dart';
import 'imaging/opencv_metadata.dart';
import 'library_access.dart';
import 'metadata_access.dart';
import 'parts_record_access.dart';
import 'plate_refresh_file.dart';
import 'row_codec.dart';
import 'scan_record_access.dart';

export 'metadata_access.dart' show MeasuredCut, PendingMeasuring;

/// [DrawingLibrary] on a drift database (`drawings.sqlite`) plus a file folder (ADR-0004).
///
/// It owns the files, the transactions and the change stream; every query goes through one
/// drift accessor per concern over the one database (architecture review A11): [LibraryAccess]
/// (drawings, figures, tags), [MetadataAccess], [ScanRecordAccess], [PartsRecordAccess],
/// [FigureAssessmentAccess] and [BackdropHandoverAccess]. Files are written before the rows that point to them and deleted
/// after the rows are gone, so a crash leaves at most an unreferenced file, never a row pointing
/// to a half file.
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
  late final _rows = LibraryAccess(_db);
  late final _metadata = MetadataAccess(_db);
  late final ScanRecordAccess _scan = ScanRecordAccess(_db, _rows, _metadata,
      assessmentOf: (id) => _assessments.record(id),
      supersedeAssessment: (id) => _assessments.supersede(id));
  late final _parts = PartsRecordAccess(_db, _rows, _metadata);
  late final FigureAssessmentAccess _assessments =
      FigureAssessmentAccess(_db, _rows, _metadata, _scan.analysis);
  late final _handover = BackdropHandoverAccess(_db, _rows);

  /// The drawings whose automatic plate is still to be painted again after a delete
  /// (architecture review B9), in a file of the library's folder.
  late final PlateRefreshMarks plateRefreshMarks =
      FilePlateRefreshMarks(_files);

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
        await _rows.insertDrawing(drawing);
        if (measured != null) {
          await _metadata.insertMeasuredDrawing(drawing.id, measured, _now());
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

  @override
  Future<List<Drawing>> drawings() async {
    final rows = await _rows.drawingRows();
    final owners = await _handover.flatOwners();
    final analysed = await _scan.analysedAtByDrawing();
    return [
      for (final row in rows)
        drawingFromRow(row,
            flatOf: owners[row.id], analysedAt: analysed[row.id]),
    ];
  }

  @override
  Future<Drawing?> drawing(DrawingId id) async {
    final row = await _rows.drawingRow(id);
    if (row == null) return null;
    return drawingFromRow(row,
        flatOf: await _handover.flatOwner(id),
        analysedAt: await _scan.analysedAt(id));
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
      final drawingIds = await _rows.drawingTree(id);
      // Backdrops based on these drawings go with them (by cascade), and so do their flat
      // images.
      final flats = await _handover.flatsBasedOn(drawingIds);
      drawingIds.addAll(flats.where((f) => !drawingIds.contains(f)));
      final figureIds = await _rows.figureIdsOf(drawingIds);
      // Figures go with their drawings (and derived drawings with their source) by cascade.
      await _rows.deleteDrawings(drawingIds);
      return (drawingIds, figureIds);
    });
    if (drawingIds.isEmpty) return;
    await _deleteDrawingFiles(drawingIds);
    for (final figure in figureIds) {
      await _files.delete(await _files.figureFiles(FigureId(figure)));
    }
    _changed();
  }

  // Figures.

  /// Stages each draft's sprite and mask under [ids], runs [write] in a transaction and moves
  /// the files into place only after it committed, so a failed write changes no file of a kept
  /// figure.
  Future<T> _withStagedFiles<T>(List<FigureId> ids, List<FigureDraft> drafts,
      Future<T> Function() write) async {
    final staged = <(File, File)>[];
    final T result;
    try {
      for (var i = 0; i < drafts.length; i++) {
        final [sprite, mask, _] = await _files.figureFiles(ids[i]);
        staged.add((await _files.stage(sprite, drafts[i].spritePng), sprite));
        staged.add((await _files.stage(mask, drafts[i].maskPng), mask));
      }
      result = await _db.transaction(write);
    } catch (_) {
      await _files.discard([for (final (temp, _) in staged) temp]);
      rethrow;
    }
    for (final (temp, file) in staged) {
      await _files.commit(temp, file);
    }
    return result;
  }

  @override
  Future<List<Figure>> saveFigures(
      DrawingId drawing, List<FigureDraft> drafts) async {
    final ids = [
      for (final draft in drafts) draft.id ?? FigureId(newRandomId(_random)),
    ];
    final (saved, removed) = await _withStagedFiles(ids, drafts, () async {
      final now = _now();
      // Read and checked inside the transaction, so overlapping saves of one drawing see each
      // other's figures. Kept figures are updated in place: their tags, description, parts and
      // assessment records (and any row a newer version linked to them) stay.
      final result = await _rows.saveCutOuts(drawing, ids, drafts, now);
      // A kept figure's measured look is the new cut's (none: measured again in the
      // background); a new figure gets its metadata as an added one does.
      await _metadata.writeSavedLooks(
          ids, [for (final d in drafts) d.measured], now,
          kept: {
            for (final d in drafts)
              if (d.id case final id?) id
          });
      return result;
    });
    for (final id in removed) {
      await _files.delete(await _files.figureFiles(id));
    }
    _changed();
    return saved;
  }

  @override
  Future<List<Figure>> addFigures(
      DrawingId drawing, List<FigureDraft> drafts) async {
    for (final draft in drafts) {
      if (draft.id != null) {
        throw ArgumentError('Added figures are new: ${draft.id!.value}');
      }
    }
    final ids = [for (final _ in drafts) FigureId(newRandomId(_random))];
    final added = await _withStagedFiles(ids, drafts, () async {
      final now = _now();
      final added = await _rows.addCutOuts(drawing, ids, drafts, now);
      await _metadata.insertFigureMetadata(
          ids, [for (final d in drafts) d.measured], now);
      return added;
    });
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
    final whole =
        PixelBox(x: 0, y: 0, width: owner.widthPx, height: owner.heightPx);
    final measured = await _measurePlateOrNull(drawing, whole, jpeg);
    final newId = FigureId(newRandomId(_random));
    // The id is known only inside the transaction (an automatic plate replaces the existing
    // one), so the file is staged under a fresh name and committed to the right one afterwards.
    final staged = await _files.stage(await _files.plateSprite(newId), jpeg);
    final Figure stored;
    try {
      stored = await _db.transaction(() async {
        final now = _now();
        final plate = await _rows.writePlate(drawing, recipe,
            replace: replace, newId: newId, box: whole, now: now);
        // The new sprite's look replaces the old one; a description stays.
        await _metadata.setMeasuredLook(plate.id, measured, now);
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
      DrawingId drawing, PixelBox whole, Uint8List jpeg) async {
    final measure = _measurePlate;
    if (measure == null) return null;
    try {
      final source = await drawingBytes(drawing);
      if (source == null) return null;
      final result = await measure(
          (jpeg: source, drawing: false, sprites: [(whole, jpeg)]));
      return result.figures.single;
    } on Object {
      return null;
    }
  }

  @override
  Future<List<Figure>> figures({DrawingId? drawing, bool withPlates = false}) =>
      _rows.readFigures(drawing: drawing, withPlates: withPlates);

  @override
  Future<Figure?> figure(FigureId id) => _rows.readFigure(id);

  @override
  Future<Uint8List?> spriteBytes(FigureId id) async =>
      // A cut-out has a PNG, a plate a JPEG; never both.
      await _files.read(await _files.sprite(id)) ??
      await _files.read(await _files.plateSprite(id));

  @override
  Future<Uint8List?> maskBytes(FigureId id) async =>
      _files.read(await _files.mask(id));

  @override
  Future<bool> hasMask(FigureId id) async => await maskBytes(id) != null;

  /// Runs [write] on [id]'s figure in a transaction (an [ArgumentError] if it is unknown) and
  /// tells the listeners.
  Future<T> _onFigure<T>(
      FigureId id, Future<T> Function(Figure current) write) async {
    final result = await _db.transaction(() async {
      final current = await figure(id);
      if (current == null) throw ArgumentError('Unknown figure: ${id.value}');
      return write(current);
    });
    _changed();
    return result;
  }

  @override
  Future<Figure> updateFigure(FigureId id,
          {DefaultRole? defaultRole,
          String? name,
          bool? makesSounds,
          FigureOrientation? orientation,
          bool byFamily = true}) =>
      _onFigure(id, (current) async {
        if (current.isPlate &&
            (defaultRole != null ||
                makesSounds != null ||
                orientation != null)) {
          throw ArgumentError('A background plate keeps its role and view');
        }
        final updated = current.withChanges(
            defaultRole: defaultRole,
            name: name,
            makesSounds: makesSounds,
            orientation: orientation,
            byFamily: byFamily);
        await _rows.writeFigure(updated);
        return updated;
      });

  @override
  Future<void> deleteFigure(FigureId id) =>
      _deleteFigure(id, (figure) => _rows.deleteFigure(figure.id));

  @override
  Future<void> putBackIntoBackground(FigureId id) =>
      _deleteFigure(id, _scan.putBack);

  /// Deletes [id]'s row with [delete] in a transaction (nothing if it is unknown; an
  /// [ArgumentError] for the automatic plate), then its files.
  Future<void> _deleteFigure(
      FigureId id, Future<void> Function(Figure figure) delete) async {
    final deleted = await _db.transaction(() async {
      final current = await figure(id);
      if (current == null) return false;
      if (current.isAutomaticPlate) {
        throw ArgumentError('The automatic plate goes with its drawing');
      }
      await delete(current);
      return true;
    });
    if (!deleted) return;
    await _files.delete(await _files.figureFiles(id));
    _changed();
  }

  // Handover of saved backdrops to stories (ADR-0015).

  @override
  Future<List<LegacyBackdrop>> pending() => _handover.pending();

  @override
  Future<void> finish(BackdropId id) async {
    final flat = await _db.transaction(() => _handover.deleteBackdrop(id));
    if (flat == null) return;
    await _deleteDrawingFiles(flat);
    _changed();
  }

  // Tags.

  @override
  Future<Figure> setFigureTags(FigureId id, List<String> tags) =>
      _onFigure(id, (current) async {
        final updated = current.withChanges(tags: tags);
        await _rows.replaceTags(id, updated.tags);
        return updated;
      });

  @override
  Future<List<TagCount>> allTags() async => countTags([
        for (final tag in await _rows.allTagValues()) [tag]
      ]);

  // Metadata.

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) =>
      _metadata.figureMetadata(id);

  @override
  Future<DrawingMetadata?> drawingMetadata(DrawingId id) =>
      _metadata.drawingMetadata(id);

  @override
  Future<List<FigureEntry>> figureEntries() async {
    final figures = await _rows.readFigures();
    final metadata = await _metadata.allMetadata();
    return [
      for (final figure in figures)
        FigureEntry(figure,
            metadata: metadata.figures[figure.id.value],
            drawing: metadata.drawings[figure.drawing.value]),
    ];
  }

  @override
  Future<PictureProgress> progress(DrawingId drawing) async {
    if (await _rows.drawingRow(drawing) == null) {
      return PictureProgress(drawing);
    }
    final figures = [
      for (final figure in await _rows.readFigures(drawing: drawing))
        if (!figure.isPlate) figure,
    ];
    var withoutParts = 0;
    for (final figure in figures) {
      if (isPartsActor(figure) && await _parts.record(figure.id) == null) {
        withoutParts++;
      }
    }
    return PictureProgress(drawing,
        aiLooked: await _scan.analysis(drawing) != null,
        figures: [for (final figure in figures) figure.id],
        actorsWithoutParts: withoutParts);
  }

  @override
  Future<FigureDescription> setFigureDescription(
          FigureId id, FigureDescription description, {bool byFamily = true}) =>
      _onFigure(
          id,
          (_) => _metadata.setFigureDescription(id, description,
              byFamily: byFamily, now: _now()));

  @override
  Future<DrawingDescription> setDrawingDescription(
      DrawingId id, DrawingDescription description,
      {bool byFamily = true}) async {
    final stored = await _db.transaction(() async {
      if (await _rows.drawingRow(id) == null) {
        throw ArgumentError('Unknown drawing: ${id.value}');
      }
      return _metadata.setDrawingDescription(id, description,
          byFamily: byFamily, now: _now());
    });
    _changed();
    return stored;
  }

  // The AI scan's record.

  @override
  Future<StoredAnalysis?> analysis(DrawingId id) => _scan.analysis(id);

  @override
  Future<List<DrawingLight>> lights(DrawingId id, {FigureId? plate}) async {
    final read = await _plateRead(id, plate);
    return read == null ? const [] : plateLights(read.analysis, read.painted);
  }

  @override
  Future<List<DrawingCloud>> clouds(DrawingId id, {FigureId? plate}) async {
    final read = await _plateRead(id, plate);
    return read == null ? const [] : plateClouds(read.analysis, read.painted);
  }

  /// The scan record of drawing [id] and the boxes of the cut-outs its plate [plate] painted
  /// out (`paintedOut`; null: the automatic plate); null without a record, for an unknown
  /// drawing, or for a [plate] that is no plate of it.
  Future<({DrawingAnalysis analysis, List<NormRect> painted})?> _plateRead(
      DrawingId id, FigureId? plate) async {
    final owner = await _rows.drawingRow(id);
    final record = owner == null ? null : await _scan.analysis(id);
    if (owner == null || record == null) return null;
    PlateRecipe recipe = const AllCutOutsRemoved();
    if (plate != null) {
      final found = await _rows.readFigure(plate);
      final chosen = found?.drawing == id ? found?.plate : null;
      if (chosen == null) return null;
      recipe = chosen;
    }
    return (
      analysis: record.analysis,
      painted: paintedOut(recipe, await _rows.readFigures(drawing: id),
          widthPx: owner.widthPx, heightPx: owner.heightPx),
    );
  }

  @override
  Future<bool> canStoreAnalysis(DrawingId drawing) async =>
      !await _scan.newer(drawing);

  @override
  Future<StoredAnalysis> applyAnalysis(
      DrawingId drawing, DrawingAnalysis analysis,
      {DateTime? analysedAt}) async {
    final stored = await _db.transaction(() async {
      final owner = await _rows.drawingRow(drawing);
      if (owner == null) {
        throw ArgumentError('Unknown drawing: ${drawing.value}');
      }
      return _scan.apply(owner, analysis, (analysedAt ?? _clock()).toUtc(),
          now: _now());
    });
    _changed();
    return stored;
  }

  @override
  Future<StoredAnalysis?> applyAnalysisTo(
      DrawingId drawing, Map<FigureId, int> matches) async {
    final stored = await _db
        .transaction(() => _scan.applyTo(drawing, matches, now: _now()));
    if (stored != null) _changed();
    return stored;
  }

  // The sample pack (plan sample-stories).

  /// Installs the sample drawing [sample] under its fixed ids, as a scan session saves a
  /// drawing: the drawing (scanned, created now) with its thumbnail, its scan record applied
  /// ([applyAnalysis]: the drawing's description), its cut-outs saved from their drafts and
  /// each matched to its finding ([applyAnalysisTo]: names, roles, views and descriptions by
  /// the AI, never over the family's marks), the AI's parts answers of its cut-outs stored and
  /// applied ([applyParts]), and its plates (the automatic one and those made on request). The measured looks it brings (the drawing's, the cut-outs', the plates') are
  /// written as [addDrawing], the save and [storePlate] write theirs; one it lacks is left for
  /// the background measuring, a missing automatic plate for the plate backfill or
  /// [BackgroundPlates.refresh]. One transaction; files first, so a failure leaves nothing of
  /// it. Returns false, writing nothing, when a drawing with its id is already there (it is
  /// never overwritten). Throws an [ArgumentError] for an image that is not a JPEG, a plate not
  /// of the drawing's size or a box outside the drawing.
  Future<bool> installSample(SampleDrawing sample) async {
    if (!_isJpeg(sample.jpeg) || sample.plates.any((p) => !_isJpeg(p.jpeg))) {
      throw ArgumentError('Not a JPEG image');
    }
    if (await _rows.drawingRow(sample.id) != null) return false;
    final inspected = await _inspect(sample.jpeg);
    for (final plate in sample.plates) {
      final size = await _inspect(plate.jpeg);
      if (size.width != inspected.width || size.height != inspected.height) {
        throw ArgumentError('A plate has its drawing\'s size');
      }
    }
    final whole =
        PixelBox(x: 0, y: 0, width: inspected.width, height: inspected.height);
    final ids = [for (final c in sample.cutOuts) c.id];
    final drafts = [for (final c in sample.cutOuts) c.draft];
    final staged = <(File, File)>[];
    Future<void> stage(File file, Uint8List bytes) async =>
        staged.add((await _files.stage(file, bytes), file));
    final bool installed;
    try {
      await stage(await _files.drawing(sample.id), sample.jpeg);
      await stage(await _files.thumbnail(sample.id), inspected.thumbnail);
      for (final c in sample.cutOuts) {
        await stage(await _files.sprite(c.id), c.draft.spritePng);
        await stage(await _files.mask(c.id), c.draft.maskPng);
      }
      for (final plate in sample.plates) {
        await stage(await _files.plateSprite(plate.id), plate.jpeg);
      }
      installed = await _db.transaction(() async {
        // Checked again inside: a concurrent install of the same pack writes it once.
        if (await _rows.drawingRow(sample.id) != null) return false;
        final now = _now();
        await _rows.insertDrawing(Drawing(
          id: sample.id,
          createdAt: now,
          widthPx: inspected.width,
          heightPx: inspected.height,
        ));
        if (sample.measured case final measured?) {
          await _metadata.insertMeasuredDrawing(sample.id, measured, now);
        }
        if (sample.analysis case final analysis?) {
          await _scan.apply((await _rows.drawingRow(sample.id))!, analysis,
              sample.analysedAt!.toUtc(),
              now: now);
        }
        await _rows.addCutOuts(sample.id, ids, drafts, now);
        await _metadata.insertFigureMetadata(
            ids, [for (final d in drafts) d.measured], now);
        if (sample.analysis != null) {
          await _scan.applyTo(
              sample.id,
              {
                for (final c in sample.cutOuts)
                  if (c.finding case final finding?) c.id: finding,
              },
              now: now);
        }
        for (final c in sample.cutOuts) {
          if (c.parts case (:final result, :final analysedAt)) {
            await _parts.apply(c.id, result,
                analysedAt: analysedAt.toUtc(), now: now);
          }
        }
        for (final plate in sample.plates) {
          // A plate is written as an upsert: never over another figure.
          if (await _rows.readFigure(plate.id) != null) {
            throw StateError('Figure ${plate.id.value} exists');
          }
          await _rows.writePlate(
              sample.id,
              plate.removed.length == ids.length
                  ? const AllCutOutsRemoved()
                  : ChosenRemoved(plate.removed),
              newId: plate.id,
              box: whole,
              now: now);
          if (plate.measured case final measured?) {
            await _metadata.setMeasuredLook(plate.id, measured, now);
          }
        }
        return true;
      });
    } catch (_) {
      await _files.discard([for (final (temp, _) in staged) temp]);
      rethrow;
    }
    if (!installed) {
      await _files.discard([for (final (temp, _) in staged) temp]);
      return false;
    }
    for (final (temp, file) in staged) {
      await _files.commit(temp, file);
    }
    _changed();
    return true;
  }

  // Parts (plan figure-parts).

  @override
  Future<StoredParts?> partsRecord(FigureId id) => _parts.record(id);

  @override
  Future<bool> canStoreParts(FigureId id) async =>
      !await _metadata.figureDescriptionUnreadable(id) &&
      !await _parts.newer(id);

  @override
  Future<StoredParts> applyParts(FigureId id, FigureParts parts,
      {DateTime? analysedAt}) async {
    final stored = await _db.transaction(() => _parts.apply(id, parts,
        analysedAt: (analysedAt ?? _clock()).toUtc(), now: _now()));
    _changed();
    return stored;
  }

  // Assessments (plan ask-the-ai-again).

  @override
  Future<StoredAssessment?> assessmentRecord(FigureId id) =>
      _assessments.record(id);

  @override
  Future<bool> canStoreAssessment(FigureId id) async =>
      !await _assessments.newer(id);

  @override
  Future<StoredAssessment> applyFigureAssessment(
      FigureId id, FigureAssessment assessment,
      {DateTime? assessedAt}) async {
    final stored = await _db.transaction(() => _assessments.apply(
        id, assessment,
        assessedAt: (assessedAt ?? _clock()).toUtc(), now: _now()));
    _changed();
    return stored;
  }

  // The background measuring ([MetadataBackfill]).

  /// Per drawing (oldest first; never a saved backdrop's flat image) whether it and which of
  /// its figures have no measurement of the current rules. Drawings with nothing to measure are
  /// left out.
  Future<List<PendingMeasuring>> pendingMeasuring() =>
      _metadata.pendingMeasuring(_rows);

  /// Stores background measurements of [drawing] and of its [figures], each only if it still
  /// has no measurement of the current rules (a save or add meanwhile wrote a newer one) and
  /// still exists; a figure's only if its box is still the measured cut's (a re-cut figure is
  /// measured again); a stored description is kept.
  Future<void> storeMeasurements(DrawingId drawing,
      {MeasuredDrawing? measured,
      Map<FigureId, MeasuredCut> figures = const {}}) async {
    final wrote = await _db.transaction(() => _metadata.storeMeasurements(
        _rows, drawing,
        measured: measured, figures: figures, now: _now()));
    if (wrote) _changed();
  }

  // Everything.

  @override
  Future<void> deleteAll() async {
    await _db.transaction(() async {
      await _scan.deleteAll();
      await _parts.deleteAll();
      await _assessments.deleteAll();
      await _metadata.deleteAll();
      await _handover.deleteAll();
      await _rows.deleteAll();
    });
    await _files.deleteAll();
    _changed();
  }

  /// Deletes the M2.5 actor-free drawings (`without_actors`; they have no figures) and their
  /// files: nothing uses them since plates replaced them (ADR-0015, plan default-roles). Runs
  /// when the library is first used; idempotent. Returns how many were deleted.
  Future<int> removeActorFreeDrawings() async {
    final ids = await _db.transaction(() async {
      final ids = await _rows.drawingIdsOfOrigin(withoutActorsOrigin);
      if (ids.isNotEmpty) await _rows.deleteDrawings(ids);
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

/// Whether [bytes] start like a JPEG file (SOI marker).
bool _isJpeg(Uint8List bytes) =>
    bytes.length > 3 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xD8 &&
    bytes[2] == 0xFF;
