// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

import 'demo_art.dart';

/// Images for the sample show: crayon drawings painted in code (`demo_art.dart`), rendered to
/// PNG on first request and kept for the app's lifetime; every figure is drawn from the side,
/// looking right. Unknown refs give null, so the stage shows its placeholder.
class DemoImages implements TheaterImages {
  const DemoImages();

  /// Height of a rendered figure; its width follows the figure's natural aspect.
  static const int figureHeight = 600;

  /// Size of a rendered drawing (the stage's aspect).
  static const ui.Size drawingSize = ui.Size(1600, 900);

  static const Map<String, (DemoPainter, double)> _figures = {
    'demo-fox': (paintFox, foxAspectRatio),
    'demo-hedgehog': (paintHedgehog, hedgehogAspectRatio),
    'demo-owl': (paintOwl, owlAspectRatio),
    'demo-tree': (paintTree, treeAspectRatio),
    'demo-oak': (paintOak, oakAspectRatio),
  };

  static const Map<String, DemoPainter> _drawings = {
    'demo-meadow': paintMeadow,
  };

  /// Rendered PNGs by `figure:<id>` / `drawing:<id>`. Only finished renders are kept: a render
  /// in progress belongs to its caller's zone (in tests a fake-time zone may never finish it), so
  /// sharing it could leave another caller waiting forever.
  static final Map<String, Uint8List> _cache = {};

  @override
  Future<FigureImage?> figure(FigureRef figure) async {
    final subject = _figures[figure.id];
    if (subject == null) return null;
    final (paint, aspectRatio) = subject;
    final png = await _cached(
        'figure:${figure.id}',
        () => renderPng(
            paint,
            ui.Size((figureHeight * aspectRatio).roundToDouble(),
                figureHeight.toDouble())));
    return FigureImage(png);
  }

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async {
    final paint = _drawings[drawing.id];
    if (paint == null) return null;
    return _cached(
        'drawing:${drawing.id}', () => renderPng(paint, drawingSize));
  }

  /// The meadow's main colours as painted (grass, sky, sun); none for the other drawings.
  @override
  Future<List<int>?> palette(DrawingRef drawing) async =>
      drawing.id == 'demo-meadow'
          ? const [0xFF6DBE45, 0xFF5DA9DD, 0xFFFFD23F, 0xFF3E8E2A, 0xFFF29D1A]
          : null;

  /// The demo meadow's drawn sun (plan lights-and-toolkit): it glows by day, and the stage
  /// adds no corner sun beside it.
  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async =>
      drawing.id == 'demo-meadow'
          ? [
              PlateLight(
                  const SpriteBox(0.737, 0.01, 0.95, 0.39), LightWords('sun'))
            ]
          : const [];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];

  static Future<Uint8List> _cached(
      String key, Future<Uint8List> Function() render) async {
    final cached = _cache[key];
    if (cached != null) return cached;
    return _cache[key] = await render();
  }
}

/// Renders [paint] at [size] (whole pixels) to PNG bytes, with [seed] for the painter.
Future<Uint8List> renderPng(DemoPainter paint, ui.Size size,
    {int seed = 1}) async {
  final width = size.width.round();
  final height = size.height.round();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(
      recorder, ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
  paint(canvas, ui.Size(width.toDouble(), height.toDouble()), seed: seed);
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(width, height);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}
