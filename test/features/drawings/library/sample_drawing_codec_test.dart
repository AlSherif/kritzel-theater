// SPDX-License-Identifier: AGPL-3.0-or-later

// A sample drawing's JSON in the sample pack (plan sample-stories, Decision 3): round trip,
// strictness.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/analysis_codec.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart'
    show measuredVersion;
import 'package:kritzel_theater/features/drawings/library/data/parts_record_codec.dart'
    show encodeFigureParts;
import 'package:kritzel_theater/features/drawings/library/data/sample_drawing_codec.dart';

import '../../../fixtures/samples/test_pack.dart';

void main() {
  final sample = testSampleDrawing();
  final encoded = encodeSampleDrawing(sample);

  Future<Uint8List> Function(String) filesWith(Map<String, Object?> json) =>
      (path) async => path == '$testDrawing.json'
          ? Uint8List.fromList(utf8.encode(jsonEncode(json)))
          : encoded.files[path] ?? (throw StateError('missing $path'));

  test('round trip', () async {
    expect(encoded.files.keys, {
      '$testDrawing.jpg',
      '$testFox.png',
      '$testFox.mask.png',
      '$testSun.png',
      '$testSun.mask.png',
      '$testPlate.jpg',
    });
    final read = await readSampleDrawing(filesWith(encoded.json), testDrawing);
    expect(read.id, sample.id);
    expect(read.jpeg, sample.jpeg);
    expect(read.analysedAt, sample.analysedAt);
    expect(encodeAnalysis(read.analysis!), encodeAnalysis(sample.analysis!));
    expect([for (final c in read.cutOuts) (c.id, c.finding, c.draft.box)],
        [for (final c in sample.cutOuts) (c.id, c.finding, c.draft.box)]);
    final fox = read.cutOuts.first.draft;
    expect((fox.defaultRole, fox.foundByAi, fox.orientation),
        (DefaultRole.movable, true, FigureOrientation.sideRight));
    expect(read.plates.single.removed, {const FigureId(testFox)});
    // The measured looks, in the metadata tables' stored form.
    expect(read.measured, testDrawingLook);
    expect(fox.measured, testFoxLook);
    expect(read.cutOuts.last.draft.measured, isNull);
    expect(read.plates.single.measured, testPlateLook);
    expect((encoded.json['measured']! as Map)['version'], measuredVersion);
    // The fox's parts answer, as the parts record stores it; the sun was never asked.
    final parts = read.cutOuts.first.parts!;
    expect(parts.analysedAt, testFoxPartsAt);
    expect(encodeFigureParts(parts.result), encodeFigureParts(testFoxParts));
    expect(read.cutOuts.last.parts, isNull);
    expect(
        jsonEncode(encodeSampleDrawing(read).json), jsonEncode(encoded.json));
  });

  test('rejects what it can\'t read', () async {
    Future<void> rejects(Map<String, Object?> json) => expectLater(
        readSampleDrawing(filesWith(json), testDrawing), throwsFormatException);
    final json = encoded.json;
    await rejects({...json, 'format': 1});
    await rejects({...json, 'format': 3});
    await rejects({...json}..remove('measured'));
    await rejects({
      ...json,
      'measured': {...json['measured']! as Map<String, Object?>, 'extra': 1}
    });
    await rejects({
      ...json,
      'measured': {'version': measuredVersion, 'look': <String, Object?>{}}
    });
    await rejects({...json, 'id': 'other'});
    await rejects({...json, 'extra': 1});
    await rejects({...json}..remove('plates'));
    Map<String, Object?> cutOut(Map<String, Object?> change) => {
          ...json,
          'cutOuts': [
            {
              ...(json['cutOuts']! as List).first as Map<String, Object?>,
              ...change
            }
          ],
        };
    await rejects(cutOut({'defaultRole': 'hero'}));
    await rejects(cutOut({'view': 'side', 'headingDeg': 90}));
    await rejects(cutOut({'familyEdited': 'colour'}));
    await rejects(cutOut({'finding': 7}));
    await rejects(cutOut({'measured': 'bright'}));
    final parts = ((json['cutOuts']! as List).first as Map)['parts']! as Map;
    await rejects(cutOut({
      'parts': {...parts, 'analysedAt': 'yesterday'}
    }));
    await rejects(cutOut({
      'parts': {
        ...parts,
        'result': {...parts['result']! as Map, 'extra': 1}
      }
    }));
    await rejects(cutOut({
      'box': [0, 0, 10]
    }));
  });

  test('a measured look of other rules reads as none (measured again)',
      () async {
    final json = encoded.json;
    Map<String, Object?> older(Object? measured) =>
        {...measured! as Map<String, Object?>, 'version': measuredVersion - 1};
    final read = await readSampleDrawing(
        filesWith({
          ...json,
          'measured': older(json['measured']),
          'plates': [
            for (final p in json['plates']! as List)
              {
                ...p as Map<String, Object?>,
                'measured': older(p['measured']),
              },
          ],
        }),
        testDrawing);
    expect(read.measured, isNull);
    expect(read.plates.single.measured, isNull);
    expect(read.cutOuts.first.draft.measured, testFoxLook);
  });
}
