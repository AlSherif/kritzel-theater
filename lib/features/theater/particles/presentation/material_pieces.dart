// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../domain/particle_light.dart';
import 'weather_atlas.dart';

// How one drop, bubble or clump of snow is drawn (plan effect-forms): `LitParticles` moves the
// pieces and hands each one here. Nothing relies on white by day, when the paper is light.

/// Draws [sprite] centred on its anchor at (x, y), turned by [angle], [scale] times its cell.
typedef PutPiece = void Function(WeatherSprite sprite, double x, double y,
    double angle, double scale, int colour, double alpha);

/// The colours of water, of snow's shade and of a bubble's rim (from one to the other).
const int waterColour = 0xFF4F9FC8,
    snowShade = 0xFF7FABE4,
    bubbleRim = 0xFF6FA3D6,
    bubbleRimTurned = 0xFFB58AD0;

/// How long a bubble pops and a drop's ring spreads (seconds).
const double popSeconds = 0.14, ringSeconds = 0.5;

/// How many of its widths a drop's ring spreads to.
const double ringWidth = 4.6;

/// [own] in the scene's [light]: lit as a puff is, lifted toward the cool light of the drops in
/// the dark, so it shows there.
int _wet(ParticleLight light, int own) => ParticleLight.mixed(
    light.puff(own), light.rain, 0.55 * light.darkness.clamp(0.0, 1.0));

/// A drop [size] wide flying along ([vx], [vy]): a body of its [own] colour and a light spot.
void putDrop(PutPiece put, ParticleLight light,
    {int own = waterColour,
    required double x,
    required double y,
    required double vx,
    required double vy,
    required double size,
    required double alpha}) {
  final cell = WeatherAtlas.rects[WeatherSprite.drop]!;
  final speed = math.sqrt(vx * vx + vy * vy);
  // Its tip points back along its way; a slow one hangs upright.
  final angle = speed < 30 ? 0.0 : math.atan2(vy, vx) - math.pi / 2;
  final scale = size / 13;
  put(WeatherSprite.drop, x, y, angle, scale, _wet(light, own), alpha);
  put(WeatherSprite.sharpDisc, x - size * 0.13, y - size * 0.13, 0,
      size * 0.34 / 32 * (cell.height / 32), light.snow, alpha * 0.9);
}

/// The ring a drop leaves on the ground, [width] wide at its end, at [k] (0..1) of its time.
void putRing(PutPiece put, ParticleLight light,
    {int own = waterColour,
    required double x,
    required double y,
    required double width,
    required double k,
    required double alpha}) {
  final frame = (k * 4).floor().clamp(0, 3);
  // The frames grow by steps: between them the scale goes on.
  final within = k * 4 - frame;
  final grown = (frame + 1) / 4, next = math.min(1.0, (frame + 2) / 4);
  final at = 0.12 + 0.36 * grown, to = 0.12 + 0.36 * next;
  put(
      WeatherSprite.values[WeatherSprite.splash0.index + frame],
      x,
      y,
      0,
      width / 46 * (at + (to - at) * within) / at,
      _wet(light, own),
      alpha * (1 - k * k));
}

/// The rim of bubble [i] without a tint: a mix of blue and violet.
int rimOf(int i) =>
    ParticleLight.mixed(bubbleRim, bubbleRimTurned, (i * 7 % 10) / 9);

/// A bubble [size] wide at [age] of [life] (seconds), its rim in its [own] colour; [pops] when the detail level shows its end.
void putBubble(PutPiece put, ParticleLight light,
    {required double x,
    required double y,
    required double size,
    required double age,
    required double life,
    required int own,
    required double angle,
    required bool pops,
    required double alpha}) {
  final rim = _wet(light, own);
  final left = life - age;
  if (left < popSeconds) {
    if (!pops) return;
    final first = left > popSeconds / 2;
    put(first ? WeatherSprite.pop0 : WeatherSprite.pop1, x, y, angle,
        size / (first ? 25 : 21), rim, alpha);
    return;
  }
  // It swells out of nothing.
  final grown = (age / 0.18).clamp(0.3, 1.0);
  put(WeatherSprite.bubble, x, y, angle, size * grown / 43, rim, alpha);
}

/// A flake or clump of snow [size] wide turned by [angle]: white, with a thin cool shade on its
/// lower side, which alone shows it on light paper; in the dark it needs none. A tinted one has a
/// light top over its [own] colour.
void putClump(PutPiece put, ParticleLight light,
    {int own = snowShade,
    required double x,
    required double y,
    required double size,
    required double angle,
    required double alpha}) {
  final plain = own == snowShade;
  final white =
      ParticleLight.mixed(light.snow, 0xFFFFFFFF, 0.65 * light.inTheDark);
  final edge = (size * 0.09).clamp(1.3, 2.2);
  final shade = ParticleLight.mixed(
      _wet(light, own), white, 0.7 * light.darkness.clamp(0.0, 1.0));
  put(WeatherSprite.clump, x + edge * 0.35, y + edge * 0.6, angle,
      (size + edge * 2) / 26, shade, alpha);
  put(WeatherSprite.clump, x, y, angle, size * (plain ? 1 : 0.8) / 26,
      plain ? white : ParticleLight.mixed(shade, white, 0.5), alpha);
}

/// A tiny cold glint [size] wide: white light in the dark, by day an ice-blue star with a white
/// heart, since white light can't show on paper.
void putGlint(PutPiece put, ParticleLight light,
    {required double x,
    required double y,
    required double size,
    required double alpha}) {
  final day = light.darkness < 0.35;
  put(WeatherSprite.glint, x, y, 0, size * (day ? 2.2 : 3) / 64,
      day ? 0xFF4FA3EE : 0xFFE1F0FF, alpha);
  put(WeatherSprite.glint, x, y, 0, size * 1.3 / 64, 0xFFFFFFFF, alpha);
}
