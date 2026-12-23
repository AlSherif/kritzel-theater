// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:ui' as ui;

/// Which way up a shader image filter's coordinates and input come in on this device: as
/// [coordinates] (0 at the top, or upside down) and the [input] sampled at a coordinate
/// (upright, or upside down), each 1 when upside down: the stage's filters' `uFlip` uniform.
typedef FilterFlip = ({double coordinates, double input});

/// Measures [filterFlip] once (plan editor-scene-looks): `shaders/filter_probe.frag` draws a red
/// top over a blue bottom into a small image twice, once copying its input by its coordinates and
/// once painting by the coordinates alone. dart:ui's docs ask for a fixed flip on OpenGL ES, but
/// with Flutter 3.50's Impeller that flip turned the stage upside down there (Android emulator);
/// measuring keeps every backend right. Nothing is flipped where shader filters are missing
/// (Skia, the widget tests); a failed measurement flips nothing and is tried again next time.
Future<FilterFlip> measureFilterFlip() => _measured ??= _measure();

Future<FilterFlip>? _measured;
FilterFlip _flip = (coordinates: 0, input: 0);

/// The measured flip; nothing flipped until [measureFilterFlip] has completed.
FilterFlip get filterFlip => _flip;

Future<FilterFlip> _measure() async {
  const none = (coordinates: 0.0, input: 0.0);
  if (!ui.ImageFilter.isShaderFilterSupported) return none;
  try {
    final program =
        await ui.FragmentProgram.fromAsset('shaders/filter_probe.frag');
    // Whether the probe's top shows blue: the content's bottom, or the coordinates' bottom.
    final copiedBlue = await _topIsBlue(program, 0);
    final paintedBlue = await _topIsBlue(program, 1);
    // The coordinates run upside down where painting by them puts the bottom's blue on top; the
    // input sampled at a coordinate is upside down where the copy disagrees with that.
    _flip = (
      coordinates: paintedBlue ? 1.0 : 0.0,
      input: copiedBlue != paintedBlue ? 1.0 : 0.0,
    );
    return _flip;
  } on Object {
    _measured = null;
    return none;
  }
}

Future<bool> _topIsBlue(ui.FragmentProgram program, double mode) async {
  const side = 8;
  const rect = ui.Rect.fromLTWH(0, 0, side * 1.0, side * 1.0);
  final shader = program.fragmentShader()
    ..setFloat(0, side * 1.0)
    ..setFloat(1, side * 1.0)
    ..setFloat(2, mode);
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..saveLayer(rect, ui.Paint()..imageFilter = ui.ImageFilter.shader(shader))
    ..drawRect(const ui.Rect.fromLTWH(0, 0, side * 1.0, side / 2),
        ui.Paint()..color = const ui.Color(0xFFFF0000))
    ..drawRect(const ui.Rect.fromLTWH(0, side / 2, side * 1.0, side / 2),
        ui.Paint()..color = const ui.Color(0xFF0000FF))
    ..restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(side, side);
  picture.dispose();
  final data = await image.toByteData();
  image.dispose();
  shader.dispose();
  if (data == null) throw StateError('no probe pixels');
  // The middle of the top half.
  final o = ((side ~/ 4) * side + side ~/ 2) * 4;
  return data.getUint8(o + 2) > data.getUint8(o);
}
