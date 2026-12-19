// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart'
    show NormRect;

import 'hints.dart';

/// The scan hints variant (plan cut-out-quality-spike) offline: request and parser.
void main() {
  test('the hints request is the scan request plus head and lowest points', () {
    final request = hintsRequest(Uint8List(4), 'de');
    final base = scanRequest(Uint8List(4), 'de');
    expect(request.instructions, contains(hintInstructions));
    expect(request.instructions.replaceFirst('$hintInstructions\n', ''),
        base.instructions);
    final figure = (((request.jsonSchema['properties'] as Map)['figures']
        as Map)['items'] as Map);
    expect((figure['properties'] as Map).keys,
        containsAll(['box', 'head', 'lowest']));
    expect(figure['required'], containsAll(['head', 'lowest']));
    checkPortableSchema(request.jsonSchema); // throws if not portable
    // The app's schema is untouched.
    expect(
        ((((scanSchema['properties'] as Map)['figures'] as Map)['items']
                as Map)['properties'] as Map)
            .containsKey('head'),
        isFalse);
  });

  test('parseHints keeps figures with two points in 0..1', () {
    final hints = parseHints({
      'figures': [
        {
          'head': [0.5, 0.2],
          'lowest': [0.5, 0.9]
        },
        {
          'head': [0.5],
          'lowest': [0.5, 0.9]
        },
        {
          'head': [1.5, 0.2],
          'lowest': [0.5, 0.9]
        },
        {
          'box': [0.1, 0.1, 0.2, 0.2]
        },
      ],
    });
    expect(hints.keys, [0]);
    expect(hints[0]!.head, (x: 0.5, y: 0.2));
    final grown = hints[0]!.boxWith(NormRect.sanitized(0.4, 0.3, 0.6, 0.8)!);
    expect((grown.y0, grown.y1), (0.2, 0.9));
  });
}
