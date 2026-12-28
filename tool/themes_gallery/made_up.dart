// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

// Made-up pictures for the gallery and the components' tests: painted here, by code. No
// drawing, nothing from `samples/`.

/// Paints the made-up figure (a round orange animal with ears) on a see-through ground.
void paintMadeUpFigure(Canvas canvas, Size size) {
  final w = size.width, h = size.height;
  final body = Paint()..color = const Color(0xFFEE7D2B);
  canvas.drawOval(Rect.fromLTWH(w * .15, h * .25, w * .7, h * .7), body);
  canvas.drawCircle(Offset(w * .3, h * .2), w * .14, body);
  canvas.drawCircle(Offset(w * .7, h * .2), w * .14, body);
  canvas.drawOval(Rect.fromLTWH(w * .32, h * .55, w * .36, h * .3),
      Paint()..color = const Color(0xFFFFE9C9));
  final eye = Paint()..color = const Color(0xFF2B2433);
  canvas.drawCircle(Offset(w * .38, h * .45), w * .05, eye);
  canvas.drawCircle(Offset(w * .62, h * .45), w * .05, eye);
}

/// The made-up figure as an image of [width] × [height] pixels.
Future<ui.Image> madeUpFigureImage({int width = 120, int height = 160}) async {
  final recorder = ui.PictureRecorder();
  paintMadeUpFigure(
      Canvas(recorder), Size(width.toDouble(), height.toDouble()));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  return image;
}

/// An [ImageProvider] of an image at hand (the provider owns [image]).
class RawImageProvider extends ImageProvider<RawImageProvider> {
  RawImageProvider(this.image);

  final ui.Image image;

  @override
  Future<RawImageProvider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
          RawImageProvider key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(
          SynchronousFuture(ImageInfo(image: image.clone())));
}

/// A made-up scene to lay captions over: a bright day with a sun and a hill, or a dark night
/// with a moon.
class MadeUpScene extends StatelessWidget {
  const MadeUpScene({super.key, required this.dark, this.child});

  final bool dark;
  final Widget? child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _ScenePainter(dark), child: child);
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.dark);

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
              rect.topCenter,
              rect.bottomCenter,
              dark
                  ? const [Color(0xFF0B1030), Color(0xFF27306B)]
                  : const [Color(0xFF8FD3FF), Color(0xFFFFF3C4)]));
    canvas.drawCircle(
        Offset(size.width * .8, size.height * .22),
        size.shortestSide * .13,
        Paint()
          ..color = dark ? const Color(0xFFF4F1D0) : const Color(0xFFFFD23F));
    final hill = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * .72)
      ..quadraticBezierTo(size.width * .3, size.height * .45, size.width * .62,
          size.height * .74)
      ..quadraticBezierTo(
          size.width * .82, size.height * .9, size.width, size.height * .7)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
        hill,
        Paint()
          ..color = dark ? const Color(0xFF14331F) : const Color(0xFF5DBB63));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.dark != dark;
}
