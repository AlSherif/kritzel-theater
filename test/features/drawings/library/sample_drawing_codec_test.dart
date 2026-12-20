// SPDX-License-Identifier: AGPL-3.0-or-later

// A sample drawing's JSON in the sample pack (plan sample-stories, Decision 3): round trip,
// strictness.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/data/analysis_codec.dart';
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
    expect(
        jsonEncode(encodeSampleDrawing(read).json), jsonEncode(encoded.json));
  });

  test('rejects what it can\'t read', () async {
    Future<void> rejects(Map<String, Object?> json) => expectLater(
        readSampleDrawing(filesWith(json), testDrawing), throwsFormatException);
    final json = encoded.json;
    await rejects({...json, 'format': 2});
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
    await rejects(cutOut({
      'box': [0, 0, 10]
    }));
  });
}
