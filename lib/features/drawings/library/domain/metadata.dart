// SPDX-License-Identifier: AGPL-3.0-or-later

/// Metadata of figures and drawings (ADR-0014): what the app knows to describe them, apart from
/// their fields (name, default role, orientation: the app acts on those) and the family's tags
/// (organising). No app rule acts on metadata. It holds no image data.
library;

import 'package:kritzel_theater/features/resources/resources.dart' show TagSet;

import 'description_vocabulary.dart' show NormRect, SizeClass;
import 'drawing_analysis.dart' show DrawingFindings, FigureFinding, PartFinding;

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

/// Who wrote a description first.
enum DescriptionSource { ai, family }

/// The fields of a [FigureDescription] (for the family's marks, [FigureDescription.editedByFamily]).
enum FigureDescriptionField { what, summary, sizeClass, tags, colours, parts }

/// The fields of a [DrawingDescription] (for the family's marks).
enum DrawingDescriptionField { title, summary, tags, stageSetTitle, setting }

/// Fields of a stored description that this version doesn't know (written by a newer app),
/// kept as they were and written back unchanged (ADR-0026, rule 2). Never compared: no app rule
/// acts on them.
typedef UnknownFields = Map<String, Object?>;

/// What a figure shows, as the M3 AI scan (ADR-0017) or the family describes it; all optional.
/// Texts ([what], [summary]) are in the language of the scan; [tags] are stored in English
/// (fixed-list ids and open words as the scan returns them, owner 2026-12-16); [parts] and
/// [mouth] stay empty until the parts request (plan figure-parts, plan mouths) fills them.
final class FigureDescription {
  FigureDescription({
    this.what,
    this.summary,
    this.sizeClass,
    TagSet? tags,
    List<ColourWord> colours = const [],
    List<PartFinding> parts = const [],
    this.mouth,
    required this.source,
    Set<FigureDescriptionField> editedByFamily = const {},
    UnknownFields unknown = const {},
  })  : tags = tags ?? TagSet.empty,
        colours = List.unmodifiable(colours),
        parts = List.unmodifiable(parts),
        editedByFamily = Set.unmodifiable(editedByFamily),
        unknown = Map.unmodifiable(unknown);

  /// The description the AI scan gives for [finding].
  factory FigureDescription.of(FigureFinding finding) => FigureDescription(
        what: finding.what,
        summary: finding.summary,
        sizeClass: finding.sizeClass,
        tags: finding.tags,
        colours: finding.colours,
        source: DescriptionSource.ai,
      );

  final String? what;
  final String? summary;

  /// How big it is in its own world (a starting scale on stage).
  final SizeClass? sizeClass;
  final TagSet tags;
  final List<ColourWord> colours;

  /// Its movable parts, with boxes and attach points in 0..1 of the figure's sprite.
  final List<PartFinding> parts;

  /// Its drawn mouth in 0..1 of the figure's sprite (plan mouths): part of the
  /// [FigureDescriptionField.parts] field, under the same rules (the family's value wins, undo).
  final NormRect? mouth;
  final DescriptionSource source;

  /// The fields the family changed (a later scan keeps the family's words in these).
  final Set<FigureDescriptionField> editedByFamily;

  /// Fields a newer app wrote that this version doesn't know (ADR-0026).
  final UnknownFields unknown;

  /// Whether [field] holds a value.
  bool has(FigureDescriptionField field) => switch (field) {
        FigureDescriptionField.what => what != null,
        FigureDescriptionField.summary => summary != null,
        FigureDescriptionField.sizeClass => sizeClass != null,
        FigureDescriptionField.tags => !tags.isEmpty,
        FigureDescriptionField.colours => colours.isNotEmpty,
        FigureDescriptionField.parts => parts.isNotEmpty || mouth != null,
      };

  /// This description with the fields of [other] that hold a value and that the family hasn't
  /// changed here; the family's marks and the source stay.
  FigureDescription mergedWith(FigureDescription other) {
    bool take(FigureDescriptionField f) =>
        other.has(f) && !editedByFamily.contains(f);
    return FigureDescription(
      what: take(FigureDescriptionField.what) ? other.what : what,
      summary: take(FigureDescriptionField.summary) ? other.summary : summary,
      sizeClass:
          take(FigureDescriptionField.sizeClass) ? other.sizeClass : sizeClass,
      tags: take(FigureDescriptionField.tags) ? other.tags : tags,
      colours: take(FigureDescriptionField.colours) ? other.colours : colours,
      parts: take(FigureDescriptionField.parts) ? other.parts : parts,
      mouth: take(FigureDescriptionField.parts) ? other.mouth : mouth,
      source: source,
      editedByFamily: editedByFamily,
      unknown: unknown,
    );
  }

  /// The fields whose value differs from [other]'s.
  Set<FigureDescriptionField> changedFields(FigureDescription other) => {
        if (other.what != what) FigureDescriptionField.what,
        if (other.summary != summary) FigureDescriptionField.summary,
        if (other.sizeClass != sizeClass) FigureDescriptionField.sizeClass,
        if (!_sameList(other.tags.prefixed, tags.prefixed))
          FigureDescriptionField.tags,
        if (!_sameList(other.colours, colours)) FigureDescriptionField.colours,
        if (!_sameParts(other.parts, parts) || other.mouth != mouth)
          FigureDescriptionField.parts,
      };

  /// Whether [field] holds the same value here and in [other] (null: a description with every
  /// field empty).
  bool sameField(FigureDescriptionField field, FigureDescription? other) =>
      !changedFields(other ?? FigureDescription(source: source))
          .contains(field);

  /// This description with the value of [field] taken from [other] (null: empty); the other
  /// fields, the family's marks and the source stay.
  FigureDescription withFieldFrom(
      FigureDescriptionField field, FigureDescription? other) {
    T pick<T>(FigureDescriptionField f, T mine, T? theirs, T empty) =>
        f == field ? (theirs ?? empty) : mine;
    return FigureDescription(
      what: field == FigureDescriptionField.what ? other?.what : what,
      summary:
          field == FigureDescriptionField.summary ? other?.summary : summary,
      sizeClass: field == FigureDescriptionField.sizeClass
          ? other?.sizeClass
          : sizeClass,
      tags: pick(FigureDescriptionField.tags, tags, other?.tags, TagSet.empty),
      colours: pick(FigureDescriptionField.colours, colours, other?.colours,
          const <ColourWord>[]),
      parts: pick(FigureDescriptionField.parts, parts, other?.parts,
          const <PartFinding>[]),
      mouth: field == FigureDescriptionField.parts ? other?.mouth : mouth,
      source: source,
      editedByFamily: editedByFamily,
      unknown: unknown,
    );
  }

  /// This description with [editedByFamily] and [source] replaced.
  FigureDescription copyWith(
          {Set<FigureDescriptionField>? editedByFamily,
          DescriptionSource? source}) =>
      FigureDescription(
        what: what,
        summary: summary,
        sizeClass: sizeClass,
        tags: tags,
        colours: colours,
        parts: parts,
        mouth: mouth,
        source: source ?? this.source,
        editedByFamily: editedByFamily ?? this.editedByFamily,
        unknown: unknown,
      );

  @override
  bool operator ==(Object other) =>
      other is FigureDescription &&
      other.what == what &&
      other.summary == summary &&
      other.sizeClass == sizeClass &&
      _sameList(other.tags.prefixed, tags.prefixed) &&
      _sameList(other.colours, colours) &&
      _sameParts(other.parts, parts) &&
      other.mouth == mouth &&
      other.source == source &&
      other.editedByFamily.length == editedByFamily.length &&
      other.editedByFamily.containsAll(editedByFamily);

  @override
  int get hashCode => Object.hash(what, summary, sizeClass,
      Object.hashAll(tags.prefixed), Object.hashAll(colours), source);
}

/// What a drawing shows, as the M3 AI scan or the family describes it; all optional. Texts in
/// the language of the scan, [tags] in English (like [FigureDescription]).
final class DrawingDescription {
  DrawingDescription({
    this.title,
    this.summary,
    TagSet? tags,
    this.stageSetTitle,
    this.setting,
    required this.source,
    Set<DrawingDescriptionField> editedByFamily = const {},
    UnknownFields unknown = const {},
  })  : tags = tags ?? TagSet.empty,
        editedByFamily = Set.unmodifiable(editedByFamily),
        unknown = Map.unmodifiable(unknown);

  /// The description the AI scan gives for [findings].
  factory DrawingDescription.of(DrawingFindings findings) => DrawingDescription(
        title: findings.title,
        summary: findings.summary,
        tags: findings.tags,
        stageSetTitle: findings.stageSetTitle,
        setting: findings.setting,
        source: DescriptionSource.ai,
      );

  final String? title;
  final String? summary;
  final TagSet tags;

  /// A suggested title for a stage set made from it.
  final String? stageSetTitle;

  /// Where it takes place ("a meadow under a rainbow").
  final String? setting;
  final DescriptionSource source;

  /// The fields the family changed (a later scan keeps the family's words in these).
  final Set<DrawingDescriptionField> editedByFamily;

  /// Fields a newer app wrote that this version doesn't know (ADR-0026).
  final UnknownFields unknown;

  /// Whether [field] holds a value.
  bool has(DrawingDescriptionField field) => switch (field) {
        DrawingDescriptionField.title => title != null,
        DrawingDescriptionField.summary => summary != null,
        DrawingDescriptionField.tags => !tags.isEmpty,
        DrawingDescriptionField.stageSetTitle => stageSetTitle != null,
        DrawingDescriptionField.setting => setting != null,
      };

  /// This description with the fields of [other] that hold a value and that the family hasn't
  /// changed here; the family's marks and the source stay.
  DrawingDescription mergedWith(DrawingDescription other) {
    bool take(DrawingDescriptionField f) =>
        other.has(f) && !editedByFamily.contains(f);
    return DrawingDescription(
      title: take(DrawingDescriptionField.title) ? other.title : title,
      summary: take(DrawingDescriptionField.summary) ? other.summary : summary,
      tags: take(DrawingDescriptionField.tags) ? other.tags : tags,
      stageSetTitle: take(DrawingDescriptionField.stageSetTitle)
          ? other.stageSetTitle
          : stageSetTitle,
      setting: take(DrawingDescriptionField.setting) ? other.setting : setting,
      source: source,
      editedByFamily: editedByFamily,
      unknown: unknown,
    );
  }

  /// The fields whose value differs from [other]'s.
  Set<DrawingDescriptionField> changedFields(DrawingDescription other) => {
        if (other.title != title) DrawingDescriptionField.title,
        if (other.summary != summary) DrawingDescriptionField.summary,
        if (!_sameList(other.tags.prefixed, tags.prefixed))
          DrawingDescriptionField.tags,
        if (other.stageSetTitle != stageSetTitle)
          DrawingDescriptionField.stageSetTitle,
        if (other.setting != setting) DrawingDescriptionField.setting,
      };

  /// Whether [field] holds the same value here and in [other] (null: a description with every
  /// field empty).
  bool sameField(DrawingDescriptionField field, DrawingDescription? other) =>
      !changedFields(other ?? DrawingDescription(source: source))
          .contains(field);

  /// This description with the value of [field] taken from [other] (null: empty); the other
  /// fields, the family's marks and the source stay.
  DrawingDescription withFieldFrom(
          DrawingDescriptionField field, DrawingDescription? other) =>
      DrawingDescription(
        title: field == DrawingDescriptionField.title ? other?.title : title,
        summary:
            field == DrawingDescriptionField.summary ? other?.summary : summary,
        tags: field == DrawingDescriptionField.tags
            ? (other?.tags ?? TagSet.empty)
            : tags,
        stageSetTitle: field == DrawingDescriptionField.stageSetTitle
            ? other?.stageSetTitle
            : stageSetTitle,
        setting:
            field == DrawingDescriptionField.setting ? other?.setting : setting,
        source: source,
        editedByFamily: editedByFamily,
        unknown: unknown,
      );

  /// This description with [editedByFamily] and [source] replaced.
  DrawingDescription copyWith(
          {Set<DrawingDescriptionField>? editedByFamily,
          DescriptionSource? source}) =>
      DrawingDescription(
        title: title,
        summary: summary,
        tags: tags,
        stageSetTitle: stageSetTitle,
        setting: setting,
        source: source ?? this.source,
        editedByFamily: editedByFamily ?? this.editedByFamily,
        unknown: unknown,
      );

  @override
  bool operator ==(Object other) =>
      other is DrawingDescription &&
      other.title == title &&
      other.summary == summary &&
      _sameList(other.tags.prefixed, tags.prefixed) &&
      other.stageSetTitle == stageSetTitle &&
      other.setting == setting &&
      other.source == source &&
      other.editedByFamily.length == editedByFamily.length &&
      other.editedByFamily.containsAll(editedByFamily);

  @override
  int get hashCode => Object.hash(title, summary, Object.hashAll(tags.prefixed),
      stageSetTitle, setting, source);
}

/// A figure's metadata: its [measured] look (null until measured) and its [description] (null
/// until the AI scan or the family writes one).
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

bool _sameParts(List<PartFinding> a, List<PartFinding> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    final (p, q) = (a[i], b[i]);
    if (p.label != q.label ||
        p.summary != q.summary ||
        p.box != q.box ||
        p.attach != q.attach ||
        p.attachedTo != q.attachedTo ||
        p.link != q.link) {
      return false;
    }
  }
  return true;
}
