// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../effects/effects.dart';
import '../domain/light_bow.dart';

/// The rainbow's colour ramps ([ramp]: `bowRamp` per variant, level and moon, each built once and
/// kept), which `LightBow` draws along its arc.
final class BowRamps {
  final Map<String, ui.Image> _ramps = {};

  /// How much brighter than the bow at strength 1 its ramp image is stored: `LightBow` scales it
  /// down by its vertex colours, which leaves room for the bloom (up to 2×) and the night's
  /// 1.5× without a second ramp.
  static const double rampHeadroom = 2;

  /// The rainbow's colour ramp of [look] at [level] (under a [moon]; with its second bow when
  /// [second]): 256 × 2 pixels, premultiplied, [rampHeadroom] times as strong; built once and
  /// kept.
  ui.Image ramp(BowLook look, StageDetail level,
      {bool moon = false, bool second = true}) {
    final key = '${_lookKey(look)}|${level.name}|$moon|$second';
    return _ramps[key] ??=
        _rampImage(bowRamp(look, level, moon: moon, second: second));
  }

  /// How many rainbow ramps are built and kept (tests: what [warm] built).
  int get rampCount => _ramps.length;

  /// Builds the ramps [looks] can need at every level, so a bow's first use builds nothing.
  void warm(Iterable<BowLook> looks) {
    for (final look in looks) {
      for (final level in StageDetail.values) {
        for (final moon in [false, true]) {
          for (final second in [false, true]) {
            ramp(look, level, moon: moon, second: second);
          }
        }
      }
    }
  }

  static String _lookKey(BowLook l) => [
        l.strength, l.secondary, l.secondaryLean, l.band, l.lift, l.width, //
        l.soft, l.pale,
      ].join(',');

  static ui.Image _rampImage(Float32List texels) {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint()..blendMode = ui.BlendMode.src;
    final n = texels.length ~/ 4;
    for (var i = 0; i < n; i++) {
      final a = (texels[i * 4 + 3] * rampHeadroom).clamp(0.0, 1.0);
      // Premultiplied texels back to a colour with alpha (src keeps it exactly).
      double un(double v) =>
          a <= 1e-6 ? 0 : (v * rampHeadroom / a).clamp(0.0, 1.0);
      paint.color = ui.Color.from(
          alpha: a,
          red: un(texels[i * 4]),
          green: un(texels[i * 4 + 1]),
          blue: un(texels[i * 4 + 2]));
      canvas.drawRect(ui.Rect.fromLTWH(i.toDouble(), 0, 1, 2), paint);
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(n, 2);
    } finally {
      picture.dispose();
    }
  }

  /// Frees the ramps.
  void dispose() {
    for (final r in _ramps.values) {
      r.dispose();
    }
    _ramps.clear();
  }
}
