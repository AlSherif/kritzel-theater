// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'background_plates.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'metadata.dart';
import 'tags.dart';

/// What the family (later the AI scan) marks a figure as: a suggestion that sorts, pre-selects
/// and is input for the AI. It never limits where a figure is used; the story's script alone
/// decides who acts (ADR-0011). Stored as text through one mapping, so a value can be added.
enum SuggestedRole {
  /// An actor: suggested for a story's cast; may speak ([Figure.speaks]).
  actor,

  /// A thing actors use or that appears in the action (a ball, a cake).
  prop,

  /// A background element (a tree, a house).
  scenery;

  /// Whether a figure with this role is painted out of its drawing for the actor-free backdrop
  /// (actors and props; background elements stay part of the backdrop).
  bool get isActor => this != scenery;
}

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

/// The speech suggestion as stored: only a suggested actor speaks. An actor without an explicit
/// choice speaks.
bool normalizeSpeaks(SuggestedRole role, bool? speaks) =>
    role == SuggestedRole.actor && (speaks ?? true);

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
  /// Normalizes [name] ([normalizeName]), [speaks] ([normalizeSpeaks]) and [tags]
  /// ([normalizeTags]).
  Figure({
    required this.id,
    required this.drawing,
    required this.role,
    String? name,
    bool? speaks,
    this.orientation = FigureOrientation.sideRight,
    required this.box,
    required this.createdAt,
    Iterable<String> tags = const [],
    this.plate,
  })  : name = normalizeName(name),
        speaks = normalizeSpeaks(role, speaks),
        tags = normalizeTags(tags);

  final FigureId id;

  /// The drawing it was cut out of.
  final DrawingId drawing;

  /// What it is suggested as in a story; a story may still use it differently.
  final SuggestedRole role;

  /// The family's name for it, or null while unnamed.
  final String? name;

  /// The suggestion that it talks in a story. Always false unless [role] is
  /// [SuggestedRole.actor]; any cast member may still speak.
  final bool speaks;

  /// How it is drawn: its view and heading (ADR-0012).
  final FigureOrientation orientation;

  /// Where it sits in [drawing], in the drawing's pixels; its sprite and mask have this size.
  final PixelBox box;

  final DateTime createdAt;

  /// The family's tags for organising, sorted case-insensitively (see `tags.dart`).
  final List<String> tags;

  /// How it was made if it is a background plate (the whole drawing with figures painted out,
  /// an opaque JPEG sprite without a mask; ADR-0015); null for a cut-out.
  final PlateRecipe? plate;

  /// Whether it is a background plate ([plate]).
  bool get isPlate => plate != null;

  /// Whether it is its drawing's automatic background plate ([AllCutOutsRemoved]).
  bool get isAutomaticPlate => plate is AllCutOutsRemoved;

  /// This figure with the given fields changed. A [name] of `''` clears the name; null keeps it.
  ///
  /// Suggesting a prop or background element as an actor lets it speak unless [speaks] says
  /// otherwise (like a new actor); suggesting it as a prop or background element clears [speaks].
  Figure withChanges({
    SuggestedRole? role,
    String? name,
    bool? speaks,
    FigureOrientation? orientation,
    Iterable<String>? tags,
  }) {
    final newRole = role ?? this.role;
    final keptSpeaks = this.role == SuggestedRole.actor ? this.speaks : null;
    return Figure(
      id: id,
      drawing: drawing,
      role: newRole,
      name: name ?? this.name,
      speaks: speaks ?? keptSpeaks,
      orientation: orientation ?? this.orientation,
      box: box,
      createdAt: createdAt,
      tags: tags ?? this.tags,
      plate: plate,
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
    required this.role,
    this.name,
    this.speaks,
    this.orientation = FigureOrientation.sideRight,
    this.measured,
  });

  /// The id of an existing figure of the same drawing to keep, or null for a new figure.
  final FigureId? id;

  /// The cut-out figure: an RGBA PNG of [box]'s size.
  final Uint8List spritePng;

  /// The figure's mask: an 8-bit alpha PNG of [box]'s size.
  final Uint8List maskPng;

  final PixelBox box;
  final SuggestedRole role;
  final String? name;

  /// Null: the default (a suggested actor speaks).
  final bool? speaks;

  final FigureOrientation orientation;

  /// The cut's measured look (ADR-0014), if it was measured with the cut-out; null leaves the
  /// figure for the background measuring at the next start.
  final MeasuredLook? measured;
}
