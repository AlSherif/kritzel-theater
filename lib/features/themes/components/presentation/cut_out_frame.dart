// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../media/media.dart';
import 'kritzel_theme_scope.dart';
import 'specs.dart';

/// What a cut-out with its edge is kept by in the picture cache.
@immutable
final class _CutOutKey {
  const _CutOutKey(this.cacheKey, this.edge, this.rim, this.width, this.height);

  final Object cacheKey;
  final CutOutEdge edge;
  final double rim;
  final int width, height;

  @override
  bool operator ==(Object other) =>
      other is _CutOutKey &&
      other.cacheKey == cacheKey &&
      other.edge == edge &&
      other.rim == rim &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(cacheKey, edge, rim, width, height);
}

/// A figure outside the theater with the theme's edge (design system section 3; plan
/// theme-components, Decision 7): a soft shadow on the light themes, the sticker edge on
/// Nachtmarker, a rounded white rim of about 3 % of the figure's height. The edge is made once
/// from the image's outline at the size it is shown, and kept in the picture cache under
/// [cacheKey] (the figure's id and version); the image itself is never changed. It takes a
/// picture, not a figure: it knows no module.
class CutOutFrame extends StatefulWidget {
  const CutOutFrame({
    super.key,
    required this.image,
    required this.cacheKey,
    this.height,
    this.placeholder,
  });

  final ImageProvider image;

  /// What the made edge is kept by: equal keys must mean the same picture.
  final Object cacheKey;

  /// The figure's height in points; null: what the place allows.
  final double? height;

  /// Shown in the figure's place when its picture can't be read; null: nothing.
  final Widget? placeholder;

  /// How often an edge was made since the app started (for tests).
  static int debugEdgesMade = 0;

  @override
  State<CutOutFrame> createState() => _CutOutFrameState();
}

class _CutOutFrameState extends State<CutOutFrame> {
  ImageStream? _stream;
  late final ImageStreamListener _listener =
      ImageStreamListener(_arrived, onError: (_, __) {
    if (mounted) setState(() => _failed = true);
  });
  var _failed = false;
  ui.Image? _source;
  ui.Image? _made;
  _CutOutKey? _madeFor;
  double _pad = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(CutOutFrame old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image) _resolve();
  }

  void _resolve() {
    final stream = widget.image.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _failed = false;
    _stream = stream..addListener(_listener);
  }

  void _arrived(ImageInfo info, bool _) {
    if (!mounted) {
      info.dispose();
      return;
    }
    setState(() {
      _source?.dispose();
      _source = info.image.clone();
      _made?.dispose();
      _made = null;
      _madeFor = null;
    });
    info.dispose();
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _source?.dispose();
    _made?.dispose();
    super.dispose();
  }

  /// The figure with its edge at [width] × [height] pixels, from the cache or made now.
  void _ensure(MediaHost host, _CutOutKey key, double pad) {
    if (key == _madeFor && _made != null) return;
    _made?.dispose();
    _madeFor = key;
    _pad = pad;
    _made = host.cache.take(key);
    if (_made != null) return;
    final image = makeCutOutEdge(_source!,
        edge: key.edge,
        rim: key.rim,
        width: key.width,
        height: key.height,
        pad: pad);
    CutOutFrame.debugEdgesMade++;
    host.cache.put(key, image);
    _made = image;
  }

  @override
  Widget build(BuildContext context) {
    final look = KritzelThemeScope.of(context);
    final host = PictureCacheScope.of(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final source = _source;
    if (source == null && _failed && widget.placeholder != null) {
      return widget.placeholder!;
    }
    return ExcludeSemantics(
      child: LayoutBuilder(builder: (context, box) {
        if (source == null) {
          final h =
              widget.height ?? (box.maxHeight.isFinite ? box.maxHeight : 0.0);
          return SizedBox(height: h);
        }
        final aspect = source.width / source.height;
        var height = widget.height ??
            (box.maxHeight.isFinite ? box.maxHeight : source.height / ratio);
        var width = height * aspect;
        if (box.maxWidth.isFinite && width > box.maxWidth) {
          width = box.maxWidth;
          height = width / aspect;
        }
        if (width <= 0 || height <= 0) return const SizedBox.shrink();
        final pw = math.max(1, (width * ratio).round()),
            ph = math.max(1, (height * ratio).round());
        final rim = look.stickerRim;
        final pad = (ph * (rim + 0.04)).ceilToDouble() + 2;
        _ensure(host, _CutOutKey(widget.cacheKey, look.cutOutEdge, rim, pw, ph),
            pad);
        return SizedBox(
          width: width,
          height: height,
          child: CustomPaint(painter: _CutOutPainter(_made!, _pad, ratio)),
        );
      }),
    );
  }
}

class _CutOutPainter extends CustomPainter {
  _CutOutPainter(this.image, this.pad, this.ratio);

  final ui.Image image;
  final double pad, ratio;

  @override
  void paint(Canvas canvas, Size size) {
    // the edge reaches past the figure's box by the pad
    canvas.save();
    canvas.scale(1 / ratio);
    canvas.drawImage(image, Offset(-pad, -pad),
        Paint()..filterQuality = FilterQuality.medium);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CutOutPainter old) =>
      !identical(old.image, image) || old.pad != pad || old.ratio != ratio;
}

/// Makes the picture of [source] with its [edge]: the figure [width] × [height] pixels in the
/// middle, [pad] pixels around it for the shadow or the rim ([rim]: a share of the height).
/// The source is only read.
ui.Image makeCutOutEdge(
  ui.Image source, {
  required CutOutEdge edge,
  required double rim,
  required int width,
  required int height,
  required double pad,
}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final src =
      Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble());
  final dst = Rect.fromLTWH(pad, pad, width.toDouble(), height.toDouble());
  if (edge != CutOutEdge.stickerEdge) {
    // a soft shadow: the figure's outline in dark, blurred, a little below
    final blur = height * 0.012 + 1;
    canvas.drawImageRect(
        source,
        src,
        dst.shift(Offset(blur * 0.3, blur * 0.9)),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter =
              const ColorFilter.mode(Color(0x59281E14), BlendMode.srcIn)
          ..imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur));
  }
  if (edge != CutOutEdge.shadow) {
    // the rim: the outline in white, laid around the figure in a circle, so it is rounded
    final r = height * rim;
    final white = Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter =
          const ColorFilter.mode(Color(0xFFFFFFFF), BlendMode.srcIn);
    const steps = 24;
    for (var i = 0; i < steps; i++) {
      final a = i * 2 * math.pi / steps;
      canvas.drawImageRect(source, src,
          dst.shift(Offset(math.cos(a) * r, math.sin(a) * r)), white);
    }
    for (var i = 0; i < steps ~/ 2; i++) {
      final a = i * 4 * math.pi / steps;
      canvas.drawImageRect(
          source,
          src,
          dst.shift(Offset(math.cos(a) * r * 0.5, math.sin(a) * r * 0.5)),
          white);
    }
  }
  canvas.drawImageRect(
      source, src, dst, Paint()..filterQuality = FilterQuality.medium);
  final picture = recorder.endRecording();
  final image =
      picture.toImageSync((width + 2 * pad).ceil(), (height + 2 * pad).ceil());
  picture.dispose();
  return image;
}
