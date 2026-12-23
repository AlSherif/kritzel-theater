// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/filter_orientation.dart';

/// The filter's orientation (plan editor-scene-looks): measured once on a device (the Android
/// emulator's and the iOS simulators' check is `integration_test/sample_stories_test.dart`);
/// where shader filters are missing, as in the widget tests, nothing is flipped and the
/// filters count as not working.
void main() {
  test('without shader filters nothing is flipped, measured once', () async {
    final first = measureFilterFlip();
    expect(identical(first, measureFilterFlip()), isTrue);
    expect(await first, (coordinates: 0.0, input: 0.0));
    expect(filterFlip, (coordinates: 0.0, input: 0.0));
    expect(gradeFilterWorks, isFalse);
    expect(transitionFilterWorks, isFalse);
  });
}
