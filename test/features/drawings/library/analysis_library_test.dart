// SPDX-License-Identifier: AGPL-3.0-or-later

// The AI scan's record and its apply rules in the drift library (plan ai-scan, Decisions 1–5):
// who wins per field, the record's before/after values, re-analysis, descriptions.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/analysis_codec.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/library/domain/stored_analysis.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

/// Every "JPEG" is a 400 × 300 image.
Future<InspectedDrawing> _inspect(Uint8List encoded) async =>
    (width: 400, height: 300, thumbnail: Uint8List.fromList([7, 7]));

Uint8List _jpeg() => Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);

/// A box in the 400 × 300 drawing.
PixelBox _box(int x, int y, int w, int h) =>
    PixelBox(x: x, y: y, width: w, height: h);

/// [box] in 0..1 of the 400 × 300 drawing.
NormRect _norm(PixelBox box) => NormRect(box.x / 400, box.y / 300,
    (box.x + box.width) / 400, (box.y + box.height) / 300);

DrawingAnalysis analysisOf(List<FigureFinding> figures,
        {DrawingFindings? drawing, String model = 'test/model'}) =>
    DrawingAnalysis(
      formatVersion: 2,
      model: model,
      costUsd: 0.0008,
      language: 'de',
      drawing: drawing ?? DrawingFindings(title: 'Im Garten'),
      figures: figures,
    );

void main() {
  late Directory temp;
  late DriftDrawingLibrary library;
  late DrawingsDatabase db;
  var tick = 0;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('analysis_test');
    db = DrawingsDatabase(NativeDatabase.memory());
    library = DriftDrawingLibrary(
      db,
      DrawingFiles(() async => Directory('${temp.path}/drawings')),
      inspect: _inspect,
      clock: () => DateTime.utc(2026, 12, 16).add(Duration(seconds: tick++)),
    );
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  FigureDraft draft(PixelBox box,
          {String? name,
          DefaultRole role = DefaultRole.movable,
          FigureOrientation orientation = FigureOrientation.sideRight,
          Set<FigureField> familyEdited = const {}}) =>
      FigureDraft(
        spritePng: Uint8List.fromList([1]),
        maskPng: Uint8List.fromList([1]),
        box: box,
        defaultRole: role,
        name: name,
        orientation: orientation,
        familyEdited: familyEdited,
      );

  final catBox = _box(20, 30, 100, 120);
  final treeBox = _box(250, 10, 120, 260);
  final sunBox = _box(300, 0, 60, 50);

  FigureFinding cat({String? name = 'Minka'}) => FigureFinding(
        box: NormRect(0.06, 0.11, 0.31, 0.52),
        name: name,
        role: DefaultRole.actor,
        makesSounds: true,
        orientation: FigureOrientation.sideLeft,
        sizeClass: SizeClass.small,
        what: 'Katze',
        summary: 'Eine Katze mit Streifen.',
        tags: TagSet({
          TagCategory.kind: ['animal', 'cat'],
          TagCategory.mood: ['cheerful'],
        }),
        colours: [ColourWord.orange],
      );

  FigureFinding tree() => FigureFinding(
        box: _norm(treeBox),
        name: 'Großer Baum',
        role: DefaultRole.fixed,
        makesSounds: false,
        orientation: FigureOrientation.none,
        what: 'Baum',
      );

  FigureFinding unmatchedBird() => FigureFinding(
      box: NormRect(0.4, 0.7, 0.5, 0.8), name: 'Vogel', what: 'Vogel');

  test(
      'applies names, roles, sounds, orientation and descriptions to matched '
      'figures and records before and after', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [catFigure, treeFigure] =
        await library.saveFigures(drawing.id, [draft(catBox), draft(treeBox)]);

    final stored = await library.applyAnalysis(
        drawing.id,
        analysisOf([cat(), tree(), unmatchedBird(), FigureFinding(name: 'x')],
            drawing: DrawingFindings(
                title: 'Im Garten',
                summary: 'Eine Katze unter einem Baum.',
                tags: TagSet({
                  TagCategory.theme: ['garden']
                }),
                stageSetTitle: 'Der Garten',
                setting: 'ein Garten im Sommer')),
        analysedAt: DateTime.utc(2026, 12, 16, 9));

    final cat1 = (await library.figure(catFigure.id))!;
    expect((cat1.name, cat1.defaultRole, cat1.makesSounds, cat1.orientation),
        ('Minka', DefaultRole.actor, true, FigureOrientation.sideLeft));
    expect(cat1.familyEdited, isEmpty);
    expect(cat1.namedByAi, isTrue);
    final tree1 = (await library.figure(treeFigure.id))!;
    expect((tree1.name, tree1.defaultRole, tree1.orientation),
        ('Großer Baum', DefaultRole.fixed, FigureOrientation.none));

    final catDescription =
        (await library.figureMetadata(catFigure.id))!.description!;
    expect(catDescription.what, 'Katze');
    expect(catDescription.sizeClass, SizeClass.small);
    expect(catDescription.tags.prefixed,
        ['kind:animal', 'kind:cat', 'mood:cheerful']);
    expect(catDescription.source, DescriptionSource.ai);
    final sheet = (await library.drawingMetadata(drawing.id))!.description!;
    expect((sheet.title, sheet.stageSetTitle, sheet.setting),
        ('Im Garten', 'Der Garten', 'ein Garten im Sommer'));

    // The record.
    expect(stored.applied.unmatched, [2, 3]);
    expect(stored.unmatchedFindings, [2, 3]);
    final catApplied = stored.applied.of(catFigure.id)!;
    expect(catApplied.finding, 0);
    expect(catApplied.fields[FigureField.name], const Change(null, 'Minka'));
    expect(catApplied.fields[FigureField.defaultRole],
        const Change(DefaultRole.movable, DefaultRole.actor));
    expect(
        catApplied.fields[FigureField.makesSounds], const Change(false, true));
    expect(catApplied.fields[FigureField.orientation],
        const Change(FigureOrientation.sideRight, FigureOrientation.sideLeft));
    expect(catApplied.description!.before, isNull);
    expect(catApplied.description!.after!.what, 'Katze');
    expect(stored.applied.drawing!.before, isNull);
    expect(stored.applied.drawing!.after!.title, 'Im Garten');

    // Read back from the database.
    final read = (await library.analysis(drawing.id))!;
    expect(read.analysedAt, DateTime.utc(2026, 12, 16, 9));
    expect(read.analysis.model, 'test/model');
    expect(read.analysis.costUsd, 0.0008);
    expect(read.analysis.figures, hasLength(4));
    expect(read.analysis.figures[3].box, isNull);
    expect(read.analysis.figures[0].tags.prefixed, cat().tags.prefixed);
    expect(read.applied.of(catFigure.id)!.fields, catApplied.fields);
    expect(read.applied.of(treeFigure.id)!.finding, 1);
    expect(read.applied.unmatched, [2, 3]);
    expect((await library.drawing(drawing.id))!.analysedAt,
        DateTime.utc(2026, 12, 16, 9));
    expect((await library.drawings()).single.analysedAt,
        DateTime.utc(2026, 12, 16, 9));
  });

  test('never overwrites what the family set', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [catFigure] = await library.saveFigures(drawing.id, [
      draft(catBox,
          name: 'Tiger',
          orientation: FigureOrientation.front,
          familyEdited: {FigureField.name, FigureField.orientation}),
    ]);
    // The family makes it fixed and silent in the figure sheet.
    await library.updateFigure(catFigure.id, defaultRole: DefaultRole.fixed);
    expect((await library.figure(catFigure.id))!.familyEdited, {
      FigureField.name,
      FigureField.orientation,
      FigureField.defaultRole,
    });
    await library.setFigureDescription(catFigure.id,
        FigureDescription(what: 'Tiger', source: DescriptionSource.family));

    final stored = await library.applyAnalysis(drawing.id, analysisOf([cat()]));
    final figure = (await library.figure(catFigure.id))!;
    expect(figure.name, 'Tiger');
    expect(figure.defaultRole, DefaultRole.fixed);
    expect(figure.orientation, FigureOrientation.front);
    // "Makes sounds" wasn't the family's own choice: the AI's applies.
    expect(figure.makesSounds, isTrue);
    expect(figure.namedByAi, isFalse);
    final description =
        (await library.figureMetadata(catFigure.id))!.description!;
    expect(description.what, 'Tiger', reason: 'the family wrote it');
    expect(description.summary, 'Eine Katze mit Streifen.');
    expect(description.source, DescriptionSource.family);
    final applied = stored.applied.of(catFigure.id)!;
    expect(applied.fields.keys, [FigureField.makesSounds]);
  });

  test(
      'a plate is never matched (its box is the whole drawing); remaking it '
      'keeps the family\'s name', () async {
    final drawing = await library.addDrawing(_jpeg());
    final plate = await library.storePlate(
        drawing.id, _jpeg(), const AllCutOutsRemoved());
    final stored = await library.applyAnalysis(
        drawing.id,
        analysisOf([
          FigureFinding(
              box: NormRect(0.2, 0.2, 0.8, 0.8),
              name: 'Drache',
              role: DefaultRole.actor,
              what: 'Drache'),
        ]));
    expect(stored.applied.figures, isEmpty);
    expect(stored.applied.unmatched, [0],
        reason: 'the uncut dragon stays open for its own figure');
    expect((await library.figure(plate.id))!.name, isNull);
    expect((await library.figureMetadata(plate.id))?.description, isNull);

    await library.updateFigure(plate.id, name: 'Unser Garten');
    final remade = await library.storePlate(
        drawing.id, _jpeg(), const AllCutOutsRemoved());
    expect(remade.id, plate.id);
    expect(remade.familyEdited, {FigureField.name});
    expect((await library.figure(plate.id))!.namedByAi, isFalse);
  });

  test('a finding whose figure was deleted is open again', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [catFigure] = await library.saveFigures(drawing.id, [draft(catBox)]);
    await library.applyAnalysis(drawing.id, analysisOf([cat(), tree()]));
    expect((await library.analysis(drawing.id))!.unmatchedFindings, [1]);
    await library.deleteFigure(catFigure.id);
    final record = (await library.analysis(drawing.id))!;
    expect(record.applied.figures, isEmpty);
    expect(record.unmatchedFindings, [0, 1]);
    // A new cut of the cat takes it.
    final [again] = await library.addFigures(drawing.id, [draft(catBox)]);
    final updated = (await library.applyAnalysisTo(drawing.id, {again.id: 0}))!;
    expect(updated.applied.of(again.id)!.finding, 0);
    expect((await library.figure(again.id))!.name, 'Minka');
  });

  group('put back into the background (plan exploration-fixes, Decision 1)',
      () {
    test(
        'deletes the figure and rejects its finding: never reopened, never '
        'offered to the cut assist; a new analysis starts without rejections',
        () async {
      final drawing = await library.addDrawing(_jpeg());
      final [catFigure, treeFigure] = await library
          .saveFigures(drawing.id, [draft(catBox), draft(treeBox)]);
      await library.applyAnalysis(
          drawing.id, analysisOf([cat(), tree(), unmatchedBird()]));
      expect((await library.analysis(drawing.id))!.unmatchedFindings, [2]);

      await library.putBackIntoBackground(treeFigure.id);
      expect(await library.figure(treeFigure.id), isNull);
      final record = (await library.analysis(drawing.id))!;
      expect(record.rejectedFindings, [1]);
      expect(record.unmatchedFindings, [2]);
      expect(record.findingsToCut(), [2]);
      expect(record.applied.of(treeFigure.id), isNull);
      expect(record.applied.of(catFigure.id)!.finding, 0);

      // A plain delete still reopens its finding (it is meant to be cut again).
      await library.deleteFigure(catFigure.id);
      final after = (await library.analysis(drawing.id))!;
      expect(after.unmatchedFindings, [0, 2]);
      expect(after.rejectedFindings, [1]);
      // The review can't match a new cut to the rejected finding.
      final [again] = await library.addFigures(drawing.id, [draft(treeBox)]);
      final applied =
          (await library.applyAnalysisTo(drawing.id, {again.id: 1}))!;
      expect(applied.applied.of(again.id), isNull);
      expect(applied.rejectedFindings, [1], reason: 'kept by applyAnalysisTo');

      // Analysing again starts a new record without rejections.
      final fresh = await library.applyAnalysis(
          drawing.id, analysisOf([cat(), tree(), unmatchedBird()]));
      expect(fresh.applied.rejected, isEmpty);
      expect(fresh.applied.of(again.id)!.finding, 1);
    });

    test('refuses the automatic plate and a figure not matched to a finding',
        () async {
      final drawing = await library.addDrawing(_jpeg());
      final [catFigure, treeFigure] = await library
          .saveFigures(drawing.id, [draft(catBox), draft(treeBox)]);
      final plate = await library.storePlate(
          drawing.id, _jpeg(), const AllCutOutsRemoved());
      await library.applyAnalysis(drawing.id, analysisOf([cat()]));
      await expectLater(
          library.putBackIntoBackground(plate.id), throwsArgumentError);
      await expectLater(
          library.putBackIntoBackground(treeFigure.id), throwsArgumentError,
          reason: 'not matched: the Figures tab\'s delete');
      expect(await library.figure(treeFigure.id), isNotNull);
      expect(await library.figure(plate.id), isNotNull);
      expect(await library.figure(catFigure.id), isNotNull);
      // Unknown ids are ignored.
      await library.putBackIntoBackground(const FigureId('nobody'));
    });

    test(
        'under a scan record of a newer version only deletes the figure and '
        'leaves the record (ADR-0026, plan glow-tags)', () async {
      final drawing = await library.addDrawing(_jpeg());
      final [catFigure] =
          await library.saveFigures(drawing.id, [draft(catBox)]);
      await library.applyAnalysis(drawing.id, analysisOf([cat()]));
      const newer = '{"version":99}';
      await (db.update(db.drawingAnalyses)
            ..where((t) => t.drawingId.equals(drawing.id.value)))
          .write(const DrawingAnalysesCompanion(appliedJson: Value(newer)));
      await library.putBackIntoBackground(catFigure.id);
      expect(await library.figure(catFigure.id), isNull);
      final row = await (db.select(db.drawingAnalyses)
            ..where((t) => t.drawingId.equals(drawing.id.value)))
          .getSingle();
      expect(row.appliedJson, newer);
    });

    test(
        'the record round-trips its rejections; a version 1 record reads with '
        'none', () async {
      final drawing = await library.addDrawing(_jpeg());
      final [catFigure] =
          await library.saveFigures(drawing.id, [draft(catBox)]);
      await library.applyAnalysis(
          drawing.id, analysisOf([cat(), tree(), unmatchedBird()]));
      await library.putBackIntoBackground(catFigure.id);
      final row = await (db.select(db.drawingAnalyses)
            ..where((t) => t.drawingId.equals(drawing.id.value)))
          .getSingle();
      final applied = jsonDecode(row.appliedJson) as Map<String, Object?>;
      expect(applied['version'], analysisRecordVersion);
      expect(applied['rejected'], [0]);
      expect(storedAnalysisFromRow(row)!.rejectedFindings, [0]);

      // As version 1 wrote it: no `rejected`.
      final v1 = row.copyWith(
        resultJson: jsonEncode({
          ...(jsonDecode(row.resultJson) as Map<String, Object?>),
          'version': 1,
        }),
        appliedJson: jsonEncode({
          ...(Map.of(applied)..remove('rejected')),
          'version': 1,
        }),
      );
      expect(isNewerAnalysisRecord(v1), isFalse);
      final old = storedAnalysisFromRow(v1)!;
      expect(old.rejectedFindings, isEmpty);
      expect(old.unmatchedFindings, [1, 2]);
    });
  });

  test('a description this version can\'t read is left as it is', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [catFigure] = await library.saveFigures(drawing.id, [draft(catBox)]);
    const newer = '{"version":99,"what":"Tiger"}';
    await db.into(db.figureMetadataEntries).insertOnConflictUpdate(
        FigureMetadataEntriesCompanion.insert(
            figureId: catFigure.id.value,
            descriptionJson: const Value(newer),
            descriptionSource: const Value('family'),
            updatedAt: DateTime.utc(2026, 12, 16)));
    await db.into(db.drawingMetadataEntries).insertOnConflictUpdate(
        DrawingMetadataEntriesCompanion.insert(
            drawingId: drawing.id.value,
            descriptionJson: const Value(newer),
            descriptionSource: const Value('family'),
            updatedAt: DateTime.utc(2026, 12, 16)));
    final stored = await library.applyAnalysis(drawing.id, analysisOf([cat()]));
    expect(stored.applied.drawing, isNull);
    expect(stored.applied.of(catFigure.id)!.description, isNull);
    final figureRow = await (db.select(db.figureMetadataEntries)
          ..where((t) => t.figureId.equals(catFigure.id.value)))
        .getSingle();
    expect(figureRow.descriptionJson, newer);
    final drawingRow = await (db.select(db.drawingMetadataEntries)
          ..where((t) => t.drawingId.equals(drawing.id.value)))
        .getSingle();
    expect(drawingRow.descriptionJson, newer);
    expect((await library.figure(catFigure.id))!.name, 'Minka',
        reason: 'the fields are applied as usual');
  });

  test(
      'an edit never replaces a description a newer version wrote '
      '(the family\'s and the AI\'s writes)', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [catFigure] = await library.saveFigures(drawing.id, [draft(catBox)]);
    const newer = '{"version":99,"what":"Tiger","mood":"brave"}';
    await db.into(db.figureMetadataEntries).insertOnConflictUpdate(
        FigureMetadataEntriesCompanion.insert(
            figureId: catFigure.id.value,
            descriptionJson: const Value(newer),
            descriptionSource: const Value('family'),
            updatedAt: DateTime.utc(2026, 12, 16)));
    await db.into(db.drawingMetadataEntries).insertOnConflictUpdate(
        DrawingMetadataEntriesCompanion.insert(
            drawingId: drawing.id.value,
            descriptionJson: const Value(newer),
            descriptionSource: const Value('family'),
            updatedAt: DateTime.utc(2026, 12, 16)));
    // Read as far as it is understood (ADR-0026, plan mouths), never rewritten.
    final read = (await library.figureMetadata(catFigure.id))!.description!;
    expect(read.what, 'Tiger');
    expect(read.unknown, {'mood': 'brave'});
    for (final byFamily in [true, false]) {
      await expectLater(
          library.setFigureDescription(
              catFigure.id,
              FigureDescription(
                  what: 'Katze', source: DescriptionSource.family),
              byFamily: byFamily),
          throwsStateError);
      await expectLater(
          library.setDrawingDescription(
              drawing.id,
              DrawingDescription(
                  title: 'Garten', source: DescriptionSource.family),
              byFamily: byFamily),
          throwsStateError);
    }
    final figureRow = await (db.select(db.figureMetadataEntries)
          ..where((t) => t.figureId.equals(catFigure.id.value)))
        .getSingle();
    expect(figureRow.descriptionJson, newer);
    final drawingRow = await (db.select(db.drawingMetadataEntries)
          ..where((t) => t.drawingId.equals(drawing.id.value)))
        .getSingle();
    expect(drawingRow.descriptionJson, newer);
  });

  test(
      'a scan record of a newer version is never replaced; a broken one is '
      '(architecture review A8)', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [figure] = await library.saveFigures(drawing.id, [draft(catBox)]);
    await library.applyAnalysis(
        drawing.id, analysisOf([FigureFinding(box: cat().box, name: 'Minka')]));
    const newer = '{"version":99}';
    for (final column in ['result', 'applied']) {
      final original = await (db.select(db.drawingAnalyses)
            ..where((t) => t.drawingId.equals(drawing.id.value)))
          .getSingle();
      await (db.update(db.drawingAnalyses)
            ..where((t) => t.drawingId.equals(drawing.id.value)))
          .write(column == 'result'
              ? const DrawingAnalysesCompanion(resultJson: Value(newer))
              : const DrawingAnalysesCompanion(appliedJson: Value(newer)));
      await expectLater(
          library.applyAnalysis(drawing.id,
              analysisOf([FigureFinding(box: cat().box, name: 'Tiger')])),
          throwsStateError,
          reason: 'newer $column');
      expect(await library.canStoreAnalysis(drawing.id), isFalse,
          reason: 'asked before a paid send');
      final row = await (db.select(db.drawingAnalyses)
            ..where((t) => t.drawingId.equals(drawing.id.value)))
          .getSingle();
      expect(column == 'result' ? row.resultJson : row.appliedJson, newer);
      expect((await library.figure(figure.id))!.name, 'Minka',
          reason: 'nothing of the answer is applied');
      await db.into(db.drawingAnalyses).insertOnConflictUpdate(original);
    }

    await (db.update(db.drawingAnalyses)
          ..where((t) => t.drawingId.equals(drawing.id.value)))
        .write(const DrawingAnalysesCompanion(resultJson: Value('[')));
    expect(await library.canStoreAnalysis(drawing.id), isTrue);
    await library.applyAnalysis(
        drawing.id, analysisOf([FigureFinding(box: cat().box, name: 'Tiger')]));
    expect((await library.analysis(drawing.id))!.analysis.figures.single.name,
        'Tiger',
        reason: 'a broken record is not newer: analysing again replaces it');
  });

  test('a name the AI left out or left empty changes nothing', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [figure] = await library.saveFigures(drawing.id, [draft(catBox)]);
    final stored = await library.applyAnalysis(
        drawing.id,
        analysisOf([
          FigureFinding(box: cat().box, name: null),
        ]));
    expect((await library.figure(figure.id))!.name, isNull);
    final applied = stored.applied.of(figure.id)!;
    expect(applied.fields, isEmpty, reason: 'still matched and listed');
    expect(applied.description, isNull, reason: 'nothing to describe');
    expect(await library.figureMetadata(figure.id), isNull);
  });

  test(
      'analysing again replaces the record; its before values are the values '
      'just before that run, or before the previous analysis where a field '
      'still holds its value; the previous AI name may be replaced', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [catFigure, sunFigure] = await library.saveFigures(drawing.id, [
      draft(catBox),
      draft(sunBox, name: 'Sonne', familyEdited: {FigureField.name}),
    ]);
    await library.applyAnalysis(drawing.id, analysisOf([cat(name: 'Minka')]));
    // The family saves it again with the AI's name marked as its own: still the AI's name,
    // so a new analysis may replace it.
    final [kept, _] = await library.saveFigures(drawing.id, [
      FigureDraft(
          id: catFigure.id,
          spritePng: Uint8List.fromList([1]),
          maskPng: Uint8List.fromList([1]),
          box: catBox,
          defaultRole: DefaultRole.actor,
          name: 'Minka',
          makesSounds: true,
          orientation: FigureOrientation.sideLeft,
          familyEdited: {FigureField.name}),
      FigureDraft(
          id: sunFigure.id,
          spritePng: Uint8List.fromList([1]),
          maskPng: Uint8List.fromList([1]),
          box: sunBox,
          defaultRole: DefaultRole.movable,
          name: 'Sonne'),
    ]);
    expect(kept.familyEdited, {FigureField.name});

    final second = await library.applyAnalysis(
        drawing.id,
        analysisOf([
          cat(name: 'Mieze'),
          FigureFinding(box: _norm(sunBox), name: 'Sonnenschein'),
        ], model: 'test/other'),
        analysedAt: DateTime.utc(2026, 12, 17));
    final renamed = (await library.figure(catFigure.id))!;
    expect(renamed.name, 'Mieze');
    expect(renamed.familyEdited, isEmpty, reason: 'the AI\'s name again');
    expect((await library.figure(sunFigure.id))!.name, 'Sonne',
        reason: 'typed by the family');
    final catApplied = second.applied.of(catFigure.id)!;
    expect(catApplied.fields[FigureField.name], const Change('Minka', 'Mieze'));
    expect(catApplied.fields[FigureField.defaultRole],
        const Change(DefaultRole.movable, DefaultRole.actor),
        reason: 'still the first analysis\'s role: before is the value from '
            'before the AI');
    final read = (await library.analysis(drawing.id))!;
    expect(read.analysis.model, 'test/other');
    expect(read.analysedAt, DateTime.utc(2026, 12, 17));
  });

  test('a name the family typed stays, also when an analysis gave the same one',
      () async {
    final drawing = await library.addDrawing(_jpeg());
    final [catFigure] = await library.saveFigures(drawing.id, [
      draft(catBox, name: 'Minka', familyEdited: {FigureField.name})
    ]);
    // A first analysis that the family's name happens to equal.
    await library.applyAnalysis(drawing.id, analysisOf([cat(name: 'Minka')]));
    // Not the AI's: the family typed it, and the AI's name was the same.
    final first = (await library.analysis(drawing.id))!;
    expect(first.applied.of(catFigure.id)!.aiName, isNull,
        reason: 'the name didn\'t change');
    await library.applyAnalysis(drawing.id, analysisOf([cat(name: 'Mieze')]));
    expect((await library.figure(catFigure.id))!.name, 'Minka',
        reason: 'the AI never set it, so it stays the family\'s');
  });

  test('applyAnalysisTo applies the record to figures saved afterwards',
      () async {
    final drawing = await library.addDrawing(_jpeg());
    final first = await library.applyAnalysis(
        drawing.id, analysisOf([cat(), tree(), unmatchedBird()]));
    expect(first.applied.figures, isEmpty);
    expect(first.applied.unmatched, [0, 1, 2]);
    expect((await library.drawingMetadata(drawing.id))!.description!.title,
        'Im Garten');

    final [catFigure, treeFigure] =
        await library.saveFigures(drawing.id, [draft(catBox), draft(treeBox)]);
    final updated = (await library
        .applyAnalysisTo(drawing.id, {catFigure.id: 0, treeFigure.id: 0}))!;
    expect(updated.applied.figures.map((f) => f.figure), [catFigure.id],
        reason: 'a finding is used once');
    expect(updated.applied.unmatched, [1, 2]);
    expect((await library.figure(catFigure.id))!.name, 'Minka');
    expect((await library.figure(treeFigure.id))!.name, isNull);
    // Again for the same figure: left out.
    final again = (await library
        .applyAnalysisTo(drawing.id, {catFigure.id: 2, treeFigure.id: 1}))!;
    expect(again.applied.of(catFigure.id)!.finding, 0);
    expect(again.applied.of(treeFigure.id)!.finding, 1);
    expect(again.applied.unmatched, [2]);
    expect(
        await library.applyAnalysisTo(
            (await library.addDrawing(_jpeg())).id, {catFigure.id: 0}),
        isNull);
  });

  test('saveFigures keeps the marks and marks what the review changed',
      () async {
    final drawing = await library.addDrawing(_jpeg());
    final [figure] = await library.saveFigures(drawing.id, [draft(catBox)]);
    await library.applyAnalysis(drawing.id, analysisOf([cat()]));
    final named = (await library.figure(figure.id))!;
    // Saved again unchanged: no marks.
    var [saved] = await library.saveFigures(drawing.id, [
      FigureDraft(
          id: figure.id,
          spritePng: Uint8List.fromList([1]),
          maskPng: Uint8List.fromList([1]),
          box: catBox,
          defaultRole: named.defaultRole,
          name: named.name,
          makesSounds: named.makesSounds,
          orientation: named.orientation),
    ]);
    expect(saved.familyEdited, isEmpty);
    // Renamed in the review: marked.
    [saved] = await library.saveFigures(drawing.id, [
      FigureDraft(
          id: figure.id,
          spritePng: Uint8List.fromList([1]),
          maskPng: Uint8List.fromList([1]),
          box: catBox,
          defaultRole: named.defaultRole,
          name: 'Tiger',
          makesSounds: named.makesSounds,
          orientation: named.orientation),
    ]);
    expect(saved.familyEdited, {FigureField.name});
    expect((await library.figure(figure.id))!.familyEdited, {FigureField.name});
  });

  test('the "found by the AI" mark is saved, kept and survives edits',
      () async {
    final drawing = await library.addDrawing(_jpeg());
    final [found, local] = await library.saveFigures(drawing.id, [
      FigureDraft(
          spritePng: Uint8List.fromList([1]),
          maskPng: Uint8List.fromList([1]),
          box: catBox,
          defaultRole: DefaultRole.actor,
          foundByAi: true),
      draft(treeBox),
    ]);
    expect([found.foundByAi, local.foundByAi], [true, false]);
    expect((await library.figure(found.id))!.foundByAi, isTrue);
    // Saved again from the review without the mark (an older draft): it stays.
    final [kept, _] = await library.saveFigures(drawing.id, [
      draft(catBox, name: 'Minka')._withId(found.id),
      draft(treeBox)._withId(local.id),
    ]);
    expect(kept.foundByAi, isTrue);
    // The family's edits and the AI's apply keep it.
    expect((await library.updateFigure(found.id, name: 'Tiger')).foundByAi,
        isTrue);
    await library.applyAnalysis(drawing.id, analysisOf([cat()]));
    expect((await library.figure(found.id))!.foundByAi, isTrue);
    expect((await library.figure(local.id))!.foundByAi, isFalse);
  });

  test('updateFigure by the AI marks nothing', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [figure] = await library.saveFigures(drawing.id, [draft(catBox)]);
    final updated =
        await library.updateFigure(figure.id, name: 'Minka', byFamily: false);
    expect(updated.familyEdited, isEmpty);
    final byFamily =
        await library.updateFigure(figure.id, defaultRole: DefaultRole.actor);
    expect(byFamily.familyEdited,
        {FigureField.defaultRole, FigureField.makesSounds});
  });

  test('descriptions: the family\'s fields win field by field', () async {
    final drawing = await library.addDrawing(_jpeg());
    final mine = await library.setDrawingDescription(
        drawing.id,
        DrawingDescription(
            title: 'Unser Garten', source: DescriptionSource.family));
    expect(mine.editedByFamily, {DrawingDescriptionField.title});
    final ai = await library.setDrawingDescription(
        drawing.id,
        DrawingDescription(
            title: 'Im Garten',
            summary: 'Ein Garten.',
            source: DescriptionSource.ai),
        byFamily: false);
    expect((ai.title, ai.summary), ('Unser Garten', 'Ein Garten.'));
    final edited = await library.setDrawingDescription(
        drawing.id,
        DrawingDescription(
            title: 'Unser Garten',
            summary: 'Unser Garten im Mai.',
            source: DescriptionSource.family));
    expect(edited.editedByFamily,
        {DrawingDescriptionField.title, DrawingDescriptionField.summary});
    expect(edited.source, DescriptionSource.family);
    await expectLater(
        library.setFigureDescription(const FigureId('nope'),
            FigureDescription(source: DescriptionSource.family)),
        throwsArgumentError);
  });

  test('keeps every AI text whole, however long', () async {
    final drawing = await library.addDrawing(_jpeg());
    final [figure] = await library.saveFigures(drawing.id, [draft(catBox)]);
    final long = 'Ü' * AnalysisLimits.maxTextLength;
    await library.applyAnalysis(
        drawing.id,
        analysisOf([
          FigureFinding(
            box: cat().box,
            name: long,
            summary: long,
            tags: TagSet({
              TagCategory.kind: [for (var i = 0; i < 40; i++) 'word $i $long'],
            }),
          ),
        ], drawing: DrawingFindings(title: long)));
    expect((await library.figure(figure.id))!.name, long);
    final description = (await library.figureMetadata(figure.id))!.description!;
    expect(description.summary, long);
    expect(description.tags.words[TagCategory.kind], hasLength(40));
    expect(
        (await library.drawingMetadata(drawing.id))!.description!.title, long);
    expect((await library.analysis(drawing.id))!.analysis.figures.single.name,
        long);
  });

  test(
      'a newer record reads as far as it is understood (ADR-0026, plan '
      'glow-tags); deleting the drawing deletes it', () async {
    final drawing = await library.addDrawing(_jpeg());
    final stored = await library.applyAnalysis(drawing.id, analysisOf([cat()]));
    final row = storedAnalysisToRow(drawing.id, stored);
    final newer = {
      ...(jsonDecode(row.resultJson.value) as Map<String, Object?>),
      'version': analysisRecordVersion + 1,
    };
    final newerRow = DrawingAnalysisRow(
      drawingId: drawing.id.value,
      analysedAt: stored.analysedAt,
      model: 'm',
      formatVersion: 2,
      language: 'de',
      resultJson: jsonEncode(newer),
      appliedJson: row.appliedJson.value,
    );
    expect(
        storedAnalysisFromRow(newerRow)!.analysis.figures.single.name, 'Minka');
    expect(isNewerAnalysisRecord(newerRow), isTrue);
    // A broken value still reads as none.
    expect(
        storedAnalysisFromRow(DrawingAnalysisRow(
          drawingId: drawing.id.value,
          analysedAt: stored.analysedAt,
          model: 'm',
          formatVersion: 2,
          language: 'de',
          resultJson: jsonEncode({...newer, 'figures': 'none'}),
          appliedJson: row.appliedJson.value,
        )),
        isNull);
    await library.deleteDrawing(drawing.id);
    expect(await library.analysis(drawing.id), isNull);
    await expectLater(
        library.applyAnalysis(drawing.id, analysisOf([])), throwsArgumentError);
  });

  test('the record keeps extras and figures without a box', () async {
    final drawing = await library.addDrawing(_jpeg());
    await library.applyAnalysis(
        drawing.id,
        DrawingAnalysis(
          formatVersion: 2,
          model: 'm',
          language: 'en',
          drawing: DrawingFindings(extras: const {'weather': 'sunny'}),
          figures: [
            FigureFinding(extras: const {
              'box': [5, 5, 5, 5],
              'role': 'villain',
            }),
          ],
          extras: const {
            'figures': ['not an object'],
          },
        ));
    final read = (await library.analysis(drawing.id))!.analysis;
    expect(read.extras, {
      'figures': ['not an object'],
    });
    expect(read.drawing.extras, {'weather': 'sunny'});
    expect(read.figures.single.extras['role'], 'villain');
    expect(read.costUsd, isNull);
  });

  group('undo to the value before the AI (plan ai-results-review)', () {
    test(
        'offers undo while the AI\'s value is kept, not after the family\'s edit',
        () async {
      final drawing = await library.addDrawing(_jpeg());
      final [catFigure] = await library.saveFigures(drawing.id, [
        draft(catBox, name: 'Tiger', familyEdited: {FigureField.name})
      ]);
      final stored =
          await library.applyAnalysis(drawing.id, analysisOf([cat()]));
      final applied = stored.applied.of(catFigure.id)!;
      var figure = (await library.figure(catFigure.id))!;

      // The family's name: the AI didn't change it, nothing to undo.
      expect(applied.canUndo(figure, FigureField.name), isFalse);
      // The AI's role, sounds and orientation: undo back to the values before.
      for (final field in [
        FigureField.defaultRole,
        FigureField.makesSounds,
        FigureField.orientation
      ]) {
        expect(applied.canUndo(figure, field), isTrue, reason: '$field');
      }
      expect(applied.beforeValue(FigureField.defaultRole), DefaultRole.movable);
      expect(applied.beforeValue(FigureField.orientation),
          FigureOrientation.sideRight);

      // The family picks another view: that is their decision, no undo.
      figure = await library.updateFigure(catFigure.id,
          orientation: FigureOrientation.front);
      expect(applied.canUndo(figure, FigureField.orientation), isFalse);
      // Even when they pick the AI's value again.
      figure = await library.updateFigure(catFigure.id,
          orientation: FigureOrientation.sideLeft);
      expect(applied.canUndo(figure, FigureField.orientation), isFalse);

      // Undo the role: the value before, as the family's.
      figure = await library.updateFigure(catFigure.id,
          defaultRole:
              applied.beforeValue(FigureField.defaultRole)! as DefaultRole,
          makesSounds: figure.makesSounds);
      expect(figure.defaultRole, DefaultRole.movable);
      expect(figure.familyEdited, contains(FigureField.defaultRole));
      expect(applied.canUndo(figure, FigureField.defaultRole), isFalse);
      expect(applied.canUndo(figure, FigureField.makesSounds), isTrue,
          reason: 'sounds still the AI\'s');
    });

    test(
        'after a second analysis the undo goes back to the value from before '
        'the first, not to the first analysis\'s value', () async {
      final drawing = await library.addDrawing(_jpeg());
      final [catFigure] =
          await library.saveFigures(drawing.id, [draft(catBox)]);
      await library.applyAnalysis(drawing.id, analysisOf([cat()]));
      // The family changes the orientation after the first analysis: theirs, never carried.
      await library.updateFigure(catFigure.id,
          orientation: FigureOrientation.front);
      final second = await library.applyAnalysis(
          drawing.id,
          analysisOf([
            FigureFinding(
              box: cat().box,
              name: 'Mieze',
              role: DefaultRole.actor,
              makesSounds: true,
              orientation: FigureOrientation.sideRight,
              what: 'Kater',
            )
          ], drawing: DrawingFindings(title: 'Im Park')));
      final applied = second.applied.of(catFigure.id)!;
      var figure = (await library.figure(catFigure.id))!;
      expect((figure.name, figure.defaultRole), ('Mieze', DefaultRole.actor));
      // The name: changed twice by the AI, its undo clears it (empty before the first).
      expect(applied.canUndo(figure, FigureField.name), isTrue);
      expect(applied.beforeValue(FigureField.name), isNull);
      // The role: set by the first analysis, confirmed by the second: still undoable to the
      // value from before the AI.
      expect(applied.canUndo(figure, FigureField.defaultRole), isTrue);
      expect(applied.beforeValue(FigureField.defaultRole), DefaultRole.movable);
      expect(applied.canUndo(figure, FigureField.orientation), isFalse,
          reason: 'the family\'s');
      // The description: "what" goes back to none, the summary (only the first analysis gave
      // one) too.
      final description =
          (await library.figureMetadata(catFigure.id))!.description!;
      expect(description.what, 'Kater');
      for (final field in [
        FigureDescriptionField.what,
        FigureDescriptionField.summary
      ]) {
        expect(applied.canUndoDescription(description, field), isTrue,
            reason: field.name);
        expect(
            applied.undoneDescription(description, field).has(field), isFalse,
            reason: field.name);
      }
      // The drawing's title: back to none, not to the first analysis's.
      final drawingDescription =
          (await library.drawingMetadata(drawing.id))!.description!;
      expect(drawingDescription.title, 'Im Park');
      expect(
          second.applied
              .undoneDrawing(drawingDescription, DrawingDescriptionField.title)
              .title,
          isNull);
      // The undo is the family's and stays through a third analysis.
      figure = await library.updateFigure(catFigure.id,
          name: applied.beforeValue(FigureField.name) as String? ?? '');
      final third = await library.applyAnalysis(
          drawing.id, analysisOf([cat(name: 'Tiger')]));
      figure = (await library.figure(catFigure.id))!;
      expect(figure.name, isNull);
      expect(third.applied.of(catFigure.id)!.canUndo(figure, FigureField.name),
          isFalse);
    });

    test('an undone field stays when the image is analysed again', () async {
      final drawing = await library.addDrawing(_jpeg());
      final [catFigure] =
          await library.saveFigures(drawing.id, [draft(catBox)]);
      var stored = await library.applyAnalysis(drawing.id, analysisOf([cat()]));
      var applied = stored.applied.of(catFigure.id)!;
      var figure = (await library.figure(catFigure.id))!;
      expect(applied.canUndo(figure, FigureField.name), isTrue);
      expect(applied.beforeValue(FigureField.name), isNull);
      // Undo the name (empty before): cleared, the family's.
      figure = await library.updateFigure(catFigure.id, name: '');
      expect(figure.name, isNull);
      expect(applied.canUndo(figure, FigureField.name), isFalse);
      // Undo "what" in the description.
      var description =
          (await library.figureMetadata(catFigure.id))!.description!;
      expect(
          applied.canUndoDescription(description, FigureDescriptionField.what),
          isTrue);
      expect(applied.canUndoDescription(null, FigureDescriptionField.what),
          isFalse);
      description = await library.setFigureDescription(catFigure.id,
          applied.undoneDescription(description, FigureDescriptionField.what));
      expect(description.what, isNull);
      expect(description.summary, 'Eine Katze mit Streifen.');
      expect(description.editedByFamily, {FigureDescriptionField.what});
      expect(
          applied.canUndoDescription(description, FigureDescriptionField.what),
          isFalse);
      expect(
          applied.canUndoDescription(
              description, FigureDescriptionField.summary),
          isTrue);

      // Analysing again keeps what the family undid; the new record offers no undo there.
      stored = await library.applyAnalysis(
          drawing.id, analysisOf([cat(name: 'Mieze')]));
      figure = (await library.figure(catFigure.id))!;
      description = (await library.figureMetadata(catFigure.id))!.description!;
      expect(figure.name, isNull);
      expect(description.what, isNull);
      applied = stored.applied.of(catFigure.id)!;
      expect(applied.canUndo(figure, FigureField.name), isFalse);
      expect(
          applied.canUndoDescription(description, FigureDescriptionField.what),
          isFalse);
    });

    test('a field the AI left as it was offers no undo', () async {
      final drawing = await library.addDrawing(_jpeg());
      final [treeFigure] = await library.saveFigures(drawing.id, [
        draft(treeBox,
            role: DefaultRole.fixed, orientation: FigureOrientation.none)
      ]);
      final stored =
          await library.applyAnalysis(drawing.id, analysisOf([tree()]));
      final applied = stored.applied.of(treeFigure.id)!;
      final figure = (await library.figure(treeFigure.id))!;
      expect(applied.canUndo(figure, FigureField.defaultRole), isFalse);
      expect(applied.canUndo(figure, FigureField.orientation), isFalse);
      expect(applied.canUndo(figure, FigureField.name), isTrue);
      final description =
          (await library.figureMetadata(treeFigure.id))!.description!;
      expect(
          applied.canUndoDescription(
              description, FigureDescriptionField.sizeClass),
          isFalse,
          reason: 'the AI gave no size class');
    });

    test('the drawing\'s fields: undo, tags included', () async {
      final drawing = await library.addDrawing(_jpeg());
      await library.setDrawingDescription(
          drawing.id,
          DrawingDescription(
              title: 'Unser Bild', source: DescriptionSource.family));
      final stored = await library.applyAnalysis(
          drawing.id,
          analysisOf(const [],
              drawing: DrawingFindings(
                  title: 'Im Garten',
                  summary: 'Ein Garten.',
                  tags: TagSet({
                    TagCategory.theme: ['garden'],
                    TagCategory.technique: ['pencil'],
                  }))));
      final applied = stored.applied;
      var description =
          (await library.drawingMetadata(drawing.id))!.description!;
      expect(description.title, 'Unser Bild', reason: 'the family\'s');
      expect(applied.canUndoDrawing(description, DrawingDescriptionField.title),
          isFalse);
      expect(
          applied.canUndoDrawing(description, DrawingDescriptionField.summary),
          isTrue);
      expect(applied.canUndoDrawing(description, DrawingDescriptionField.tags),
          isTrue);
      expect(
          applied.canUndoDrawing(description, DrawingDescriptionField.setting),
          isFalse);

      // The family removes one tag: their edit, no undo.
      final edited = await library.setDrawingDescription(
          drawing.id,
          description.withFieldFrom(
              DrawingDescriptionField.tags,
              DrawingDescription(
                  tags: TagSet({
                    TagCategory.theme: ['garden']
                  }),
                  source: DescriptionSource.family)));
      expect(applied.canUndoDrawing(edited, DrawingDescriptionField.tags),
          isFalse);

      description = await library.setDrawingDescription(drawing.id,
          applied.undoneDrawing(edited, DrawingDescriptionField.summary));
      expect(description.summary, isNull);
      expect(description.tags.prefixed, ['theme:garden']);
      expect(description.title, 'Unser Bild');
    });
  });
}

extension on FigureDraft {
  /// This draft keeping the figure [id].
  FigureDraft _withId(FigureId id) => FigureDraft(
        id: id,
        spritePng: spritePng,
        maskPng: maskPng,
        box: box,
        defaultRole: defaultRole,
        name: name,
        makesSounds: makesSounds,
        orientation: orientation,
        familyEdited: familyEdited,
        foundByAi: foundByAi,
      );
}
