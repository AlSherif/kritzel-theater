// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../integration_test/fixtures/photo_scan_answers.dart';
import '../../../integration_test/fixtures/test_photos.dart';
import '../../support/test_photos.dart';

/// The device copy of the default model's recorded scan answers matches the recordings in
/// `test/fixtures/drawings/photos/scan-answers/` for the six device photos (plan
/// replace-real-drawings).
void main() {
  test(
      'integration_test/fixtures/photo_scan_answers.dart matches the recordings',
      () {
    final names = testPhotos.keys.toList();
    expect(names, everyElement(isIn([for (final t in loadTruth()) t.name])));
    expect(photoScanAnswers.keys, unorderedEquals(names));
    for (final name in names) {
      final json =
          jsonDecode(File('$scanAnswersDir/$name.json').readAsStringSync())
              as Map<String, dynamic>;
      final copy = photoScanAnswers[name]!;
      expect(copy.model, json['answeredBy'] ?? json['model'], reason: name);
      expect(jsonDecode(copy.raw), json['raw'], reason: name);
    }
  }, skip: onCommittedPhotos ? false : 'checks the committed set only');
}
