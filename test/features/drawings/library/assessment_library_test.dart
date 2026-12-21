// SPDX-License-Identifier: AGPL-3.0-or-later

// A figure's assessment ("Ask the AI again", plan ask-the-ai-again) in the drift library: the
// record, the apply under the scan's rules (the family's values win), the undo back to the value
// before the AI, the newer of the scan and the assessment, the robustness of the stored record.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/figure_assessment_codec.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/library/domain/stored_analysis.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

Future<InspectedDrawing> _inspect(Uint8List encoded) async =>
    (width: 400, height: 300, thumbnail: Uint8List.fromList([7, 7]));

FigureAssessment assessmentOf(FigureFinding finding,
        {String model = 'test/model'}) =>
    FigureAssessment(
        formatVersion: 1,
        model: model,
        costUsd: 0.0004,
        language: 'de',
        finding: finding);

FigureFinding dragon({String? name = 'Fauchi', bool makesSounds = true}) =>
    FigureFinding(
      name: name,
      role: DefaultRole.actor,
      makesSounds: makesSounds,
      orientation: FigureOrientation.sideLeft,
      sizeClass: SizeClass.large,
      what: 'Drache',
      summary: 'Ein grüner Drache mit Flügeln.',
      tags: TagSet({
        TagCategory.kind: ['creature', 'dragon'],
      }),
      extras: const {'light': 'glows'},
    );

void main() {
  late Directory temp;
  late DriftDrawingLibrary library;
  late DrawingsDatabase db;
  late Drawing drawing;
  late Figure figure;
  var tick = 0;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('assessment_test');
    db = DrawingsDatabase(NativeDatabase.memory());
    library = DriftDrawingLibrary(
      db,
      DrawingFiles(() async => Directory('${temp.path}/drawings')),
      inspect: _inspect,
      clock: () => DateTime.utc(2026, 12, 21).add(Duration(seconds: tick++)),
    );
    drawing =
        await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]));
    [figure] = await library.saveFigures(drawing.id, [
      FigureDraft(
        spritePng: Uint8List.fromList([1]),
        maskPng: Uint8List.fromList([1]),
        box: PixelBox(x: 20, y: 30, width: 240, height: 220),
        defaultRole: DefaultRole.movable,
        orientation: FigureOrientation.sideRight,
      )
    ]);
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  /// The scan matched the figure: the AI's first values ("Lizzy", a lizard).
  Future<void> scanned() => library.applyAnalysis(
      drawing.id,
      DrawingAnalysis(
        formatVersion: 2,
        model: 'test/model',
        language: 'de',
        drawing: DrawingFindings(title: 'Bild'),
        figures: [
          FigureFinding(
            box: NormRect(0.05, 0.1, 0.65, 0.84),
            name: 'Lizzy',
            role: DefaultRole.movable,
            makesSounds: false,
            orientation: FigureOrientation.front,
            what: 'Eidechse',
            summary: 'Eine Eidechse.',
          ),
        ],
      ),
      analysedAt: DateTime.utc(2026, 12, 21, 8));

  Future<FigureDescription?> description() async =>
      (await library.figureMetadata(figure.id))?.description;

  test('stores the answer and applies it where the family set nothing',
      () async {
    final stored = await library.applyFigureAssessment(
        figure.id, assessmentOf(dragon()),
        assessedAt: DateTime.utc(2026, 12, 21, 9));
    final now = (await library.figure(figure.id))!;
    expect(now.name, 'Fauchi');
    expect(now.namedByAi, isTrue);
    expect(now.defaultRole, DefaultRole.actor);
    expect(now.makesSounds, isTrue);
    expect(now.orientation, FigureOrientation.sideLeft);
    final d = (await description())!;
    expect(d.what, 'Drache');
    expect(d.summary, 'Ein grüner Drache mit Flügeln.');
    expect(d.sizeClass, SizeClass.large);
    expect(d.tags.prefixed, ['kind:creature', 'kind:dragon']);

    final record = (await library.assessmentRecord(figure.id))!;
    expect(record.assessedAt, DateTime.utc(2026, 12, 21, 9));
    expect(record.assessment.finding.extras, {'light': 'glows'});
    expect(record.assessment.model, 'test/model');
    expect(record.applied.figure, figure.id);
    expect(record.applied.fields[FigureField.name],
        const Change<Object?>(null, 'Fauchi'));
    expect(record.applied.canUndo(now, FigureField.defaultRole), isTrue);
    expect(record.applied.beforeValue(FigureField.defaultRole),
        DefaultRole.movable);
    expect(stored.applied.description!.before, isNull);
    expect(await library.canStoreAssessment(figure.id), isTrue);
  });

  test('the family\'s name and every value they set stay', () async {
    await library.updateFigure(figure.id,
        name: 'Rexi', makesSounds: true, orientation: FigureOrientation.front);
    await library.setFigureDescription(figure.id,
        FigureDescription(what: 'Dino', source: DescriptionSource.family));
    final stored = await library.applyFigureAssessment(
        figure.id, assessmentOf(dragon(makesSounds: false)));
    final now = (await library.figure(figure.id))!;
    expect(now.name, 'Rexi');
    expect(now.makesSounds, isTrue);
    expect(now.orientation, FigureOrientation.front);
    expect(now.defaultRole, DefaultRole.actor, reason: 'not set by them');
    final d = (await description())!;
    expect(d.what, 'Dino');
    expect(d.summary, 'Ein grüner Drache mit Flügeln.');
    expect(stored.applied.fields.keys, [FigureField.defaultRole]);
    expect(stored.applied.canUndo(now, FigureField.name), isFalse);
  });

  test('replaces the scan\'s values; the undo goes back to before the AI',
      () async {
    await scanned();
    final scannedFigure = (await library.figure(figure.id))!;
    expect(scannedFigure.name, 'Lizzy');
    final stored = await library.applyFigureAssessment(
        figure.id, assessmentOf(dragon()),
        assessedAt: DateTime.utc(2026, 12, 21, 9));
    final now = (await library.figure(figure.id))!;
    expect(now.name, 'Fauchi', reason: 'the scan\'s name was the AI\'s');
    expect(now.orientation, FigureOrientation.sideLeft);
    expect((await description())!.what, 'Drache');
    // The undo goes to the value before the AI first changed it.
    expect(stored.applied.beforeValue(FigureField.name), isNull);
    expect(stored.applied.beforeValue(FigureField.orientation),
        FigureOrientation.sideRight);
    expect(stored.applied.canUndo(now, FigureField.orientation), isTrue);
    expect(stored.applied.description!.before?.what, isNull);
    // The newer record is the one the undo follows.
    final latest = latestApplied(figure.id,
        scan: await library.analysis(drawing.id),
        assessment: await library.assessmentRecord(figure.id));
    expect(latest!.aiName, 'Fauchi');
  });

  test('a second assessment keeps the first one\'s before', () async {
    await library.applyFigureAssessment(figure.id, assessmentOf(dragon()));
    final second = await library.applyFigureAssessment(
        figure.id, assessmentOf(dragon(name: 'Glutzahn')));
    final now = (await library.figure(figure.id))!;
    expect(now.name, 'Glutzahn');
    expect(second.applied.fields[FigureField.name],
        const Change<Object?>(null, 'Glutzahn'));
    expect(second.applied.fields[FigureField.defaultRole],
        const Change<Object?>(DefaultRole.movable, DefaultRole.actor));
  });

  test('a scan after the assessment is the newer record, and chains', () async {
    await library.applyFigureAssessment(figure.id, assessmentOf(dragon()),
        assessedAt: DateTime.utc(2026, 12, 21, 7));
    await scanned();
    final scan = (await library.analysis(drawing.id))!;
    final assessment = await library.assessmentRecord(figure.id);
    final latest =
        latestApplied(figure.id, scan: scan, assessment: assessment)!;
    expect(latest.aiName, 'Lizzy');
    // Its "before" is the value from before the assessment set it.
    expect(latest.beforeValue(FigureField.name), isNull);
    expect(latest.beforeValue(FigureField.orientation),
        FigureOrientation.sideRight);
    expect(latestApplied(figure.id, scan: null, assessment: assessment)!.aiName,
        'Fauchi');
    expect(latestApplied(figure.id), isNull);
    expect(
        latestApplied(const FigureId('other'), assessment: assessment), isNull);
  });

  test('a plate or an unknown figure is refused', () async {
    expect(
        () => library.applyFigureAssessment(
            const FigureId('nope'), assessmentOf(dragon())),
        throwsArgumentError);
    final plate = await library.storePlate(drawing.id,
        Uint8List.fromList([0xFF, 0xD8, 0xFF, 2]), const AllCutOutsRemoved());
    expect(
        () => library.applyFigureAssessment(plate.id, assessmentOf(dragon())),
        throwsArgumentError);
  });

  test('the record goes with its figure and with everything', () async {
    await library.applyFigureAssessment(figure.id, assessmentOf(dragon()));
    expect(await db.select(db.figureAssessments).get(), hasLength(1));
    await library.deleteFigure(figure.id);
    expect(await db.select(db.figureAssessments).get(), isEmpty);
  });

  test(
      'a save of the drawing keeps the record of a kept figure, not of a '
      'removed one', () async {
    await library.applyFigureAssessment(figure.id, assessmentOf(dragon()));
    final before = await library.assessmentRecord(figure.id);
    // The review saves the figure again (same id, a new cut) with a new one beside it.
    final draft = FigureDraft(
      id: figure.id,
      spritePng: Uint8List.fromList([2]),
      maskPng: Uint8List.fromList([2]),
      box: PixelBox(x: 22, y: 30, width: 238, height: 220),
      defaultRole: DefaultRole.actor,
    );
    final other = FigureDraft(
      spritePng: Uint8List.fromList([3]),
      maskPng: Uint8List.fromList([3]),
      box: PixelBox(x: 300, y: 10, width: 50, height: 50),
      defaultRole: DefaultRole.movable,
    );
    final [_, added] = await library.saveFigures(drawing.id, [draft, other]);
    final after = await library.assessmentRecord(figure.id);
    expect(after, isNotNull);
    expect(after!.assessedAt, before!.assessedAt);
    expect(after.applied.fields.keys, before.applied.fields.keys);
    expect(after.applied.fields, isNotEmpty);
    expect(await library.assessmentRecord(added.id), isNull);
    // Saved without the figure: its record goes with it.
    await library.saveFigures(drawing.id, [
      FigureDraft(
        id: added.id,
        spritePng: Uint8List.fromList([3]),
        maskPng: Uint8List.fromList([3]),
        box: PixelBox(x: 300, y: 10, width: 50, height: 50),
        defaultRole: DefaultRole.movable,
      )
    ]);
    expect(await db.select(db.figureAssessments).get(), isEmpty);
  });

  test(
      'the review matching the assessed figure to an open finding later: the '
      'scan entry takes the before along, the record is superseded', () async {
    // The scan found something elsewhere: the figure stays unmatched.
    await library.applyAnalysis(
        drawing.id,
        DrawingAnalysis(
          formatVersion: 2,
          model: 'test/model',
          language: 'de',
          drawing: DrawingFindings(),
          figures: [
            FigureFinding(
                box: NormRect(0.9, 0.9, 1, 1),
                name: 'Lizzy',
                role: DefaultRole.movable,
                what: 'Eidechse'),
          ],
        ),
        analysedAt: DateTime.utc(2026, 12, 21, 8));
    await library.applyFigureAssessment(figure.id, assessmentOf(dragon()),
        assessedAt: DateTime.utc(2026, 12, 21, 9));
    expect((await library.figure(figure.id))!.name, 'Fauchi');

    final stored = await library.applyAnalysisTo(drawing.id, {figure.id: 0});
    final entry = stored!.applied.of(figure.id)!;
    expect((await library.figure(figure.id))!.name, 'Lizzy');
    expect((await description())!.what, 'Eidechse');
    expect(await library.assessmentRecord(figure.id), isNull);
    // The undo goes back to before any AI: no name, a movable thing.
    expect(entry.fields[FigureField.name]!.before, isNull);
    expect(entry.fields[FigureField.defaultRole]?.before ?? DefaultRole.movable,
        DefaultRole.movable);
    expect(entry.description!.before?.what, isNull);
    expect(entry.description!.before?.summary, isNull);
  });

  group('the stored record (ADR-0026)', () {
    Future<FigureAssessmentRow> row() =>
        db.select(db.figureAssessments).getSingle();

    test('keeps unknown fields and writes them back', () async {
      await library.applyFigureAssessment(figure.id, assessmentOf(dragon()));
      final stored = await row();
      final result = jsonDecode(stored.resultJson) as Map<String, Object?>;
      final applied = jsonDecode(stored.appliedJson) as Map<String, Object?>;
      await (db.update(db.figureAssessments)).write(FigureAssessmentsCompanion(
        resultJson: Value(jsonEncode({...result, 'glow': 'soft'})),
        appliedJson: Value(jsonEncode({...applied, 'lights': 2})),
      ));
      final read = (await library.assessmentRecord(figure.id))!;
      expect(read.unknown, {'glow': 'soft'});
      expect(read.appliedUnknown, {'lights': 2});
      expect(read.assessment.finding.name, 'Fauchi');
      final written = storedAssessmentToRow(figure.id, read);
      expect(
          jsonDecode(written.resultJson.value), containsPair('glow', 'soft'));
      expect(jsonDecode(written.appliedJson.value), containsPair('lights', 2));
    });

    test('a newer record is read as far as understood and never replaced',
        () async {
      await library.applyFigureAssessment(figure.id, assessmentOf(dragon()));
      final stored = await row();
      final result = jsonDecode(stored.resultJson) as Map<String, Object?>;
      await (db.update(db.figureAssessments)).write(FigureAssessmentsCompanion(
        resultJson:
            Value(jsonEncode({...result, 'version': 2, 'mood': 'brave'})),
      ));
      final read = (await library.assessmentRecord(figure.id))!;
      expect(read.assessment.finding.what, 'Drache');
      expect(read.unknown, {'mood': 'brave'});
      expect(await library.canStoreAssessment(figure.id), isFalse);
      expect(
          () => library.applyFigureAssessment(
              figure.id, assessmentOf(dragon(name: 'Neu'))),
          throwsStateError);
      expect((await library.figure(figure.id))!.name, 'Fauchi');
    });

    test('a broken record reads as none and is replaced by the next answer',
        () async {
      await library.applyFigureAssessment(figure.id, assessmentOf(dragon()));
      await (db.update(db.figureAssessments)).write(
          const FigureAssessmentsCompanion(resultJson: Value('{"version":1}')));
      expect(await library.assessmentRecord(figure.id), isNull);
      expect(await library.canStoreAssessment(figure.id), isTrue);
      await library.applyFigureAssessment(
          figure.id, assessmentOf(dragon(name: 'Neu')));
      expect(
          (await library.assessmentRecord(figure.id))!.assessment.finding.name,
          'Neu');
    });
  });
}
