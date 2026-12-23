// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Which way up a shader image filter's coordinates and input come in on this device: as
/// [coordinates] (0 at the top, or upside down) and the [input] sampled at a coordinate
/// (upright, or upside down), each 1 when upside down: the stage's filters' `uFlip` uniform.
typedef FilterFlip = ({double coordinates, double input});

/// Checks once whether the stage's shader filters work here and measures [filterFlip] (plan
/// editor-scene-looks): `shaders/filter_probe.frag` draws a red top over a blue bottom, at about
/// the size of a phone's stage, into an image twice, once copying its input by its coordinates
/// and once painting by the coordinates alone. Where the result is neither (a driver that draws
/// the filter black or loses its uniforms, as the CI's x86_64 emulator did), [shaderFiltersWork]
/// is false and the grade and the transitions take their plain fallback. dart:ui's docs ask for a
/// fixed flip on OpenGL ES, but with Flutter 3.50's Impeller that flip turned the stage upside
/// down there (Android emulator); measuring keeps every backend right. A failed measurement
/// leaves the filters off and is tried again next time.
Future<FilterFlip> measureFilterFlip() => _measured ??= _measure();

Future<FilterFlip>? _measured;
FilterFlip _flip = (coordinates: 0, input: 0);
bool _works = false;

/// The measured flip; nothing flipped until [measureFilterFlip] has completed.
FilterFlip get filterFlip => _flip;

/// Whether the shader filters drew the probe right ([measureFilterFlip]); false until then and
/// where shader filters are missing (Skia, the widget tests).
bool get shaderFiltersWork => _works;

Future<FilterFlip> _measure() async {
  const none = (coordinates: 0.0, input: 0.0);
  if (!ui.ImageFilter.isShaderFilterSupported) return none;
  try {
    final program =
        await ui.FragmentProgram.fromAsset('shaders/filter_probe.frag');
    final copied = await _probe(program, 0);
    final painted = await _probe(program, 1);
    if (copied == null || painted == null) {
      _works = false;
      return _flip = none;
    }
    // The coordinates run upside down where painting by them puts the bottom's blue on top; the
    // input sampled at a coordinate is upside down where the copy disagrees with that.
    _works = true;
    return _flip = (
      coordinates: painted ? 1.0 : 0.0,
      input: copied != painted ? 1.0 : 0.0,
    );
  } on Object {
    _works = false;
    _measured = null;
    return _flip = none;
  }
}

/// Draws the probe in [mode]; true where its top shows blue, false where red, null where the
/// filter drew neither red over blue nor blue over red.
Future<bool?> _probe(ui.FragmentProgram program, double mode) async {
  const width = 640, height = 360;
  const rect = ui.Rect.fromLTWH(0, 0, width * 1.0, height * 1.0);
  final shader = program.fragmentShader()
    ..setFloat(0, width * 1.0)
    ..setFloat(1, height * 1.0)
    ..setFloat(2, mode)
    ..setFloat(3, 1);
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..saveLayer(rect, ui.Paint()..imageFilter = ui.ImageFilter.shader(shader))
    ..drawRect(const ui.Rect.fromLTWH(0, 0, width * 1.0, height / 2),
        ui.Paint()..color = const ui.Color(0xFFFF0000))
    ..drawRect(const ui.Rect.fromLTWH(0, height / 2, width * 1.0, height / 2),
        ui.Paint()..color = const ui.Color(0xFF0000FF))
    ..restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final data = await image.toByteData();
  image.dispose();
  shader.dispose();
  if (data == null) throw StateError('no probe pixels');
  final top = _colour(data, width, width ~/ 2, height ~/ 4);
  final bottom = _colour(data, width, width ~/ 2, height * 3 ~/ 4);
  if (top == null || bottom == null || top == bottom) return null;
  return top;
}

/// True for blue, false for red, null for anything else.
bool? _colour(ByteData data, int width, int x, int y) {
  final o = (y * width + x) * 4;
  final r = data.getUint8(o),
      g = data.getUint8(o + 1),
      b = data.getUint8(o + 2);
  if (r > 160 && g < 90 && b < 90) return false;
  if (b > 160 && r < 90 && g < 90) return true;
  return null;
}
