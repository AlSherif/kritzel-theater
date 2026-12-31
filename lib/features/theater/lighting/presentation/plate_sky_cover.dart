// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../domain/sky_patch.dart';

/// The sky over a sun painted on the drawing (owner, 2026-12-31): while the time hides the
/// sun ([hidden], 0..1, set by the lights like a sun layer's opacity) it covers the sun's box
/// with the drawing's colours from around it ([skyPatch]), soft at its edges. The backdrop view
/// mounts it over its drawing, inside the grade, so the night tints it like the paper beside
/// it.
///
/// [image] is the drawing, `pixels` its pixels ([drawingPixels]) and [source] the body's box in its pixels (already widened by
/// [skyCoverMargin]); the component stands at that box in the view's units. The widening holds
/// the cover's soft edge, so the box itself is covered whole. A box whose patch
/// can't be made ([ready] stays false: no room around it, or the pixels can't be read) covers
/// nothing, and the sun stays as drawn.
/// The pixels of [image] as straight RGBA, read once however many covers ask (a drawing with
/// a dozen painted stars is read back once, not a dozen times; code review).
Future<ByteData?> Function() drawingPixels(ui.Image image) {
  Future<ByteData?>? read;
  return () =>
      read ??= image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
}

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
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final patch = _patch;
    if (patch == null || hidden <= 0.004) return;
    // The soft edge lies in the margin around the body's box, so the box itself is covered
    // whole: the blur reaches about two and a half sigma inward from the painted edge.
    final margin = skyCoverMargin / (1 + 2 * skyCoverMargin);
    final feather = (size.x < size.y ? size.x : size.y) * margin / 3;
    final soft = feather * 0.5, past = feather * 3;
    final area = ui.Rect.fromLTRB(
      atEdge.left ? -past : soft,
      atEdge.top ? -past : soft,
      atEdge.right ? size.x + past : size.x - soft,
      atEdge.bottom ? size.y + past : size.y - soft,
    );
    canvas.save();
    canvas.clipRect(ui.Rect.fromLTRB(
      atEdge.left ? 0 : -past,
      atEdge.top ? 0 : -past,
      atEdge.right ? size.x : size.x + past,
      atEdge.bottom ? size.y : size.y + past,
    ));
    final matrix = Float64List.fromList([
      size.x / skyPatchGrid, 0, 0, 0, //
      0, size.y / skyPatchGrid, 0, 0,
      0, 0, 1, 0,
      0, 0, 0, 1,
    ]);
    canvas.drawRect(
        area,
        ui.Paint()
          ..shader = ui.ImageShader(
              patch, ui.TileMode.clamp, ui.TileMode.clamp, matrix,
              filterQuality: ui.FilterQuality.medium)
          ..color = ui.Color.fromRGBO(0, 0, 0, hidden.clamp(0.0, 1.0))
          ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, feather));
    canvas.restore();
  }
}
