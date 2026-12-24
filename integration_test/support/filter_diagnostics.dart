// SPDX-License-Identifier: AGPL-3.0-or-later

// Temporary diagnostics (plan editor-scene-looks): why the graded stage comes out black on the CI's x86_64
// Android emulator while the offscreen check draws right. Removed once the cause is known.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('plugins.flutter.io/integration_test');

Future<void> _wait(WidgetTester tester, Duration duration) async {
  final clock = Stopwatch()..start();
  while (clock.elapsed < duration) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await tester.pump();
  }
}

/// Asks the runner's capture hook (`KRITZEL_CAPTURE`, Android) for the real screen twice: as the test's image
/// view shows it, and as the app's own surface draws it (the image view reverted for a moment).
Future<void> captureRealScreen(WidgetTester tester, String name) async {
  if (!Platform.isAndroid) return;
  debugPrint('KRITZEL_CAPTURE $name-image');
  await _wait(tester, const Duration(seconds: 4));
  await _channel.invokeMethod<void>('revertFlutterImage');
  await _wait(tester, const Duration(seconds: 3));
  debugPrint('KRITZEL_CAPTURE $name-surface');
  await _wait(tester, const Duration(seconds: 4));
  await _channel.invokeMethod<void>('convertFlutterSurfaceToImage');
  await _wait(tester, const Duration(seconds: 3));
}

/// The filter variants: red over blue drawn through each.
class FilterVariants {
  FilterVariants._(this.probe, this.grade, this.transition);

  static Future<FilterVariants> load() async => FilterVariants._(
        await ui.FragmentProgram.fromAsset('shaders/filter_probe.frag'),
        await ui.FragmentProgram.fromAsset('shaders/stage_grade.frag'),
        await ui.FragmentProgram.fromAsset('shaders/stage_transition.frag'),
      );

  final ui.FragmentProgram probe, grade, transition;

  static const names = [
    'plain',
    'layer',
    'blur',
    'matrix',
    'probe-copy',
    'probe-paint',
    'grade-check',
    'grade-plain',
    'transition',
  ];

  ui.FragmentShader _shader(ui.FragmentProgram program, List<double> floats) {
    final shader = program.fragmentShader()
      ..setFloat(0, 1)
      ..setFloat(1, 1);
    for (final (i, v) in floats.indexed) {
      shader.setFloat(i + 2, v);
    }
    return shader;
  }

  static const _gradeCheck = <double>[
    0.5, 0.5, 0.5, 1, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0.05, 0.05, 0.05, 1, //
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 0, //
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.5, 0, 0, 0, 0, 0,
  ];
  static const _gradePlain = <double>[
    0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, //
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 0, //
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
  ];

  /// Paints [variant] into [size].
  void paint(ui.Canvas canvas, ui.Size size, String variant) {
    final rect = ui.Offset.zero & size;
    void picture() {
      canvas
        ..drawRect(ui.Rect.fromLTWH(0, 0, size.width, size.height / 2),
            ui.Paint()..color = const ui.Color(0xFFFF0000))
        ..drawRect(
            ui.Rect.fromLTWH(0, size.height / 2, size.width, size.height / 2),
            ui.Paint()..color = const ui.Color(0xFF0000FF));
    }

    ui.Paint? layer;
    switch (variant) {
      case 'plain':
        picture();
        return;
      case 'layer':
        layer = ui.Paint();
      case 'blur':
        layer = ui.Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 1);
      case 'matrix':
        layer = ui.Paint()
          ..colorFilter = const ui.ColorFilter.matrix([
            1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, //
          ]);
      case 'probe-copy':
        layer = ui.Paint()
          ..imageFilter = ui.ImageFilter.shader(_shader(probe, [0, 1]));
      case 'probe-paint':
        layer = ui.Paint()
          ..imageFilter = ui.ImageFilter.shader(_shader(probe, [1, 1]));
      case 'grade-check':
        layer = ui.Paint()
          ..imageFilter = ui.ImageFilter.shader(_shader(grade, _gradeCheck));
      case 'grade-plain':
        layer = ui.Paint()
          ..imageFilter = ui.ImageFilter.shader(_shader(grade, _gradePlain));
      case 'transition':
        layer = ui.Paint()
          ..imageFilter = ui.ImageFilter.shader(
              _shader(transition, [0, 1, 0, 1, 1, 3, 0.01, 1, 0, 0, 0]));
    }
    canvas.saveLayer(rect, layer!);
    picture();
    canvas.restore();
  }

  /// The variants side by side, each [cell] big, keyed `filterDiag-<name>`.
  Widget grid(ui.Size cell) => Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: const ui.Color(0xFF808080),
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 37, 0, 0),
              child: Wrap(spacing: 9, runSpacing: 9, children: [
                for (final name in names)
                  SizedBox.fromSize(
                    key: ValueKey('filterDiag-$name'),
                    size: cell,
                    child: CustomPaint(painter: _Cell(this, name)),
                  ),
              ]),
            ),
          ),
        ),
      );

  /// [variant] drawn offscreen at [width] × [height]: its top and bottom colours.
  Future<String> offscreen(String variant, int width, int height) async {
    final recorder = ui.PictureRecorder();
    paint(ui.Canvas(recorder), ui.Size(width.toDouble(), height.toDouble()),
        variant);
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    final data = (await image.toByteData())!;
    image.dispose();
    return '${_at(data, width, width ~/ 2, height ~/ 4)} over '
        '${_at(data, width, width ~/ 2, height * 3 ~/ 4)}';
  }
}

class _Cell extends CustomPainter {
  _Cell(this.variants, this.name);

  final FilterVariants variants;
  final String name;

  @override
  void paint(ui.Canvas canvas, ui.Size size) =>
      variants.paint(canvas, size, name);

  @override
  bool shouldRepaint(_Cell oldDelegate) => false;
}

String _at(ByteData data, int width, int x, int y) {
  final o = (y * width + x) * 4;
  return '(${data.getUint8(o)},${data.getUint8(o + 1)},'
      '${data.getUint8(o + 2)},${data.getUint8(o + 3)})';
}

/// The screenshot [png]'s top and bottom colours inside [rect] (logical pixels).
Future<String> onScreen(List<int> png, ui.Rect rect, double ratio) async {
  final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  final width = image.width;
  image.dispose();
  int px(double v) => (v * ratio).round();
  return '${_at(data, width, px(rect.center.dx), px(rect.top + rect.height / 4))}'
      ' over '
      '${_at(data, width, px(rect.center.dx), px(rect.top + rect.height * 3 / 4))}';
}
