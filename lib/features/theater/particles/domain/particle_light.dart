// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../effects/effects_model.dart';
import 'lit_recipe.dart' show PuffLook;

// The light particles take and the colours a kind has over its life (plans weather-renderers and
// effect-looks). Pure Dart.

/// What lights the weather now (plan weather-renderers, "Repository and architecture"): the
/// rig's sky ambient ([sky]), its key's colour and shining strength ([key], [keyStrength]),
/// how dark the stage is ([darkness]) and lightning's flash ([flash], 0..1). The lighting part
/// sets it each frame the rig changes; the renderers only read it.
final class ParticleLight {
  const ParticleLight({
    this.sky = 0xFFFFFFFF,
    this.key = 0xFFFFFFFF,
    this.keyStrength = 0,
    this.darkness = 0,
    this.flash = 0,
    this.arc = 90,
  });

  /// The picture as drawn: white light.
  static const ParticleLight asDrawn = ParticleLight();

  /// The light of [rig] with lightning's [flash].
  factory ParticleLight.of(LightRig rig, {double flash = 0}) => ParticleLight(
        sky: rig.sky,
        key: rig.key.colour,
        keyStrength: rig.key.shining,
        darkness: rig.darkness,
        flash: flash,
        arc: rig.key.arc,
      );

  final int sky;
  final int key;
  final double keyStrength;
  final double darkness;
  final double flash;

  /// Where the key stands (degrees along its arc: 0 left, 90 above, 180 right).
  final double arc;

  /// This light with lightning's flash [flash].
  ParticleLight withFlash(double flash) => ParticleLight(
      sky: sky,
      key: key,
      keyStrength: keyStrength,
      darkness: darkness,
      flash: flash,
      arc: arc);

  /// How much of the light is left in the darkest dark (pitch black keeps 0.07).
  double get _dim => 1 - 0.93 * ((darkness - 0.85) / 0.15).clamp(0.0, 1.0);

  /// What a lifted, unlit thing (paper, a puff) keeps of its light in the darkest dark.
  double get inTheDark => 0.45 + 0.55 * _dim;

  /// Rain's colour: the sky lifted toward white (a drop refracts the sky), dimmed in the dark,
  /// brightened by a flash.
  int get rain => _lit(_mix(sky, 0xFFEBF0FF, 0.55), 0.5 + 0.5 * _dim, 0.4);

  /// Snow's colour: the sky lifted further toward white.
  int get snow => _lit(_mix(sky, 0xFFFFFFFF, 0.75), 0.45 + 0.55 * _dim, 0.3);

  /// A sparkle's colour on a flake: the key's mixed with white, a cool white without a key.
  int get sparkle =>
      keyStrength > 0.05 ? _mix(key, 0xFFFFFFFF, 0.5) : 0xFFE1EBFF;

  /// Fog's colour: the sky lifted toward a pale grey.
  int get fog => _lit(_mix(sky, 0xFFE4E7EB, 0.6), 0.4 + 0.6 * _dim, 0.2);

  /// The colour of a puff of [colour] in this light: the sky's light on it, lifted (a cloud
  /// scatters light), dimmed in the dark; [look] says how much of its own colour it keeps.
  int puff(int colour, [PuffLook look = PuffLook.smoke]) {
    final a = _mix(sky, 0xFFFFFFFF, 0.75 - 0.5 * darkness.clamp(0.0, 1.0));
    int ch(int shift) =>
        (((colour >> shift) & 0xFF) * ((a >> shift) & 0xFF) / 255).round();
    final lit =
        _lit(0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0), inTheDark, 0.25);
    return look.keeps == 0
        ? lit
        : _mix(lit, _lit(colour, inTheDark, 0.25), look.keeps);
  }

  /// The colour of a puff's side toward the light: the key's (the moon's cool one in the dark),
  /// or the [look]'s own.
  int puffEdge(int colour, [PuffLook look = PuffLook.smoke]) => _mix(
      puff(colour, look),
      look.edge != null
          ? _lit(look.edge!, inTheDark, 0.25)
          : keyStrength > 0.05
              ? _mix(key, 0xFFFFFFFF, 0.4)
              : darkness > 0.5
                  ? 0xFFB9CCF5
                  : 0xFFFFFFFF,
      look.edgeShare);

  /// Which way the light comes from, as an angle in the picture (radians, y down).
  double get towardLight =>
      (keyStrength > 0.05 ? arc : 80.0) * math.pi / 180 + math.pi;

  int _lit(int argb, double keep, double flashShare) {
    int ch(int shift) {
      final v = ((argb >> shift) & 0xFF) * keep + 255 * flash * flashShare;
      return v.round().clamp(0, 255);
    }

    return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
  }

  /// Between [a] and [b] ([t] 0..1), opaque.
  static int mixed(int a, int b, double t) => _mix(a, b, t);

  static int _mix(int a, int b, double t) {
    int ch(int shift) {
      final x = (a >> shift) & 0xFF, y = (b >> shift) & 0xFF;
      return (x + (y - x) * t).round().clamp(0, 255);
    }

    return 0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0);
  }

  @override
  bool operator ==(Object other) =>
      other is ParticleLight &&
      other.sky == sky &&
      other.key == key &&
      other.keyStrength == keyStrength &&
      other.darkness == darkness &&
      other.flash == flash &&
      other.arc == arc;

  @override
  int get hashCode => Object.hash(sky, key, keyStrength, darkness, flash, arc);
}

/// [colour] as a light's halo by day: deeper and warmer, so a pale light shows on pale paper.
int dayHalo(int colour) {
  int ch(int shift) {
    final v = (colour >> shift) & 0xFF;
    return v * v ~/ 255;
  }

  return ParticleLight._mix(
      0xFF000000 | ch(16) << 16 | ch(8) << 8 | ch(0), 0xFFF08A1E, 0.45);
}

/// [colour] deep enough to show on light paper, in its own tone: a warm one as [dayHalo], a cool
/// one toward blue.
int dayTone(int colour) => (colour & 0xFF) <= ((colour >> 16) & 0xFF)
    ? dayHalo(colour)
    : ParticleLight._mix(colour, 0xFF2F7FD6, 0.6);

/// The colour of a spark [age] (0..1 of its life): white hot, then yellow, orange, red.
int sparkColourAt(double age) {
  final k = age.clamp(0.0, 1.0);
  int mix(int a, int b, double t) =>
      ParticleLight._mix(a, b, t.clamp(0.0, 1.0));
  if (k < 0.15) return 0xFFFFFAEB;
  if (k < 0.45) return mix(0xFFFFEC96, 0xFFFFAA3C, (k - 0.15) / 0.3);
  return mix(0xFFFFAA3C, 0xFFD73C1E, (k - 0.45) / 0.55);
}

/// A spark by day, on light paper (owner, 2027-01-02: "too orange by day"): its thin darker rim,
/// its body at [age] (bright yellow to gold, a touch of orange only as it dies) and its hot core.
const int sparkCasing = 0xFFD29A00, daySparkCore = 0xFFFFFDEE;
int daySparkColourAt(double age) {
  final k = age.clamp(0.0, 1.0);
  return k < 0.8
      ? ParticleLight._mix(0xFFFFE838, 0xFFFFD034, k / 0.8)
      : ParticleLight._mix(0xFFFFD034, 0xFFFF9F2E, (k - 0.8) / 0.2);
}

/// How much of a spark's rim is left at [age]: it holds longer than the core.
double sparkCasingAt(double age) => 1 - math.pow(age.clamp(0.0, 1.0), 4) * 1.0;

/// The colour of a flame tongue [age] (0..1 of its life): yellow, orange, red; the inner ones
/// ([core]) from nearly white to orange.
int flameColourAt(double age, {bool core = false}) {
  final k = age.clamp(0.0, 1.0);
  int mix(int a, int b, double from, double to) =>
      ParticleLight.mixed(a, b, ((k - from) / (to - from)).clamp(0.0, 1.0));
  if (core) {
    return k < 0.45
        ? mix(0xFFFFF7C9, 0xFFFFD84A, 0, 0.45)
        : mix(0xFFFFD84A, 0xFFFF9A2E, 0.45, 1);
  }
  return k < 0.4
      ? mix(0xFFFFB733, 0xFFFF7E1E, 0, 0.4)
      : mix(0xFFFF7E1E, 0xFFD42A12, 0.4, 0.9);
}
