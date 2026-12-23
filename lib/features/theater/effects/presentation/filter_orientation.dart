// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:ui' as ui;

/// Whether a shader image filter's input comes in upside down on this device (plan
/// editor-scene-looks), measured once: `shaders/filter_probe.frag` copies a red top over a blue
/// bottom by its own coordinates into a small image; a blue top means upside down. The stage's
/// filters (`stage_grade.frag`, `stage_transition.frag`) flip their input then ([filterFlipY]).
/// dart:ui's docs ask for a fixed flip on OpenGL ES, but with Flutter 3.50's Impeller that flip
/// turned the stage upside down there (Android emulator); measuring keeps every backend right.
/// False where shader filters are missing (Skia, the widget tests) or the probe fails.
Future<bool> filterInputFlipped() => _measured ??= _measure();

Future<bool>? _measured;
bool _flipped = false;

/// The measured flip as the filters' `uFlipY` uniform (1 = flip, 0 = not); 0 until
/// [filterInputFlipped] has completed.
double get filterFlipY => _flipped ? 1 : 0;

Future<bool> _measure() async {
  if (!ui.ImageFilter.isShaderFilterSupported) return false;
  try {
    final program =
        await ui.FragmentProgram.fromAsset('shaders/filter_probe.frag');
    const side = 8;
    const rect = ui.Rect.fromLTWH(0, 0, side * 1.0, side * 1.0);
    final shader = program.fragmentShader()
      ..setFloat(0, side * 1.0)
      ..setFloat(1, side * 1.0);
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
    if (data == null) return false;
    // The middle of the top row's half: red upright, blue upside down.
    final o = ((side ~/ 4) * side + side ~/ 2) * 4;
    final red = data.getUint8(o), blue = data.getUint8(o + 2);
    _flipped = blue > red;
    return _flipped;
  } on Object {
    return false;
  }
}
