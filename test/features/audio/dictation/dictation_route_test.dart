// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/dictation/domain/dictation.dart';

void main() {
  group('dictationRoute (ADR-0024)', () {
    const cases = {
      (DictationAvailability.onDevice, false): DictationRoute.onDevice,
      // Allowed or not: the on-device recognizer is preferred.
      (DictationAvailability.onDevice, true): DictationRoute.onDevice,
      (DictationAvailability.deviceService, false): DictationRoute.explain,
      (DictationAvailability.deviceService, true): DictationRoute.deviceService,
      (DictationAvailability.none, false): DictationRoute.none,
      (DictationAvailability.none, true): DictationRoute.none,
    };

    test('covers every combination', () {
      expect(cases, hasLength(DictationAvailability.values.length * 2));
    });

    for (final MapEntry(key: (availability, allowed), value: route)
        in cases.entries) {
      test('$availability, allowed: $allowed → $route', () {
        expect(
            dictationRoute(availability, allowDeviceService: allowed), route);
      });
    }

    test('never uses the device service unless a parent allowed it', () {
      for (final availability in DictationAvailability.values) {
        expect(dictationRoute(availability, allowDeviceService: false),
            isNot(DictationRoute.deviceService));
      }
    });
  });

  test('NoDictation can never listen', () async {
    const dictation = NoDictation();
    expect(await dictation.availability('de-DE'), DictationAvailability.none);
    await expectLater(
        dictation.listen('de-DE'), emitsError(isA<DictationFailure>()));
  });
}
