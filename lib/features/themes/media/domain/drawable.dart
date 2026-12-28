// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../definitions/definitions_model.dart';

// What the painter paints and how (plan media-painter, "The interface of the part"): typed
// values, no string specs. Pure Dart; colours are 32-bit ARGB integers.

bool _sameList<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Something the painter can paint: a shape or icon of path parts, a written text, or a paper
/// piece. Values with equality, so a finished picture is found again in the cache.
sealed class Drawable {
  const Drawable();
}

/// One part of a [DrawablePath]: an outline in the box's units as SVG path data (absolute
/// `M L C Q S Z`), filled, drawn as a line, or both.
final class PathPart {
  const PathPart(
    this.path, {
    this.fill = -1,
    this.line = -1,
    this.weight = 1,
    this.keepLine = false,
    this.lineInFillMedium = false,
  });

  final String path;

  /// The palette index of the fill and of the line; -1: none.
  final int fill, line;

  /// The line's weight, 1 being the medium's own.
  final double weight;

  /// Keep the line even where the medium draws filled shapes without outlines (the flag `x`).
  final bool keepLine;

  /// Draw the line as a thin stroke of the fill's medium (the flag `m`).
  final bool lineInFillMedium;

  @override
  bool operator ==(Object other) =>
      other is PathPart &&
      other.path == path &&
      other.fill == fill &&
      other.line == line &&
      other.weight == weight &&
      other.keepLine == keepLine &&
      other.lineInFillMedium == lineInFillMedium;

  @override
  int get hashCode =>
      Object.hash(path, fill, line, weight, keepLine, lineInFillMedium);
}

/// A shape, an icon or a logo: path parts in a box of [boxWidth] × [boxHeight] units (an icon's
/// box is 48). It is fitted into the place it gets, centred and keeping its proportions, or
/// stretched to fill it ([stretch]: an underline, a frame).
final class DrawablePath extends Drawable {
  const DrawablePath(
    this.parts, {
    this.boxWidth = 48,
    this.boxHeight = 48,
    this.stretch = false,
    this.logo = false,
  });

  final List<PathPart> parts;
  final double boxWidth, boxHeight;
  final bool stretch;

  /// A logo draws in within the logo's time limits instead of an icon's.
  final bool logo;

  @override
  bool operator ==(Object other) =>
      other is DrawablePath &&
      other.boxWidth == boxWidth &&
      other.boxHeight == boxHeight &&
      other.stretch == stretch &&
      other.logo == logo &&
      _sameList(other.parts, parts);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(parts), boxWidth, boxHeight, stretch, logo);
}

/// Where a written text sits in its place.
enum WritingAlign { start, centre, end }

/// How a written text takes its colours from the style's palette.
enum ColourBy { all, word, letter }

/// A text written by hand, stroke by stroke, in a pen font (design system section 5).
final class DrawableText extends Drawable {
  const DrawableText(
    this.text, {
    required this.penFont,
    this.size = 32,
    this.align = WritingAlign.start,
    this.fit = true,
    this.minFitScale = 0.62,
    this.colourBy = ColourBy.word,
  });

  final String text;

  /// The pen font's id (`assets/themes/strokes/<id>.json`).
  final String penFont;

  /// The letters' size in points at text scale 1.
  final double size;
  final WritingAlign align;

  /// Shrink the text to what its place allows: it stays on one line while it keeps at least
  /// [minFitScale] of its size and wraps below that; false: it only wraps.
  final bool fit;
  final double minFitScale;
  final ColourBy colourBy;

  @override
  bool operator ==(Object other) =>
      other is DrawableText &&
      other.text == text &&
      other.penFont == penFont &&
      other.size == size &&
      other.align == align &&
      other.fit == fit &&
      other.minFitScale == minFitScale &&
      other.colourBy == colourBy;

  @override
  int get hashCode =>
      Object.hash(text, penFont, size, align, fit, minFitScale, colourBy);
}

/// How a paper piece's edges were made.
enum PaperCut {
  /// Torn where [DrawablePaper.tornSides] says, straight elsewhere; torn edges show the sheet's
  /// white core.
  torn,

  /// Cut with scissors: straight runs with a small turn.
  scissors,

  /// A pull tab with a rounded grip at the end.
  tab,
}

/// A side of a paper piece.
enum PaperSide { top, end, bottom, start }

/// A piece of paper: torn or cut, in a colour, with its fibres and a soft shadow.
final class DrawablePaper extends Drawable {
  const DrawablePaper({
    this.cut = PaperCut.torn,
    this.tornSides = const {PaperSide.start, PaperSide.end},
    this.colour = 0xFFFFFDF6,
    this.shadow = 0.3,
    this.roughness = 3.2,
    this.inset = 7,
  });

  final PaperCut cut;
  final Set<PaperSide> tornSides;
  final int colour;

  /// The shadow's strength, 0 (none) to 1.
  final double shadow;

  /// How ragged a torn edge is, and how far the piece keeps from its place's edge, in points.
  final double roughness, inset;

  @override
  bool operator ==(Object other) =>
      other is DrawablePaper &&
      other.cut == cut &&
      other.colour == colour &&
      other.shadow == shadow &&
      other.roughness == roughness &&
      other.inset == inset &&
      other.tornSides.length == tornSides.length &&
      other.tornSides.containsAll(tornSides);

  @override
  int get hashCode => Object.hash(cut, colour, shadow, roughness, inset,
      Object.hashAllUnordered(tornSides));
}

/// How a [Drawable] is painted: the medium, the colours, the pen and the seed.
final class DrawStyle {
  const DrawStyle({
    required this.medium,
    required this.palette,
    required this.ink,
    this.penWidth = 3.8,
    this.twoPasses = false,
    required this.seed,
    this.looseLine,
    this.iconPace = 140,
  });

  /// The style of [preset] in [medium] (its own or its shaded one), with the preset's colours
  /// unless a [palette] is given (an icon form has its own).
  DrawStyle.of(LookPreset preset, this.medium,
      {required this.seed, List<int>? palette, this.looseLine})
      : palette = palette ?? preset.palette,
        ink = preset.ink,
        penWidth = preset.penWidth,
        twoPasses = preset.twoPasses,
        iconPace = preset.iconPace;

  final MediumDefinition medium;

  /// The colours a path part's index or a text's words pick from, ARGB.
  final List<int> palette;

  /// The colour when the palette has none for an index, ARGB.
  final int ink;

  /// The pen's width for written text at text scale 1, in points.
  final double penWidth;

  /// Written text goes over twice.
  final bool twoPasses;

  /// The same seed gives the same picture.
  final int seed;

  /// The colour of loose lines (a line part with palette index 0 and no fill) where the medium
  /// takes an outline from its fill (design system section 4: blue for coloured pencil); null:
  /// the part's own colour.
  final int? looseLine;

  /// How fast an icon draws in on a first visit, pixels a second (the preset's).
  final double iconPace;

  DrawStyle withSeed(int seed) => DrawStyle(
      medium: medium,
      palette: palette,
      ink: ink,
      penWidth: penWidth,
      twoPasses: twoPasses,
      seed: seed,
      looseLine: looseLine,
      iconPace: iconPace);

  @override
  bool operator ==(Object other) =>
      other is DrawStyle &&
      (identical(other.medium, medium) || other.medium.id == medium.id) &&
      other.ink == ink &&
      other.penWidth == penWidth &&
      other.twoPasses == twoPasses &&
      other.seed == seed &&
      other.looseLine == looseLine &&
      other.iconPace == iconPace &&
      _sameList(other.palette, palette);

  @override
  int get hashCode => Object.hash(medium.id, Object.hashAll(palette), ink,
      penWidth, twoPasses, seed, looseLine, iconPace);
}

/// Whether an element is simply there or draws in, and at which pace (design system section 6;
/// the pace rules of `definitions`).
enum DrawIn {
  /// Finished in the first frame.
  finished,

  /// Drawn in at the pace of a screen's first visit.
  first,

  /// Drawn in at the faster pace of later visits.
  later,
}
