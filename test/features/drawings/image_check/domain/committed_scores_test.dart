// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/image_check/image_check.dart';

// The shipped model's recorded scores of every committed (made-up) picture (plan image-check,
// T2): written by test/eval/image_check/image_check_eval_test.dart with the pack's own file.
// The host can't run the model (flutter_onnxruntime is a plugin); the device test runs it.

const _scoresPath = 'test/fixtures/drawings/image_check/committed_scores.json';
const _photosDir = 'test/fixtures/drawings/photos';

/// A scorer that replays recorded scores, one per picture (the picture's bytes are its index).
final class _Recorded implements PictureScorer {
  _Recorded(this._scores);

  final List<double> _scores;

  @override
  Future<bool> available() async => true;

  @override
  Future<List<double?>> scores(List<Uint8List> pictures,
          {bool Function()? cancelled,
          void Function(int done)? onProgress}) async =>
      [for (final p in pictures) _scores[ByteData.sublistView(p).getUint32(0)]];
}

void main() {
  final json =
      jsonDecode(File(_scoresPath).readAsStringSync()) as Map<String, Object?>;
  final scores = (json['scores']! as Map<String, Object?>)
      .map((id, s) => MapEntry(id, (s! as num).toDouble()));

  test('the recorded scores are of the shipped model', () {
    expect(json['model'], 'marqo-vit-tiny-384');
    expect(scores.length, greaterThanOrEqualTo(170));
  });

  test('no committed picture is flagged at 0.8', () async {
    final ids = scores.keys.toList();
    final values = [for (final id in ids) scores[id]!];
    final outcome = await CheckPictures([ScoreChecker(_Recorded(values))])([
      for (final (i, id) in ids.indexed)
        PictureToCheck(id, Uint8List(4)..buffer.asByteData().setUint32(0, i)),
    ]);
    expect(outcome, isA<PicturesClear>(),
        reason: outcome is PicturesFlagged ? '${outcome.ids}' : null);
  });

  test('every made-up photo has a recorded score (a new photo needs a new run)',
      () {
    final photos = Directory(_photosDir)
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((name) => name.endsWith('.jpg') && name != 'contact-sheet.jpg')
        .map((name) => name.substring(0, name.length - 4));
    expect(photos, isNotEmpty);
    for (final photo in photos) {
      expect(scores, contains('made-up-photos/$photo'),
          reason:
              'run test/eval/image_check/image_check_eval_test.dart and copy '
              'its committed_scores.json to $_scoresPath');
      expect(scores, contains('made-up-sheets/$photo'));
    }
  });
}
