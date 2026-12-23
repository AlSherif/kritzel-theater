// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Which way up a shader image filter's coordinates and input come in on this device: as
/// [coordinates] (0 at the top, or upside down) and the [input] sampled at a coordinate
/// (upright, or upside down), each 1 when upside down: the stage's filters' `uFlip` uniform.
typedef FilterFlip = ({double coordinates, double input});

/// Checks once whether the stage's shader filters work here and measures [filterFlip] (plan
/// editor-scene-looks).
///
/// - The flip: `shaders/filter_probe.frag` draws a red top over a blue bottom twice, once copying
///   its input by its coordinates and once painting by the coordinates alone. dart:ui's docs ask
///   for a fixed flip on OpenGL ES, but with Flutter 3.50's Impeller that flip turned the stage
///   upside down there (Android emulator); measuring keeps every backend right.
/// - Whether they work: the grade (`stage_grade.frag`, a grey hatched night with a pool and a
///   vignette, every uniform it reads set, which keeps red red and blue blue) and
///   the transition (`stage_transition.frag`, closed in green) each draw that picture at a large
///   tablet stage's size; where the grade's result isn't red over blue ([gradeFilterWorks]) or
///   the transition's isn't green ([transitionFilterWorks]), as on the CI's x86_64 emulator,
///   whose driver drew the graded stage black, that filter takes its plain fallback.
///
/// Nothing works where shader filters are missing (Skia, the widget tests). A failed or
/// inconclusive check leaves the filters off and is tried again at the next shader load, up to
/// three checks in all.
Future<FilterFlip> measureFilterFlip() => _measured ??= _measure();

Future<FilterFlip>? _measured;
var _tries = 0;
FilterFlip _flip = (coordinates: 0, input: 0);
bool _grade = false, _transition = false;

/// The measured flip; nothing flipped until [measureFilterFlip] has completed.
FilterFlip get filterFlip => _flip;

/// Whether the grade's shader filter drew the check right ([measureFilterFlip]).
bool get gradeFilterWorks => _grade;

/// Whether the transition's shader filter drew the check right ([measureFilterFlip]).
bool get transitionFilterWorks => _transition;

/// The check's size: a large tablet stage in device pixels (an iPad Pro 13-inch in landscape).
const _width = 2752, _height = 1548;

Future<FilterFlip> _measure() async {
  const none = (coordinates: 0.0, input: 0.0);
  if (!ui.ImageFilter.isShaderFilterSupported) return none;
  _tries++;
  try {
    final probe =
        await ui.FragmentProgram.fromAsset('shaders/filter_probe.frag');
    final copied = await _draw(probe, [0, 1], 64, 36);
    final painted = await _draw(probe, [1, 1], 64, 36);
    final copiedBlue = _blueOverRed(copied),
        paintedBlue = _blueOverRed(painted);
    if (copiedBlue == null || paintedBlue == null) {
      _retry();
      return none;
    }
    // The coordinates run upside down where painting by them puts the bottom's blue on top; the
    // input sampled at a coordinate is upside down where the copy disagrees with that.
    final flip = (
      coordinates: paintedBlue ? 1.0 : 0.0,
      input: copiedBlue != paintedBlue ? 1.0 : 0.0,
    );
    final grade =
        await ui.FragmentProgram.fromAsset('shaders/stage_grade.frag');
    final transition =
        await ui.FragmentProgram.fromAsset('shaders/stage_transition.frag');
    final graded = await _draw(grade, _checkGrade(flip), _width, _height);
    final covered =
        await _draw(transition, _closedTransition(flip), _width, _height);
    _flip = flip;
    _grade = _blueOverRed(graded) == false;
    _transition = _isGreen(covered);
    if (!_grade || !_transition) _retry();
    return _flip;
  } on Object {
    _grade = _transition = false;
    _retry();
    return none;
  }
}

/// Lets the next shader load check again, up to three checks in all.
void _retry() {
  if (_tries < 3) _measured = null;
}

/// The grade's uniforms after its size (`stage_grade.frag`'s order): a grey, hatched night that
/// halves the brightness at most, a small pool in a corner, a vignette that leaves the middle.
List<double> _checkGrade(FilterFlip flip) => [
      ...[0.5, 0.5, 0.5, 1], // uNight
      ...[0, 1, 1, 1], // uCurve, uHatch, uUnit, uStage
      ...[0, 0, 0, 0, 0, 0], // uShade, uShadeAmt
      ...[0.05, 0.05, 0.05, 1], // uPool0
      for (var i = 0; i < 8; i++) 0, // uPool1, uPool2
      ...[1, 1, 0, 0], // uAir
      ...[0, 0, 0, 0], // uTint
      ...[1, 1, 1, 0], // uSel
      for (var i = 0; i < 16; i++) 0, // uSplitLo, uSplitHi, uSky, uSkyShape
      ...[0.5, 0, 0, 0], // uVig
      flip.coordinates, flip.input, // uFlip
    ];

/// The transition's uniforms after its size, closed in green over the whole stage
/// (`stage_transition.frag`'s order).
List<double> _closedTransition(FilterFlip flip) => [
      ...[0, 1, 0, 1], // uColour
      ...[1, 3, 0.01], // uCover, uMode (a wipe), uSoft
      ...[1, 0], // uCentre
      flip.coordinates, flip.input, // uFlip
    ];

/// Draws a red top over a blue bottom ([width] × [height]) through [program] with [floats] after
/// its size, and returns the result shrunk to 16 × 9 pixels (RGBA).
Future<ByteData> _draw(ui.FragmentProgram program, List<double> floats,
    int width, int height) async {
  final rect = ui.Rect.fromLTWH(0, 0, width * 1.0, height * 1.0);
  final shader = program.fragmentShader()
    ..setFloat(0, width * 1.0)
    ..setFloat(1, height * 1.0);
  for (final (i, v) in floats.indexed) {
    shader.setFloat(i + 2, v);
  }
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..saveLayer(rect, ui.Paint()..imageFilter = ui.ImageFilter.shader(shader))
    ..drawRect(ui.Rect.fromLTWH(0, 0, width * 1.0, height / 2),
        ui.Paint()..color = const ui.Color(0xFFFF0000))
    ..drawRect(ui.Rect.fromLTWH(0, height / 2, width * 1.0, height / 2),
        ui.Paint()..color = const ui.Color(0xFF0000FF))
    ..restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  shader.dispose();
  // Shrunk on the GPU, so only a few pixels come back.
  final small = ui.PictureRecorder();
  ui.Canvas(small).drawImageRect(
      image, rect, const ui.Rect.fromLTWH(0, 0, 16, 9), ui.Paint());
  final shrunk = small.endRecording();
  final thumb = await shrunk.toImage(16, 9);
  shrunk.dispose();
  image.dispose();
  final data = await thumb.toByteData();
  thumb.dispose();
  if (data == null) throw StateError('no check pixels');
  return data;
}

/// Whether the picture shows blue over red (true), red over blue (false), or neither (null).
bool? _blueOverRed(ByteData data) {
  final top = _hue(data, 8, 2), bottom = _hue(data, 8, 6);
  if (top == 'red' && bottom == 'blue') return false;
  if (top == 'blue' && bottom == 'red') return true;
  return null;
}

/// Whether the picture is green at its top and its bottom (the transition's cover).
bool _isGreen(ByteData data) =>
    _hue(data, 8, 2) == 'green' && _hue(data, 8, 6) == 'green';

/// The clearly strongest channel of the pixel at ([x], [y]) of a 16 × 9 picture, or null.
String? _hue(ByteData data, int x, int y) {
  final o = (y * 16 + x) * 4;
  final r = data.getUint8(o),
      g = data.getUint8(o + 1),
      b = data.getUint8(o + 2);
  if (r > g + 60 && r > b + 60) return 'red';
  if (g > r + 60 && g > b + 60) return 'green';
  if (b > r + 60 && b > g + 60) return 'blue';
  return null;
}
