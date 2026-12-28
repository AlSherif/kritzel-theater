// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import '../domain/drawable.dart';

/// What a finished picture is found by: the element, its style, its size in points and the
/// pixel ratio it was painted at.
final class PictureKey {
  const PictureKey(
      this.drawable, this.style, this.width, this.height, this.pixelRatio,
      {this.textScale = 1});

  final Drawable drawable;
  final DrawStyle style;
  final double width, height, pixelRatio, textScale;

  @override
  bool operator ==(Object other) =>
      other is PictureKey &&
      other.width == width &&
      other.height == height &&
      other.pixelRatio == pixelRatio &&
      other.textScale == textScale &&
      other.drawable == drawable &&
      other.style == style;

  @override
  int get hashCode =>
      Object.hash(drawable, style, width, height, pixelRatio, textScale);
}

/// The finished pictures, each under a key with equality: a [PictureKey] for a drawn element,
/// a key of its own for another kept picture (a cut-out with its edge). Kept by a byte budget
/// (plan media-painter, Decision 4; design system section 11): the least recently used goes
/// first. The look check
/// kept 240 pictures whatever their size.
final class PictureCache {
  PictureCache({this.budgetBytes = defaultBudgetBytes});

  /// 48 MB.
  static const defaultBudgetBytes = 48 * 1024 * 1024;

  final int budgetBytes;
  // insertion order is use order: the first entry is the least recently used
  final Map<Object, ui.Image> _pictures = {};
  int _bytes = 0;

  /// The bytes of the pictures held, never more than [budgetBytes].
  int get bytes => _bytes;
  int get length => _pictures.length;

  static int bytesOf(ui.Image image) => image.width * image.height * 4;

  /// The picture for [key] as an image of the caller's own (to dispose), or null.
  ui.Image? take(Object key) {
    final image = _pictures.remove(key);
    if (image == null) return null;
    _pictures[key] = image;
    return image.clone();
  }

  bool contains(Object key) => _pictures.containsKey(key);

  /// Keeps a copy of [image] for [key] (the caller keeps its own), dropping the least recently
  /// used pictures until the budget holds. A picture larger than the whole budget is not kept.
  void put(Object key, ui.Image image) {
    final old = _pictures.remove(key);
    if (old != null) {
      _bytes -= bytesOf(old);
      old.dispose();
    }
    final size = bytesOf(image);
    if (size > budgetBytes) return;
    _pictures[key] = image.clone();
    _bytes += size;
    while (_bytes > budgetBytes && _pictures.length > 1) {
      final first = _pictures.keys.first;
      final dropped = _pictures.remove(first)!;
      _bytes -= bytesOf(dropped);
      dropped.dispose();
    }
  }

  /// Drops every picture (memory pressure, another preset).
  void clear() {
    for (final image in _pictures.values) {
      image.dispose();
    }
    _pictures.clear();
    _bytes = 0;
  }
}
