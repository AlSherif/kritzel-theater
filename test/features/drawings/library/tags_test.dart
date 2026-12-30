// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

void main() {
  group('items', () {
    test('items normalize their tags', () {
      final figure = Figure(
        id: const FigureId('f'),
        drawing: const DrawingId('d'),
        defaultRole: DefaultRole.actor,
        box: PixelBox(x: 0, y: 0, width: 1, height: 1),
        createdAt: DateTime.utc(2026),
        tags: [' b ', 'A', 'a'],
      );
      expect(figure.tags, ['A', 'b']);
      expect(figure.withChanges(name: 'Fox').tags, ['A', 'b']);
      expect(figure.withChanges(tags: ['c']).tags, ['c']);
      expect(() => figure.tags.add('x'), throwsUnsupportedError);
    });
  });
}
