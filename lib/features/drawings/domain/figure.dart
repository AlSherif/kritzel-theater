// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'background_plates.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'metadata.dart';
import 'tags.dart';

/// The role a figure starts with when it is placed in a stage set, and its vocabulary (ADR-0015
/// as amended 2026-12-11): the stage set's role is the only one a story uses; this default is
/// copied once, at placement. The scan's offline pre-sort sets it (later the AI scan), the family
/// changes it in the figure sheet. Stored as text through one mapping, so a value can be added.
enum DefaultRole {
  /// Stays where it is placed (a tree, a house): painted into the stage set's flat image unless
  /// it makes sounds.
  fixed,

  /// Moves in the action (a ball, a cake).
  movable,

  /// Plays along: a cast member that speaks.
  actor,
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

/// Whether a figure with [role] makes sounds when nobody chose otherwise: actors do, fixed and
/// movable figures don't (as in the stage set editor).
bool defaultMakesSounds(DefaultRole role) => role == DefaultRole.actor;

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
  /// Normalizes [name] ([normalizeName]) and [tags] ([normalizeTags]); [makesSounds] defaults
  /// to [defaultMakesSounds].
  Figure({
    required this.id,
    required this.drawing,
    required this.defaultRole,
    String? name,
    bool? makesSounds,
    this.orientation = FigureOrientation.sideRight,
    required this.box,
    required this.createdAt,
    Iterable<String> tags = const [],
    this.plate,
  })  : name = normalizeName(name),
        makesSounds = makesSounds ?? defaultMakesSounds(defaultRole),
        tags = normalizeTags(tags);

  final FigureId id;

  /// The drawing it was cut out of.
  final DrawingId drawing;

  /// The role it starts with when placed in a stage set (copied once; ADR-0015).
  final DefaultRole defaultRole;

  /// The family's name for it, or null while unnamed.
  final String? name;

  /// Whether it starts making sounds (speaking) when placed in a stage set.
  final bool makesSounds;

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
  /// A changed [defaultRole] without [makesSounds] sets [makesSounds] to its
  /// [defaultMakesSounds] (on for an actor, off otherwise), as in the stage set editor.
  Figure withChanges({
    DefaultRole? defaultRole,
    String? name,
    bool? makesSounds,
    FigureOrientation? orientation,
    Iterable<String>? tags,
  }) {
    final newRole = defaultRole ?? this.defaultRole;
    final keptSounds = newRole == this.defaultRole ? this.makesSounds : null;
    return Figure(
      id: id,
      drawing: drawing,
      defaultRole: newRole,
      name: name ?? this.name,
      makesSounds: makesSounds ?? keptSounds,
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
    required this.defaultRole,
    this.name,
    this.makesSounds,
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
  final DefaultRole defaultRole;
  final String? name;

  /// Null: the default ([defaultMakesSounds]).
  final bool? makesSounds;

  final FigureOrientation orientation;

  /// The cut's measured look (ADR-0014), if it was measured with the cut-out; null leaves the
  /// figure for the background measuring at the next start.
  final MeasuredLook? measured;
}
