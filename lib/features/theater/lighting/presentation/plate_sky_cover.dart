// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/sky_patch.dart';

/// The pixels of [image] as straight RGBA, read once however many covers ask (a drawing with
/// a dozen painted stars is read back once, not a dozen times; code review).
Future<ByteData?> Function() drawingPixels(ui.Image image) {
  Future<ByteData?>? read;
  return () =>
      read ??= image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
}

/// The sky over a sun painted on the drawing (owner, 2026-12-31): while the time hides the
/// sun ([hidden], 0..1, set by the lights like a sun layer's opacity) it covers the sun's box
/// with the drawing's colours from around it ([skyPatch]), soft at its edges. The backdrop view
/// mounts it over its drawing, inside the grade, so the night tints it like the paper beside
/// it.
///
/// `image` is the drawing, `pixels` its pixels ([drawingPixels]) and `source` the body's box in
/// its pixels (already widened by [skyCoverMargin]); the component stands at that box in the
/// view's units. The widening holds the cover's soft edge, so the box itself is covered whole.
/// A box whose patch can't be made ([ready] stays false: no room around it, or the pixels
/// can't be read) covers nothing, and the sun stays as drawn.
///
/// The cover with its soft edges is baked into one image the first time it shows, and again
/// only when its size changes; a frame draws that image with [hidden] as its opacity. A frame
/// whose bake fails (no drawing context just then) blurs the cover anew instead, so the sun stays
/// covered, and the next one bakes again.
class PlateSkyCover extends PositionComponent {
  PlateSkyCover({
    required ui.Image image,
    required Future<ByteData?> Function() pixels,
    required ui.Rect source,
    this.atEdge = (left: false, top: false, right: false, bottom: false),
    required super.position,
    required super.size,
    super.priority,
  })  : _image = image,
        _pixels = pixels,
        _source = source;

  final ui.Image _image;

  /// The drawing's pixels, read once for all the covers of a view ([drawingPixels]).
  Future<ByteData?> Function()? _pixels;
  final ui.Rect _source;
  ui.Image? _patch;

  /// The baked cover, and the component's size it was baked for.
  ui.Image? _baked;
  double _bakedWidth = 0, _bakedHeight = 0;

  /// The sides on which the cover ends at the drawing's edge: it ends hard there, with the
  /// drawing; the other sides end softly in the sky.
  final ({bool left, bool top, bool right, bool bottom}) atEdge;

  /// How far the sun is hidden now (0: as drawn, 1: covered).
  double hidden = 0;

  /// Whether the cover can hide its sun.
  bool get ready => _patch != null;

  @override
  Future<void> onLoad() async {
    try {
      final data = await _pixels?.call();
      _pixels = null;
      if (data == null) return;
      final pixels = skyPatch(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        _image.width,
        _image.height,
        left: _source.left.round(),
        top: _source.top.round(),
        right: _source.right.round(),
        bottom: _source.bottom.round(),
      );
      if (pixels == null) return;
      final done = Completer<ui.Image>();
      ui.decodeImageFromPixels(pixels, skyPatchGrid, skyPatchGrid,
          ui.PixelFormat.rgba8888, done.complete);
      _patch = await done.future;
    } on Object {
      // The sun stays as drawn.
    }
  }

  @override
  void onRemove() {
    _patch?.dispose();
    _patch = null;
    _baked?.dispose();
    _baked = null;
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final patch = _patch;
    if (patch == null || hidden <= 0.004 || size.x <= 0 || size.y <= 0) return;
    // The soft edge lies in the margin around the body's box, so the box itself is covered
    // whole: the blur reaches about two and a half sigma inward from the painted edge.
    final margin = skyCoverMargin / (1 + 2 * skyCoverMargin);
    final feather = math.min(size.x, size.y) * margin / 3;
    final past = feather * 3;
    final region = ui.Rect.fromLTRB(
      atEdge.left ? 0 : -past,
      atEdge.top ? 0 : -past,
      atEdge.right ? size.x : size.x + past,
      atEdge.bottom ? size.y : size.y + past,
    );
    final opacity = hidden.clamp(0.0, 1.0);
    if (_bakedCover(patch, region, feather) case final baked?) {
      try {
        canvas.drawImageRect(
            baked,
            ui.Rect.fromLTWH(
                0, 0, baked.width.toDouble(), baked.height.toDouble()),
            region,
            ui.Paint()
              ..filterQuality = ui.FilterQuality.low
              ..color = ui.Color.fromRGBO(0, 0, 0, opacity));
        return;
      } on ui.PictureRasterizationException {
        // A bake that failed (no GPU context just then, e.g. as the app goes to the background)
        // says so only here.
        baked.dispose();
        _baked = null;
      }
    }
    canvas
      ..save()
      ..clipRect(region);
    _paint(canvas, patch, ui.Rect.fromLTWH(0, 0, size.x, size.y), feather,
        opacity: opacity);
    canvas.restore();
  }

  /// The cover baked for the size it has now; null when the bake fails (the web's renderer
  /// throws at once when it has no drawing context).
  ui.Image? _bakedCover(ui.Image patch, ui.Rect region, double feather) {
    if (_baked case final baked?
        when _bakedWidth == size.x && _bakedHeight == size.y) {
      return baked;
    }
    _baked?.dispose();
    _baked = null;
    try {
      _baked = _bake(patch, region, feather);
    } on Object {
      return null;
    }
    _bakedWidth = size.x;
    _bakedHeight = size.y;
    return _baked;
  }

  /// The pixels a baked cover has along the component's shorter side, and at most along its
  /// longer one. The soft edge's sigma is a fixed share of the shorter side, 4 of these pixels,
  /// so the bake holds nothing finer than that and scales up to any screen without a visible
  /// difference: its size doesn't depend on the view's scale. With 144 the painted edges and
  /// the room around them (2 and 12 pixels) are whole pixels, which a renderer that rounds a
  /// blurred rectangle to them needs.
  static const double _bakedSide = 144, _bakedLongest = 2048;

  /// Draws [patch] over the component with its soft edges ([feather]: the blur's sigma) into
  /// an image of [region] (component units).
  ui.Image _bake(ui.Image patch, ui.Rect region, double feather) {
    final scale = math.min(_bakedSide / math.min(size.x, size.y),
        _bakedLongest / math.max(size.x, size.y));
    final width = math.max(1, (region.width * scale).round());
    final height = math.max(1, (region.height * scale).round());
    // Everything in the image's own pixels, on a canvas without a scale: Impeller lets the
    // paper through at a hard corner when it blurs a shaded rectangle on a scaled-down canvas.
    final sx = width / region.width, sy = height / region.height;
    final recorder = ui.PictureRecorder();
    _paint(
        ui.Canvas(recorder),
        patch,
        ui.Rect.fromLTWH(
            -region.left * sx, -region.top * sy, size.x * sx, size.y * sy),
        feather * scale);
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(width, height);
    } finally {
      picture.dispose();
    }
  }

  /// Paints [patch] over [box] with its soft edges ([sigma]: the blur's), [opacity] strong.
  void _paint(ui.Canvas canvas, ui.Image patch, ui.Rect box, double sigma,
      {double opacity = 1}) {
    final soft = sigma * 0.5, past = sigma * 3;
    final shader = ui.ImageShader(
        patch,
        ui.TileMode.clamp,
        ui.TileMode.clamp,
        Float64List.fromList([
          box.width / skyPatchGrid, 0, 0, 0, //
          0, box.height / skyPatchGrid, 0, 0,
          0, 0, 1, 0,
          box.left, box.top, 0, 1,
        ]),
        filterQuality: ui.FilterQuality.medium);
    // Past the box at the drawing's edge, so the cover ends hard there.
    canvas.drawRect(
        ui.Rect.fromLTRB(
          atEdge.left ? box.left - past : box.left + soft,
          atEdge.top ? box.top - past : box.top + soft,
          atEdge.right ? box.right + past : box.right - soft,
          atEdge.bottom ? box.bottom + past : box.bottom - soft,
        ),
        ui.Paint()
          ..shader = shader
          ..color = ui.Color.fromRGBO(0, 0, 0, opacity)
          ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, sigma));
    shader.dispose();
  }
}
