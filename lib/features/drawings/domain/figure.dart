// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'ids.dart';

/// What a figure is used as.
enum FigureKind {
  /// An actor: can be cast in a story, enter, move and (if [Figure.canSpeak]) speak.
  character,

  /// A thing actors use or that appears in the action (a ball, a cake).
  prop,

  /// A background element (a tree, a house): only placed in scenery layouts.
  scenery;

  /// Whether a figure of this kind may be placed in a scenery layout.
  bool get canBeScenery => this != character;

  /// Whether a figure of this kind is painted out of its drawing for the actor-free backdrop
  /// (characters and props; scenery stays part of the backdrop).
  bool get isActor => this != scenery;
}

/// The side a figure looks to, as drawn.
enum FigureFacing { left, right }

/// Limits for figure data.
abstract final class FigureLimits {
  /// Longest name, in Unicode code points.
  static const maxNameLength = 40;
}

/// A name as stored: trimmed, empty → null, cut to [FigureLimits.maxNameLength] code points.
String? normalizeName(String? name) {
  final trimmed = name?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final runes = trimmed.runes;
  if (runes.length <= FigureLimits.maxNameLength) return trimmed;
  return String.fromCharCodes(runes.take(FigureLimits.maxNameLength)).trim();
}

/// The can-speak flag as stored: only characters can speak. A character without an explicit
/// choice can speak.
bool normalizeCanSpeak(FigureKind kind, bool? canSpeak) =>
    kind == FigureKind.character && (canSpeak ?? true);

/// An axis-aligned box in a drawing's pixels.
final class PixelBox {
  PixelBox({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  }) {
    if (x < 0 || y < 0) {
      throw ArgumentError('A box starts inside the drawing: ($x, $y)');
    }
    if (width <= 0 || height <= 0) {
      throw ArgumentError('A box has a positive size: $width × $height');
    }
  }

  final int x;
  final int y;
  final int width;
  final int height;

  /// Whether the box lies inside an image of [imageWidth] × [imageHeight] pixels.
  bool fitsIn(int imageWidth, int imageHeight) =>
      x + width <= imageWidth && y + height <= imageHeight;

  @override
  bool operator ==(Object other) =>
      other is PixelBox &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(x, y, width, height);

  @override
  String toString() => 'PixelBox($x, $y, $width × $height)';
}

/// A figure cut out of a drawing: its sprite and mask are stored next to it.
final class Figure {
  /// Normalizes [name] ([normalizeName]) and [canSpeak] ([normalizeCanSpeak]).
  Figure({
    required this.id,
    required this.drawing,
    required this.kind,
    String? name,
    bool? canSpeak,
    this.facing = FigureFacing.right,
    required this.box,
    required this.createdAt,
  })  : name = normalizeName(name),
        canSpeak = normalizeCanSpeak(kind, canSpeak);

  final FigureId id;

  /// The drawing it was cut out of.
  final DrawingId drawing;

  final FigureKind kind;

  /// The family's name for it, or null while unnamed.
  final String? name;

  /// Whether it can speak in a story. Always false for props and scenery.
  final bool canSpeak;

  final FigureFacing facing;

  /// Where it sits in [drawing], in the drawing's pixels; its sprite and mask have this size.
  final PixelBox box;

  final DateTime createdAt;

  /// This figure with the given fields changed. A [name] of `''` clears the name; null keeps it.
  ///
  /// Making a prop or scenery figure a character lets it speak unless [canSpeak] says otherwise
  /// (like a new character); making it a prop or scenery clears [canSpeak].
  Figure withChanges({
    FigureKind? kind,
    String? name,
    bool? canSpeak,
    FigureFacing? facing,
  }) {
    final newKind = kind ?? this.kind;
    final keptCanSpeak =
        this.kind == FigureKind.character ? this.canSpeak : null;
    return Figure(
      id: id,
      drawing: drawing,
      kind: newKind,
      name: name ?? this.name,
      canSpeak: canSpeak ?? keptCanSpeak,
      facing: facing ?? this.facing,
      box: box,
      createdAt: createdAt,
    );
  }
}

/// A figure to save for a drawing (see `DrawingLibrary.saveFigures`).
final class FigureDraft {
  FigureDraft({
    this.id,
    required this.spritePng,
    required this.maskPng,
    required this.box,
    required this.kind,
    this.name,
    this.canSpeak,
    this.facing = FigureFacing.right,
  });

  /// The id of an existing figure of the same drawing to keep, or null for a new figure.
  final FigureId? id;

  /// The cut-out figure: an RGBA PNG of [box]'s size.
  final Uint8List spritePng;

  /// The figure's mask: an 8-bit alpha PNG of [box]'s size.
  final Uint8List maskPng;

  final PixelBox box;
  final FigureKind kind;
  final String? name;

  /// Null: the default (characters can speak).
  final bool? canSpeak;

  final FigureFacing facing;
}
