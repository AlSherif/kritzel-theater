// SPDX-License-Identifier: AGPL-3.0-or-later

/// Metadata of figures and drawings (ADR-0014): what the app knows to describe them, apart from
/// their fields (name, suggested role, orientation: the app acts on those) and the family's tags
/// (organising). No app rule acts on metadata. It holds no image data.
library;

/// The version of the measuring rules ([MeasuredLook], [MeasuredDrawing]). Raise it when the
/// rules change: stored measurements of an older version are measured again in the background.
const measuredVersion = 1;

/// The colour words: a fixed list, localized only for display. They are the only colour text
/// metadata holds (later text input for the AI).
enum ColourWord {
  red,
  orange,
  yellow,
  green,
  blue,
  purple,
  pink,
  brown,
  black,
  grey,
  white,
}

/// One main colour of a figure or drawing: its colour ([argb], opaque), its [share] (0..1) of
/// the measured pixels and its [word].
final class ColourShare {
  ColourShare({required this.argb, required this.share, required this.word}) {
    if (share < 0 || share > 1) {
      throw ArgumentError.value(share, 'share', 'must be 0..1');
    }
  }

  final int argb;
  final double share;
  final ColourWord word;

  @override
  bool operator ==(Object other) =>
      other is ColourShare &&
      other.argb == argb &&
      other.share == share &&
      other.word == word;

  @override
  int get hashCode => Object.hash(argb, share, word);

  @override
  String toString() => 'ColourShare(${word.name}, '
      '0x${argb.toRadixString(16)}, ${share.toStringAsFixed(3)})';
}

/// At most this many main colours are kept.
const maxMainColours = 3;

void _checkColours(List<ColourShare> colours) {
  if (colours.length > maxMainColours) {
    throw ArgumentError.value(
        colours.length, 'colours', 'at most $maxMainColours');
  }
  final total = colours.fold<double>(0, (sum, c) => sum + c.share);
  if (total > 1 + 1e-9) {
    throw ArgumentError.value(total, 'colours', 'shares sum above 1');
  }
}

void _checkShare(double value, String name) {
  if (value.isNaN || value < 0 || value > 1) {
    throw ArgumentError.value(value, name, 'must be 0..1');
  }
}

void _checkBrightness(double value) {
  if (value.isNaN || value < 0 || value > 100) {
    throw ArgumentError.value(value, 'brightness', 'must be 0..100');
  }
}

/// A figure's measured look (on the device, recomputable): its main [colours] (largest share
/// first; near-paper pixels not counted), [brightness] (mean CIE L*, 0..100), [areaShare] (its
/// opaque area / the drawing's area) and [heightShare] (its box height / the drawing's height).
final class MeasuredLook {
  MeasuredLook({
    required List<ColourShare> colours,
    required this.brightness,
    required this.areaShare,
    required this.heightShare,
  }) : colours = List.unmodifiable(colours) {
    _checkColours(colours);
    _checkBrightness(brightness);
    _checkShare(areaShare, 'areaShare');
    _checkShare(heightShare, 'heightShare');
  }

  final List<ColourShare> colours;
  final double brightness;
  final double areaShare;
  final double heightShare;

  @override
  bool operator ==(Object other) =>
      other is MeasuredLook &&
      _sameList(other.colours, colours) &&
      other.brightness == brightness &&
      other.areaShare == areaShare &&
      other.heightShare == heightShare;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(colours), brightness, areaShare, heightShare);
}

/// A drawing's measurement: the main [colours] of its ink (strokes and paint), [brightness]
/// over the whole sheet (mean CIE L*), the paper's colour ([paperArgb]) and the share of ink
/// pixels ([inkShare]).
final class MeasuredDrawing {
  MeasuredDrawing({
    required List<ColourShare> colours,
    required this.brightness,
    required this.paperArgb,
    required this.inkShare,
  }) : colours = List.unmodifiable(colours) {
    _checkColours(colours);
    _checkBrightness(brightness);
    _checkShare(inkShare, 'inkShare');
  }

  final List<ColourShare> colours;
  final double brightness;
  final int paperArgb;
  final double inkShare;

  @override
  bool operator ==(Object other) =>
      other is MeasuredDrawing &&
      _sameList(other.colours, colours) &&
      other.brightness == brightness &&
      other.paperArgb == paperArgb &&
      other.inkShare == inkShare;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(colours), brightness, paperArgb, inkShare);
}

/// Who wrote a description.
enum DescriptionSource { ai, family }

/// What a figure shows, as the M3 AI scan or the family describes it; all optional. Declared
/// for M3, written by nothing yet. Part descriptions join here or in a section of their own
/// later (ADR-0014, hook).
final class FigureDescription {
  FigureDescription({
    this.what,
    this.category,
    List<String> attributes = const [],
    List<ColourWord> colours = const [],
    required this.source,
    this.editedByFamily = false,
  })  : attributes = List.unmodifiable(attributes),
        colours = List.unmodifiable(colours);

  final String? what;
  final String? category;
  final List<String> attributes;
  final List<ColourWord> colours;
  final DescriptionSource source;

  /// Whether the family changed what the AI wrote (a later scan keeps the family's words).
  final bool editedByFamily;

  @override
  bool operator ==(Object other) =>
      other is FigureDescription &&
      other.what == what &&
      other.category == category &&
      _sameList(other.attributes, attributes) &&
      _sameList(other.colours, colours) &&
      other.source == source &&
      other.editedByFamily == editedByFamily;

  @override
  int get hashCode => Object.hash(what, category, Object.hashAll(attributes),
      Object.hashAll(colours), source, editedByFamily);
}

/// What a drawing shows, as the M3 AI scan or the family describes it; all optional. Declared
/// for M3, written by nothing yet.
final class DrawingDescription {
  DrawingDescription({
    this.title,
    List<String> themes = const [],
    this.style,
    this.mood,
    required this.source,
    this.editedByFamily = false,
  }) : themes = List.unmodifiable(themes);

  final String? title;
  final List<String> themes;
  final String? style;
  final String? mood;
  final DescriptionSource source;
  final bool editedByFamily;

  @override
  bool operator ==(Object other) =>
      other is DrawingDescription &&
      other.title == title &&
      _sameList(other.themes, themes) &&
      other.style == style &&
      other.mood == mood &&
      other.source == source &&
      other.editedByFamily == editedByFamily;

  @override
  int get hashCode => Object.hash(
      title, Object.hashAll(themes), style, mood, source, editedByFamily);
}

/// A figure's metadata: its [measured] look (null until measured) and its [description] (null
/// until M3 or the family writes one).
final class FigureMetadata {
  const FigureMetadata({this.measured, this.description});

  final MeasuredLook? measured;
  final FigureDescription? description;
}

/// A drawing's metadata, like [FigureMetadata].
final class DrawingMetadata {
  const DrawingMetadata({this.measured, this.description});

  final MeasuredDrawing? measured;
  final DrawingDescription? description;
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
