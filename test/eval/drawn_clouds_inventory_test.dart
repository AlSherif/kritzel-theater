// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/sample_stories/sample_recipe.dart' show photoRecipes;
import 'drawn_clouds_inventory.dart';

/// How often the AI scan names a drawn cloud (plan drawn-clouds, Decision 5). Every
/// `flutter test` counts the committed made-up set and the sample pack; the full run also reads
/// the real set's expected answers and the scan answers kept on this machine (skipped when
/// absent) and writes counts only to `build/cloud_inventory/`:
///
/// ```sh
/// KRITZEL_CLOUD_INVENTORY=../kritzel-theater/samples \
///   flutter test test/eval/drawn_clouds_inventory_test.dart
/// ```
void main() {
  final samplePhotos = {for (final p in photoRecipes) p.photo: p.id};

  test('counts drawings, clouds and matches', () {
    final expected = {
      'a': [
        [0.1, 0.1, 0.3, 0.2],
        [0.6, 0.1, 0.8, 0.2],
      ],
      'b': [
        [0.1, 0.1, 0.3, 0.2],
      ],
      'c': <List<double>>[],
    };
    final counts = countClouds(expected, {
      'a': [
        [0.12, 0.1, 0.31, 0.21],
        [0.4, 0.5, 0.5, 0.6],
      ],
      'b': [],
      'c': [
        [0.1, 0.1, 0.2, 0.2],
      ],
    });
    expect(counts.drawings, 2);
    expect(counts.named, 1);
    expect(counts.clouds, 3);
    expect(counts.matched, 1);
    expect(counts.extra, 2);
    expect(namedShare(counts), 0.5);
  });

  test('an answer cloud is a figure whose kind words name one', () {
    expect(
        answerClouds([
          {
            'box': [0.1, 0.1, 0.2, 0.2],
            'tags': {
              'kind': ['nature', 'cloud']
            }
          },
          {
            'box': [0.3, 0.3, 0.4, 0.4],
            'tags': {
              'kind': ['bird', 'seagull']
            }
          },
          {
            'box': [0.5, 0.5, 0.6, 0.6],
            'tags': {
              'kind': ['storm cloud']
            }
          },
        ]),
        [
          [0.1, 0.1, 0.2, 0.2],
          [0.5, 0.5, 0.6, 0.6],
        ]);
  });

  test('counts the sets', () {
    final real = Platform.environment['KRITZEL_CLOUD_INVENTORY'];
    final sets = writeCloudInventory(
      madeUpDir: 'test/fixtures/drawings/photos',
      samplesDir: 'assets/samples',
      samplePhotos: samplePhotos,
      realSetDir: real == null ? null : '$real/real-set',
      recordsDir: real == null ? null : '$real/eval-records/ai-scan',
      outDir: 'build/cloud_inventory',
    );
    for (final MapEntry(:key, :value) in sets.entries) {
      // ignore: avoid_print
      print('$key: $value');
    }
    // The committed made-up set: eight drawings with a drawn cloud, each named by its answer.
    final madeUp = sets['made-up set (committed answers)']!;
    expect(madeUp.drawings, 8);
    expect(namedShare(madeUp), greaterThanOrEqualTo(0.8));
    // The sample pack's boats and street drawings have one each.
    expect(sets['sample pack']!.drawings, 2);
    expect(sets['sample pack']!.named, 2);
  });
}
