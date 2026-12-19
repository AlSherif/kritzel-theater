// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../integration_test/fixtures/real_scan_answers.dart';
import '../../support/real_photos.dart';

/// The device copy of the default model's recorded scan answers matches the recordings in
/// `docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal/` (plan cut-out-fix).
void main() {
  test(
      'integration_test/fixtures/real_scan_answers.dart matches the recordings',
      () {
    final names = [for (final t in loadTruth()) t.name];
    expect(realScanAnswers.keys, unorderedEquals(names));
    for (final name in names) {
      final json = jsonDecode(File(
              'docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal/$name.json')
          .readAsStringSync()) as Map<String, dynamic>;
      final copy = realScanAnswers[name]!;
      expect(copy.model, json['answeredBy'] ?? json['model'], reason: name);
      expect(jsonDecode(copy.raw), json['raw'], reason: name);
    }
  });
}
