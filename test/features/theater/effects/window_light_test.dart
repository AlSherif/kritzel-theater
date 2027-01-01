// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart';
import 'package:kritzel_theater/features/theater/effects/domain/stage_look.dart';
import 'package:kritzel_theater/features/theater/effects/domain/window_light.dart';

/// The drawn windows' light by the time of day (owner, 2026-12-31).
void main() {
  const noon = TimeLook(
      order: 0.25, key: KeyLight(colour: 0xFFFFFFFF, strength: 0.3, arc: 90));
  const blueHour = TimeLook(order: 0.66, key: KeyLight(arc: 184));
  const dusk = TimeLook(order: 0.74, key: KeyLight(arc: 190));
  const night = TimeLook(order: 0.86, isNight: true, key: KeyLight(arc: 200));
  const darkRoom = TimeLook(isNight: true, hasSky: false);

  group('by itself', () {
    test(
        'a house: nothing by day, a mild warm glow and a little light under a '
        'dark sky, dimmer before the night', () {
      expect(windowLook(noon, indoors: false), darkWindow);
      expect(windowLook(TimeLook.neutral, indoors: false), darkWindow);
      final atNight = windowLook(night, indoors: false);
      expect(atNight.glow, 1);
      expect(atNight.cold, isFalse);
      expect(atNight.spill, greaterThan(0));
      for (final time in [blueHour, dusk]) {
        final look = windowLook(time, indoors: false);
        expect(look.glow, inExclusiveRange(0, atNight.glow));
        expect(look.spill, inExclusiveRange(0, atNight.spill));
      }
      // The scan's "needn't glow" doesn't keep a window dark at night.
      expect(windowLook(night, indoors: false, optional: true), atNight);
    });

    test(
        'a room: the daylight by day (no glow), a faint cold glow from outside '
        'at night, a little more under a moon', () {
      expect(windowLook(noon, indoors: true), darkWindow);
      final dark = windowLook(night, indoors: true);
      expect(dark.cold, isTrue);
      expect(dark.glow, inExclusiveRange(0, 1));
      expect(dark.spill, 0);
      expect(dark.patch, isNull);
      expect(windowLook(night, indoors: true, moon: true).glow,
          greaterThan(dark.glow));
    });

    test('a time without a sky keeps its glow, but not for an optional window',
        () {
      expect(windowLook(darkRoom, indoors: true).glow, 1);
      expect(windowLook(darkRoom, indoors: true, optional: true), darkWindow);
    });
  });

  group('asked for', () {
    test('the strength picks the shine', () {
      expect(askedWindowLight(strength: 0.3).shine, WindowShine.faint);
      expect(askedWindowLight().shine, WindowShine.mild);
      expect(askedWindowLight(strength: 0.9).shine, WindowShine.bright);
      expect(askedWindowLight(shaft: true, colour: 0xFF112233),
          const WindowLight(shaft: true, colour: 0xFF112233));
    });

    test(
        'at any time of day, stronger from faint to bright; a room gets a patch',
        () {
      WindowLook of(WindowShine shine, {bool indoors = false}) =>
          windowLook(noon,
              indoors: indoors,
              optional: true,
              asked: WindowLight(shine: shine));
      expect(of(WindowShine.faint).glow, lessThan(of(WindowShine.mild).glow));
      expect(of(WindowShine.mild).glow, lessThan(of(WindowShine.bright).glow));
      expect(of(WindowShine.bright).spill,
          greaterThan(of(WindowShine.mild).spill));
      expect(of(WindowShine.mild).patch, isNull);
      final room = of(WindowShine.bright, indoors: true);
      expect(
          room.patch, greaterThan(of(WindowShine.faint, indoors: true).patch!));
      expect(room.spill, 0);
      expect(room.cold, isFalse);
    });
  });

  group('the glow', () {
    const nightLook = StageLook(night: true, timeLook: night);
    test('none for a dark window', () {
      expect(windowGlow(nightLook, darkWindow), isNull);
    });

    test('warm from inside, scaled by the window; cold from outside', () {
      final mild = windowGlow(nightLook, windowLook(night, indoors: false))!;
      final faint = windowGlow(
          nightLook, (glow: 0.5, cold: false, spill: 0, patch: null))!;
      expect(faint.strength, closeTo(mild.strength / 2, 0.01));
      expect(faint.colour, mild.colour);
      final cold = windowGlow(nightLook, windowLook(night, indoors: true))!;
      expect(cold.colour, coldWindowColour);
      expect(
          windowGlow(nightLook, windowLook(night, indoors: true),
                  coldColour: 0xFFC9D9FF)!
              .colour,
          0xFFC9D9FF);
      // An asked colour wins.
      expect(
          windowGlow(nightLook, windowLook(night, indoors: true),
                  colour: 0xFFFF0000)!
              .colour,
          0xFFFF0000);
    });

    test('dusk glows though it is no night', () {
      const duskLook = StageLook(timeLook: dusk);
      expect(windowGlow(duskLook, windowLook(dusk, indoors: false))!.strength,
          greaterThan(0.1));
    });
  });

  test(
      'a shaft of daylight leans toward a pale gold, so it shows on white paper '
      '(owner, 2026-12-31)', () {
    final white = daylightShaftOf(0xFFFFFFFF);
    expect(white >> 24, 0xFF);
    // Red stays full; green and blue go down, blue the most: warm, not white.
    expect((white >> 16) & 0xFF, 0xFF);
    expect((white >> 8) & 0xFF, lessThan(0xFF));
    expect(white & 0xFF, lessThan((white >> 8) & 0xFF));
    // Seven tenths of the way: still paler than the gold itself.
    expect(white & 0xFF, greaterThan(daylightShaftColour & 0xFF));
    expect(daylightShaftOf(daylightShaftColour), daylightShaftColour);
  });
}
