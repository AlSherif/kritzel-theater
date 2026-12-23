// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/filter_orientation.dart';

/// The filter input's orientation (plan editor-scene-looks): measured once on a device (the
/// Android emulator's check is `integration_test/sample_stories_test.dart`); where shader
/// filters are missing, as in the widget tests, nothing is flipped.
void main() {
  test('without shader filters nothing is flipped, measured once', () async {
    final first = filterInputFlipped();
    expect(identical(first, filterInputFlipped()), isTrue);
    expect(await first, isFalse);
    expect(filterFlipY, 0);
  });
}
