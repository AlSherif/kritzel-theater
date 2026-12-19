// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:kritzel_theater/features/resources/resources.dart';

import 'background_plates.dart';
import 'figure_orientation.dart';
import 'ids.dart';
import 'metadata.dart';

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
  /// Longest name stored, in Unicode code points: a safe margin above any name the AI scan can
  /// return (`AnalysisLimits.maxTextLength`), so an AI name is never cut (owner, 2026-12-15).
  static const maxNameLength = 1000;

  /// Longest name the family types in a name field, in Unicode code points (a field showing a
  /// longer AI name allows that name's length).
  static const maxTypedNameLength = 40;
}

/// A figure field whose value the family or the AI scan may set (`DrawingLibrary.updateFigure`,
/// `applyAnalysis`). The library remembers which ones the family set itself: the AI never
/// overwrites those (owner, 2026-12-15).
enum FigureField { name, defaultRole, makesSounds, orientation }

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
    Set<FigureField> familyEdited = const {},
    this.foundByAi = false,
  })  : name = normalizeName(name),
        makesSounds = makesSounds ?? defaultMakesSounds(defaultRole),
        tags = normalizeTags(tags),
        familyEdited = Set.unmodifiable(familyEdited);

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

  /// The fields the family set itself (in the review, the figure sheet); the AI scan leaves
  /// them as they are.
  final Set<FigureField> familyEdited;

  /// Whether the review's cut assist cut it from the AI scan's box (plan scan-follow-ups): it
  /// records where the cut came from, not who named it, so it stays through every edit and the
  /// family can't set it.
  final bool foundByAi;

  /// Whether the AI scan named it: it has a name the family didn't set.
  bool get namedByAi =>
      name != null && !familyEdited.contains(FigureField.name);

  /// Whether it is a background plate ([plate]).
  bool get isPlate => plate != null;

  /// Whether it is its drawing's automatic background plate ([AllCutOutsRemoved]).
  bool get isAutomaticPlate => plate is AllCutOutsRemoved;

  /// This figure with the given fields changed. A [name] of `''` clears the name; null keeps it.
  ///
  /// A changed [defaultRole] without [makesSounds] sets [makesSounds] to its
  /// [defaultMakesSounds] (on for an actor, off otherwise), as in the stage set editor. With
  /// [byFamily], every field whose value changes is marked as set by the family
  /// ([familyEdited]).
  Figure withChanges({
    DefaultRole? defaultRole,
    String? name,
    bool? makesSounds,
    FigureOrientation? orientation,
    Iterable<String>? tags,
    bool byFamily = false,
  }) {
    final newRole = defaultRole ?? this.defaultRole;
    final keptSounds = newRole == this.defaultRole ? this.makesSounds : null;
    final changed = Figure(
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
      familyEdited: familyEdited,
      foundByAi: foundByAi,
    );
    if (!byFamily) return changed;
    return changed
        .withFamilyEdited({...familyEdited, ...changedFields(changed)});
  }

  /// The fields whose value differs between this figure and [other].
  Set<FigureField> changedFields(Figure other) => {
        if (other.name != name) FigureField.name,
        if (other.defaultRole != defaultRole) FigureField.defaultRole,
        if (other.makesSounds != makesSounds) FigureField.makesSounds,
        if (other.orientation != orientation) FigureField.orientation,
      };

  /// This figure with [fields] as the ones the family set.
  Figure withFamilyEdited(Set<FigureField> fields) => Figure(
        id: id,
        drawing: drawing,
        defaultRole: defaultRole,
        name: name,
        makesSounds: makesSounds,
        orientation: orientation,
        box: box,
        createdAt: createdAt,
        tags: tags,
        plate: plate,
        familyEdited: fields,
        foundByAi: foundByAi,
      );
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
    this.familyEdited = const {},
    this.foundByAi = false,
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

  /// The fields the family set itself in the review (a typed name, a picked orientation). A
  /// kept figure also keeps its marks and gets one for every field whose value changes.
  final Set<FigureField> familyEdited;

  /// Whether the cut assist made it from the AI scan's box ([Figure.foundByAi]). A kept figure
  /// keeps its mark either way.
  final bool foundByAi;
}
