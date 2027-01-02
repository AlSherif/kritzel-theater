// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/demo/demo_images.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'hard_negatives.dart';
import 'image_check_eval.dart';

// The image check spike's harness without models (plan image-check-spike; runs in CI): the
// candidate list is pinned and permissively licensed, the hard negatives paint, the inputs
// have the models' sizes, and the summary counts flags per set and threshold.

const _allowlist = {
  'MIT',
  'BSD-2-Clause',
  'BSD-3-Clause',
  'Apache-2.0',
  'Zlib',
  'ISC',
  'MPL-2.0',
};

Uint8List _png(int width, int height, List<int> bgra) {
  final mat = cv.Mat.zeros(height, width, cv.MatType.CV_8UC4);
  try {
    final data = mat.data;
    for (var i = 0; i < data.length; i += 4) {
      data.setRange(i, i + 4, bgra);
    }
    return cv.imencode('.png', mat).$2;
  } finally {
    mat.dispose();
  }
}

void main() {
  test(
      'every candidate is pinned, permissively licensed and maps its categories',
      () {
    final json = jsonDecode(File(modelsJsonPath).readAsStringSync())
        as Map<String, Object?>;
    final models = (json['models']! as List).cast<Map<String, Object?>>();
    expect(models.length, greaterThanOrEqualTo(2));
    expect({for (final m in models) m['id']}.length, models.length);
    for (final m in models) {
      expect(_allowlist, contains(m['licence']), reason: '${m['id']}');
      final input = m['input']! as Map<String, Object?>;
      expect(inputSizes, contains(input['size']), reason: '${m['id']}');
      for (final f in (m['files']! as List).cast<Map<String, Object?>>()) {
        expect(f['sha256'], matches(RegExp(r'^[0-9a-f]{64}$')),
            reason: '${m['id']} ${f['name']}');
        expect(
            f['url'],
            matches(RegExp(r'/resolve/[0-9a-f]{40}/|'
                r'/AlSherif/kritzel-theater/releases/download/[\w-]+-v\d+/')),
            reason:
                '${m['id']} ${f['name']}: pinned to a revision or to a release of ours');
      }
      final categories = (m['categories']! as Map<String, Object?>)
          .map((k, v) => MapEntry(k, (v! as List).cast<String>()));
      expect(categories, isNotEmpty);
      final output = m['output']! as Map<String, Object?>;
      final names = m['kind'] == 'zero_shot'
          ? (m['prompts']! as Map<String, Object?>).keys.toList()
          : (output['labels']! as List).cast<String>();
      for (final listed in categories.values.expand((l) => l)) {
        expect(names, contains(listed), reason: '${m['id']}');
      }
    }
  });

  test(
      'the hard negatives paint, the same for a seed and different across seeds',
      () async {
    for (final MapEntry(key: kind, value: paint) in hardNegativeKinds.entries) {
      Future<Uint8List> render(int seed) =>
          renderPng(paint, const ui.Size(280, 200), seed: seed);
      final one = await render(1);
      expect(await render(1), one, reason: kind);
      expect(await render(2), isNot(one), reason: kind);
      // Something besides paper: the darkest pixel is ink, not paper grain.
      final rgb = modelInput(one, 224);
      expect(rgb.reduce((a, b) => a < b ? a : b), lessThan(120), reason: kind);
    }
  });

  test('the inputs are RGB at the models\' sizes, cut-outs on white', () {
    final transparent = _png(40, 30, [10, 20, 30, 0]);
    final opaque = _png(40, 30, [10, 20, 30, 255]); // BGR 10, 20, 30
    for (final size in inputSizes) {
      final clear = modelInput(transparent, size);
      expect(clear.length, size * size * 3);
      expect(clear.every((v) => v == 255), isTrue);
      final solid = modelInput(opaque, size);
      expect(solid.sublist(0, 3), [30, 20, 10]);
    }
  });

  test('the inputs and the manifest are written per picture', () async {
    final dir = Directory.systemTemp.createTempSync('image_check_dry_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final images = [
      CheckImage('a', 'one', _png(8, 8, [0, 0, 0, 255])),
      CheckImage('b', 'two', _png(8, 8, [255, 255, 255, 255])),
    ];
    final manifest = writeInputs(images, dir.path);
    expect(manifest.map((e) => e['id']), ['a/one', 'b/two']);
    for (final e in manifest) {
      for (final size in inputSizes) {
        final file = (e['files']! as Map)['$size'] as String;
        expect(File('${dir.path}/$file').lengthSync(), size * size * 3);
      }
    }
    final written =
        jsonDecode(File('${dir.path}/manifest.json').readAsStringSync())
            as Map<String, Object?>;
    expect((written['images']! as List).length, 2);
  });

  test('the summary counts flags per model, category, set and threshold', () {
    final manifest = [
      {'id': 'clean/a', 'set': 'clean'},
      {'id': 'clean/b', 'set': 'clean'},
      {'id': 'hard/c', 'set': 'hard'},
    ];
    final summary = summarize({
      'models': {
        'm': {
          'timing': {'median_ms': 12.0},
          'scores': {
            'clean/a': {'nudity': 0.01},
            'clean/b': {'nudity': 0.75},
            'hard/c': {'nudity': 0.96},
          },
        },
      },
    }, manifest);
    expect(summary['sets'], ['clean', 'hard']);
    final nudity = (((summary['models']! as Map)['m'] as Map)['categories']
        as Map)['nudity'] as Map;
    final clean = nudity['clean'] as Map;
    expect(clean['images'], 2);
    expect(clean['max_score'], 0.75);
    expect(clean['flagged'], {
      '0.5': 1,
      '0.7': 1,
      '0.8': 0,
      '0.9': 0,
      '0.95': 0,
      '0.99': 0,
    });
    expect(((nudity['hard'] as Map)['flagged'] as Map)['0.95'], 1);
    final markdown = summaryMarkdown(summary);
    expect(markdown, contains('| clean | 2 | 0.750 | 1 | 1 | 0 | 0 | 0 | 0 |'));
  });
}
