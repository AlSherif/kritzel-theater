// SPDX-License-Identifier: AGPL-3.0-or-later

// A figure's parts in the drift library (plan figure-parts, Decisions 1–4): the record, the
// apply that replaces the description's parts, the undo, a second run, removing a part.

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_images.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/data/parts_record_codec.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

Future<InspectedDrawing> _inspect(Uint8List encoded) async =>
    (width: 400, height: 300, thumbnail: Uint8List.fromList([7, 7]));

PartFinding part(String label, {int? attachedTo, PartLink? link}) =>
    PartFinding(
      label: label,
      summary: '$label of the cat',
      box: NormRect(0.1, 0.1, 0.4, 0.5),
      attach: NormPoint(0.3, 0.4),
      attachedTo: attachedTo,
      link: link ?? PartLink.joint,
    );

FigureParts partsOf(List<PartFinding> parts, {String model = 'test/model'}) =>
    FigureParts(
      formatVersion: 1,
      model: model,
      costUsd: 0.0004,
      language: 'de',
      parts: parts,
      extras: const {'note': 'kept'},
    );

List<String?> labels(FigureDescription? d) =>
    [for (final p in d?.parts ?? const <PartFinding>[]) p.label];

void main() {
  late Directory temp;
  late DriftDrawingLibrary library;
  late DrawingsDatabase db;
  late Figure cat;
  var tick = 0;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('parts_test');
    db = DrawingsDatabase(NativeDatabase.memory());
    library = DriftDrawingLibrary(
      db,
      DrawingFiles(() async => Directory('${temp.path}/drawings')),
      inspect: _inspect,
      clock: () => DateTime.utc(2026, 12, 17).add(Duration(seconds: tick++)),
    );
    final drawing =
        await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]));
    [cat] = await library.saveFigures(drawing.id, [
      FigureDraft(
        spritePng: Uint8List.fromList([1]),
        maskPng: Uint8List.fromList([1]),
        box: PixelBox(x: 20, y: 30, width: 240, height: 220),
        defaultRole: DefaultRole.actor,
        name: 'Minka',
      )
    ]);
  });

  tearDown(() async {
    await library.close();
    await temp.delete(recursive: true);
  });

  Future<FigureDescription?> description() async =>
      (await library.figureMetadata(cat.id))?.description;

  test('applying stores the record and writes the parts as the AI\'s',
      () async {
    await library.setFigureDescription(cat.id,
        FigureDescription(what: 'Katze', source: DescriptionSource.family));
    expect(await library.partsRecord(cat.id), isNull);
    final stored = await library.applyParts(
        cat.id, partsOf([part('Schwanz'), part('Ohr', attachedTo: 0)]));
    expect(stored.before, isEmpty);
    expect(stored.analysedAt.isUtc, isTrue);
    final read = (await library.partsRecord(cat.id))!;
    expect([for (final p in read.result.parts) p.label], ['Schwanz', 'Ohr']);
    expect(read.result.parts[1].attachedTo, 0);
    expect(read.result.parts[0].box, NormRect(0.1, 0.1, 0.4, 0.5));
    expect(read.result.parts[0].attach, NormPoint(0.3, 0.4));
    expect(read.result.extras, {'note': 'kept'});
    expect(read.result.costUsd, 0.0004);
    final d = (await description())!;
    expect(labels(d), ['Schwanz', 'Ohr']);
    expect(d.what, 'Katze', reason: 'the other fields stay');
    expect(d.editedByFamily, {FigureDescriptionField.what});
    expect(read.canUndo(d), isTrue);
  });

  test('undo puts back the parts before, as the family\'s', () async {
    final stored = await library.applyParts(cat.id, partsOf([part('Schwanz')]));
    final d = (await description())!;
    final undone = await library.setFigureDescription(cat.id, stored.undone(d));
    expect(undone.parts, isEmpty);
    expect(undone.editedByFamily, contains(FigureDescriptionField.parts));
    expect(stored.canUndo(undone), isFalse);
  });

  test('removing a part is the family\'s edit: no undo after it', () async {
    final stored = await library.applyParts(
        cat.id, partsOf([part('Schwanz'), part('Ohr')]));
    final d = (await description())!;
    final edited = await library.setFigureDescription(
        cat.id,
        d.withFieldFrom(
            FigureDescriptionField.parts,
            FigureDescription(
                parts: [d.parts[0]], source: DescriptionSource.family)));
    expect(labels(edited), ['Schwanz']);
    expect(edited.editedByFamily, {FigureDescriptionField.parts});
    expect(stored.canUndo(edited), isFalse);
  });

  test(
      'a second run replaces the record and the family\'s parts; its before is '
      'the value before the AI while the parts still were the first run\'s',
      () async {
    await library.applyParts(cat.id, partsOf([part('Schwanz')]));
    var second = await library.applyParts(
        cat.id, partsOf([part('Bein'), part('Kopf')], model: 'other/model'));
    expect((await library.partsRecord(cat.id))!.result.model, 'other/model');
    expect(second.before, isEmpty, reason: 'still the first run\'s parts');
    // The family removes one; a third run replaces their parts, before = theirs.
    final d = (await description())!;
    await library.setFigureDescription(
        cat.id,
        d.withFieldFrom(
            FigureDescriptionField.parts,
            FigureDescription(
                parts: [d.parts[1]], source: DescriptionSource.family)));
    second = await library.applyParts(cat.id, partsOf([part('Flügel')]));
    expect([for (final p in second.before) p.label], ['Kopf']);
    final now = (await description())!;
    expect(labels(now), ['Flügel']);
    expect(now.editedByFamily, isNot(contains(FigureDescriptionField.parts)),
        reason: 'asked for, so the AI\'s again');
    expect(second.canUndo(now), isTrue);
    expect(labels(second.undone(now)), ['Kopf']);
  });

  test('an answer without parts is kept and empties the parts', () async {
    await library.applyParts(cat.id, partsOf([part('Schwanz')]));
    final stored = await library.applyParts(cat.id, partsOf(const []));
    expect(labels(await description()), isEmpty);
    expect(stored.result.parts, isEmpty);
    expect(stored.canUndo(await description()), isFalse,
        reason: 'the empty answer equals the parts before the first run');
  });

  test('unknown figures, plates and unreadable descriptions are refused',
      () async {
    await expectLater(
        library.applyParts(const FigureId('nope'), partsOf(const [])),
        throwsArgumentError);
    final plate = await library.storePlate(cat.drawing,
        Uint8List.fromList([0xFF, 0xD8, 0xFF, 2]), const AllCutOutsRemoved());
    await expectLater(
        library.applyParts(plate.id, partsOf(const [])), throwsArgumentError);

    const newer = '{"version":99,"parts":[]}';
    await db.into(db.figureMetadataEntries).insertOnConflictUpdate(
        FigureMetadataEntriesCompanion.insert(
            figureId: cat.id.value,
            descriptionJson: const Value(newer),
            descriptionSource: const Value('ai'),
            updatedAt: DateTime.utc(2026, 12, 17)));
    expect(await library.canStoreParts(cat.id), isFalse,
        reason: 'a newer description: asked before a paid send');
    await expectLater(library.applyParts(cat.id, partsOf([part('Schwanz')])),
        throwsStateError);
    expect(await library.partsRecord(cat.id), isNull);
    final row = await (db.select(db.figureMetadataEntries)
          ..where((t) => t.figureId.equals(cat.id.value)))
        .getSingle();
    expect(row.descriptionJson, newer);
  });

  test(
      'a record this version can\'t read reads as none; deleting the figure '
      'deletes its record', () async {
    await library.applyParts(cat.id, partsOf([part('Schwanz')]));
    await (db.update(db.figurePartAnalyses)
          ..where((t) => t.figureId.equals(cat.id.value)))
        .write(const FigurePartAnalysesCompanion(
            resultJson: Value('{"version":99}')));
    expect(await library.partsRecord(cat.id), isNull);
    await library.deleteFigure(cat.id);
    expect(await db.select(db.figurePartAnalyses).get(), isEmpty);
  });

  test(
      'a parts record of a newer version is never replaced; a broken one is '
      '(architecture review A8)', () async {
    await library.applyParts(cat.id, partsOf([part('Schwanz')]));
    const newer = '{"version":99,"parts":[]}';
    await (db.update(db.figurePartAnalyses)
          ..where((t) => t.figureId.equals(cat.id.value)))
        .write(const FigurePartAnalysesCompanion(resultJson: Value(newer)));
    final before = (await description())!;
    expect(await library.canStoreParts(cat.id), isFalse);
    await expectLater(
        library.applyParts(cat.id, partsOf([part('Ohr')])), throwsStateError);
    final row = await (db.select(db.figurePartAnalyses)
          ..where((t) => t.figureId.equals(cat.id.value)))
        .getSingle();
    expect(row.resultJson, newer, reason: 'the record is left as it is');
    expect(labels(await description()), labels(before),
        reason: 'nothing of the answer is applied');

    await (db.update(db.figurePartAnalyses)
          ..where((t) => t.figureId.equals(cat.id.value)))
        .write(const FigurePartAnalysesCompanion(resultJson: Value('{')));
    expect(await library.canStoreParts(cat.id), isTrue);
    await library.applyParts(cat.id, partsOf([part('Ohr')]));
    expect(labels(await description()), ['Ohr'],
        reason: 'a broken record is not newer: asking again replaces it');
  });

  test(
      'a review save keeps a kept figure\'s record (its undo included) and a '
      'newer version\'s, whatever changed in the cut (review E3)', () async {
    final stored = await library.applyParts(cat.id, partsOf([part('Schwanz')]));
    final drawing = cat.drawing;
    // Re-cut and renamed, with a new figure before it.
    final [_, recut] = await library.saveFigures(drawing, [
      FigureDraft(
        spritePng: Uint8List.fromList([2]),
        maskPng: Uint8List.fromList([2]),
        box: PixelBox(x: 300, y: 10, width: 50, height: 50),
        defaultRole: DefaultRole.movable,
      ),
      FigureDraft(
        id: cat.id,
        spritePng: Uint8List.fromList([3]),
        maskPng: Uint8List.fromList([3]),
        box: PixelBox(x: 25, y: 30, width: 230, height: 220),
        defaultRole: DefaultRole.actor,
        name: 'Mieze',
      ),
    ]);
    expect(recut.id, cat.id);
    final read = (await library.partsRecord(cat.id))!;
    expect(read.analysedAt, stored.analysedAt);
    expect([for (final p in read.result.parts) p.label], ['Schwanz']);
    expect(read.canUndo((await description())!), isTrue);

    const newer = '{"version":99,"parts":[],"future":true}';
    await (db.update(db.figurePartAnalyses)
          ..where((t) => t.figureId.equals(cat.id.value)))
        .write(const FigurePartAnalysesCompanion(resultJson: Value(newer)));
    await library.saveFigures(drawing, [
      FigureDraft(
        id: cat.id,
        spritePng: Uint8List.fromList([4]),
        maskPng: Uint8List.fromList([4]),
        box: PixelBox(x: 25, y: 30, width: 230, height: 220),
        defaultRole: DefaultRole.actor,
        name: 'Mieze',
      ),
    ]);
    final row = await (db.select(db.figurePartAnalyses)
          ..where((t) => t.figureId.equals(cat.id.value)))
        .getSingle();
    expect(row.resultJson, newer, reason: 'a newer record stays byte for byte');
  });

  test('the record JSON keeps everything', () {
    final parts = partsOf([
      PartFinding(label: 'Krone', extras: const {'link': 'glued'}),
      part('Arm', attachedTo: 0, link: PartLink.held),
    ]);
    final back = decodeFigureParts(encodeFigureParts(parts));
    expect(back.parts[0].extras, {'link': 'glued'});
    expect(back.parts[0].box, isNull);
    expect(back.parts[1].link, PartLink.held);
    expect(back.extras, parts.extras);
    expect(
        decodePartsBefore(encodePartsBefore(parts.parts)).parts, hasLength(2));
    expect(() => decodeFigureParts('{"version":2}'), throwsFormatException,
        reason: 'no model or language: broken');
  });
}
