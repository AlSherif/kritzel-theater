// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/kelvin.dart';

/// The colour of a light by its temperature (plan light-rig, T1): the lights round's table
/// (2026-12-25, its mock-up's black-body fit mixed 25 % toward white), within 4 per channel.
void main() {
  const table = {
    1900: 0xFFFFA340,
    2300: 0xFFFFB165,
    2400: 0xFFFFB46D,
    2700: 0xFFFFBD81,
    3400: 0xFFFFCEA5,
    4000: 0xFFFFDABC,
    4100: 0xFFFFDCC0,
    4800: 0xFFFFE8D5,
    5600: 0xFFFFF3E9,
    6500: 0xFFFFFEFB,
    8000: 0xFFE6ECFF,
  };

  test('the table of the lights round, within 4 per channel', () {
    for (final MapEntry(key: k, value: want) in table.entries) {
      final got = kelvinColour(k.toDouble());
      expect(got >> 24, 0xFF, reason: '$k K is opaque');
      for (final shift in [16, 8, 0]) {
        expect(((got >> shift) & 0xFF) - ((want >> shift) & 0xFF),
            inInclusiveRange(-4, 4),
            reason: '$k K, channel ${shift ~/ 8}');
      }
    }
  });

  test('warmer is redder, the white mix and the range hold', () {
    int blue(int c) => c & 0xFF;
    expect(blue(kelvinColour(2300)), lessThan(blue(kelvinColour(5600))));
    expect(kelvinColour(3000, toWhite: 1), 0xFFFFFFFF);
    expect(kelvinColour(3000, toWhite: 0), isNot(kelvinColour(3000)));
    expect(kelvinColour(100), kelvinColour(1000));
    expect(kelvinColour(90000), kelvinColour(40000));
  });
}
