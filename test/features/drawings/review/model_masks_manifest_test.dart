// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../eval/cut_out/recorded_model.dart';

/// The recorded model masks the cut-out eval asserts with (plan cut-out-fix, Decision 9) come from
/// exactly the model the app bundles: the manifest's files match the lock
/// (`assets/cut_out/cut_out.lock.json`). A new model needs new recordings
/// (`scripts/cut_out_sam.py --findings`).
void main() {
  test('the recorded model masks are the bundled model\'s', () {
    final lock =
        jsonDecode(File('assets/cut_out/cut_out.lock.json').readAsStringSync())
            as Map<String, dynamic>;
    final locked = {
      for (final f in ((lock['packs'] as Map<String, dynamic>)['efficientsam-s']
          as Map<String, dynamic>)['files'] as List)
        (f as Map<String, dynamic>)['path'] as String: f['sha256'] as String,
    };
    final recorded = recordedModelFiles(modelMasksDir);
    expect(
        recorded.keys,
        unorderedEquals(
            ['efficientsam_s_encoder.onnx', 'efficientsam_s_decoder.onnx']));
    for (final MapEntry(key: name, value: sha) in recorded.entries) {
      expect(sha, locked[name], reason: '$name differs from the lock');
    }
  });
}
