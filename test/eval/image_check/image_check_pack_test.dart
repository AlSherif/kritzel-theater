// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'image_check_eval.dart';

// The image check's pack (plan image-check, T1): the app bundles exactly the model the spike
// measured. The lock's model.onnx has the spike's URL, SHA-256 and size, and the pack ships the
// licence text, the export's notices and the credits beside it.

const _lockPath = 'assets/image_check/image_check.lock.json';
const _pack = 'marqo-nsfw-384';

void main() {
  test('the lock pins the model the spike measured', () {
    final spike = jsonDecode(File(modelsJsonPath).readAsStringSync())
        as Map<String, Object?>;
    final marqo = (spike['models']! as List)
        .cast<Map<String, Object?>>()
        .singleWhere((m) => m['id'] == 'marqo-vit-tiny-384');
    final pinned = (marqo['files']! as List)
        .cast<Map<String, Object?>>()
        .singleWhere((f) => f['name'] == 'model.onnx');

    final lock =
        jsonDecode(File(_lockPath).readAsStringSync()) as Map<String, Object?>;
    expect(lock['version'], 1);
    final files = (((lock['packs']! as Map<String, Object?>)[_pack]!
            as Map<String, Object?>)['files']! as List)
        .cast<Map<String, Object?>>();
    final model = files.singleWhere((f) => f['path'] == 'model.onnx');
    expect(model['url'], pinned['url']);
    expect(model['sha256'], pinned['sha256']);
    expect(model['size'], pinned['bytes']);

    expect({for (final f in files) f['path']},
        {'model.onnx', 'LICENSE-APACHE-2.0.txt', 'MODEL_NOTICES.md'});
    final revision = RegExp(r'/resolve/([0-9a-f]{40})/')
        .firstMatch(pinned['url']! as String)!
        .group(1);
    for (final f in files) {
      expect(f['url'], contains('/resolve/$revision/'),
          reason: '${f['path']}: the same export at the same revision');
      expect(f['sha256'], matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(f['license'], startsWith('Apache-2.0'), reason: '${f['path']}');
    }
  });

  test('the pack folder holds its committed credits', () {
    final credits =
        File('assets/image_check/$_pack/credits.txt').readAsStringSync();
    expect(credits, contains('Apache License 2.0'));
    expect(credits, contains('8edc47eedf74b30fd379673bc202fe3b754b1538'));
    expect(credits, contains('used unchanged'));
    expect(credits, contains('training data is proprietary'));
  });
}
