// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

import 'description_vocabulary.dart';
import 'figure.dart';
import 'figure_orientation.dart';
import 'metadata.dart';

// The AI scan's results as the library keeps them (ADR-0017): what a scan found in a drawing
// and the parts of a figure, with the limits the requests ask for and the stores hold. The
// request side (the `DrawingAnalyzer` port, its inputs, costs and failures) is in
// `drawing_analyzer.dart`.

/// Limits of the scan and the parts request. The `asked…` limits are what the requests ask the
/// model for (in their instructions); an answer above them is kept as it is: nothing is cut or
/// dropped (owner, 2026-12-15). The only limit on an answer is the gateway's whole-answer check:
/// a string over the limit its store holds ([maxTextLength] for a name, a stage set title or a
/// setting) fails the whole answer (architecture review A3).
abstract final class AnalysisLimits {
  /// Figures the scan asks for at most.
  static const askedFigures = 24;

  /// Parts of one figure the parts request asks for at most.
  static const askedParts = 8;

  /// Words per tag category asked for at most.
  static const askedWordsPerCategory = 6;

  /// Tag word length asked for, in characters.
  static const askedTagWordLength = 30;

  /// Figure name length asked for (as long as the family may type, [FigureLimits.maxTypedNameLength]).
  static const askedNameLength = FigureLimits.maxTypedNameLength;

  /// Length of "what it is" asked for.
  static const askedWhatLength = 40;

  /// Length of a figure's or a drawing's description asked for.
  static const askedSummaryLength = 300;

  /// Length of a drawing or stage set title asked for.
  static const askedTitleLength = 60;

  /// Length of a stage setting ("a meadow under a rainbow") asked for.
  static const askedSettingLength = 150;

  /// Main colours of a figure asked for at most.
  static const askedColours = 3;

  /// Length of a part label asked for.
  static const askedPartLabelLength = 30;

  /// Length of a part description asked for.
  static const askedPartSummaryLength = 150;

  /// The longest name, stage set title or setting an analysis can hold, in Unicode code points:
  /// whatever stores them holds texts at least this long (a figure's name
  /// [FigureLimits.maxNameLength], a stage set's title and setting in `stories`), and the scan
  /// request gives it to the gateway as those fields' limit, so a longer answer fails instead of
  /// being cut (architecture review A3). The scan record and the descriptions have no limit.
  static const maxTextLength = 1000;

  /// A box thinner than this share of the image's side (either side) is no box.
  static const minBoxSide = 0.01;

  /// The shortest long side, in pixels of the stored drawing, of a figure whose parts are asked
  /// for: below it the evaluation saw invented parts (a crown on a tiny bird), so the app says
  /// so instead of sending (plan figure-parts; docs/evaluations/ai-scan.md, "Parts").
  static const minPartsLongSide = 200;
}

/// [parts] without the part at [index] (the family removes it): a part attached to it is
/// attached to what it was attached to, the other links follow the new places; everything else
/// of every part stays.
List<PartFinding> withoutPart(List<PartFinding> parts, int index) {
  RangeError.checkValidIndex(index, parts, 'index');
  final parentOfRemoved = parts[index].attachedTo;
  int? relinked(int? to) {
    if (to == null) return null;
    if (to == index) {
      return parentOfRemoved == null || parentOfRemoved == index
          ? null
          : relinked(parentOfRemoved);
    }
    return to > index ? to - 1 : to;
  }

  return [
    for (final (i, part) in parts.indexed)
      if (i != index)
        PartFinding(
          label: part.label,
          summary: part.summary,
          box: part.box,
          attach: part.attach,
          attachedTo: relinked(part.attachedTo),
          link: part.link,
          extras: part.extras,
        ),
  ];
}

/// Fields of an answer the parser couldn't map, with their values as the model wrote them (an
/// unknown word for a choice, a value of the wrong type, a field the format doesn't have, a box
/// that was clamped or unusable): kept, so nothing an answer said is lost (owner, 2026-12-15).
typedef AnswerExtras = Map<String, Object?>;

/// What the scan found in one drawing. [formatVersion] is the scan format's version, stored
/// with the result; [model] the model that answered and [costUsd] what it charged, when known.
/// [extras] holds the answer's top-level fields the parser didn't map (entries of `figures`
/// that weren't objects under `figures`). [unknown] holds the fields of a stored record that
/// this version doesn't know (a newer app's), written back unchanged (ADR-0026, rule 2; plan
/// glow-tags); the same on [DrawingFindings] and [FigureFinding].
final class DrawingAnalysis {
  DrawingAnalysis({
    required this.formatVersion,
    required this.model,
    this.costUsd,
    required this.language,
    required this.drawing,
    required List<FigureFinding> figures,
    AnswerExtras extras = const {},
    UnknownFields unknown = const {},
  })  : figures = List.unmodifiable(figures),
        extras = Map.unmodifiable(extras),
        unknown = Map.unmodifiable(unknown);

  final int formatVersion;
  final String model;
  final double? costUsd;
  final String language;
  final DrawingFindings drawing;
  final List<FigureFinding> figures;
  final AnswerExtras extras;
  final UnknownFields unknown;
}

/// What the scan says about the drawing as a whole.
final class DrawingFindings {
  DrawingFindings(
      {this.title,
      this.summary,
      TagSet? tags,
      this.stageSetTitle,
      this.setting,
      AnswerExtras extras = const {},
      UnknownFields unknown = const {}})
      : tags = tags ?? TagSet.empty,
        extras = Map.unmodifiable(extras),
        unknown = Map.unmodifiable(unknown);

  final String? title;

  /// A short description (it flows into stories later).
  final String? summary;
  final TagSet tags;

  /// A suggested title for a stage set made from this drawing.
  final String? stageSetTitle;

  /// Where it takes place ("a meadow under a rainbow").
  final String? setting;
  final AnswerExtras extras;
  final UnknownFields unknown;
}

/// One figure the scan found: its rough [box] (a seed for the local cut) and what it is. Every
/// field may be missing; a figure without a usable box is kept (its raw box in [extras]) and
/// matches no cut figure.
final class FigureFinding {
  FigureFinding({
    this.box,
    this.name,
    this.role,
    this.makesSounds,
    this.orientation,
    this.sizeClass,
    this.what,
    this.summary,
    TagSet? tags,
    List<ColourWord> colours = const [],
    this.sameAs,
    AnswerExtras extras = const {},
    UnknownFields unknown = const {},
  })  : tags = tags ?? TagSet.empty,
        colours = List.unmodifiable(colours),
        extras = Map.unmodifiable(extras),
        unknown = Map.unmodifiable(unknown);

  final NormRect? box;
  final String? name;

  /// The default role the scan suggests.
  final DefaultRole? role;
  final bool? makesSounds;
  final FigureOrientation? orientation;
  final SizeClass? sizeClass;

  /// What it is, in a few words ("rabbit", "princess with a crown").
  final String? what;
  final String? summary;
  final TagSet tags;
  final List<ColourWord> colours;

  /// Reserved, not filled yet: the index of the same character in an earlier photo of the scan
  /// session (the character link across photos; a spike in M4 decides how characters work).
  final int? sameAs;
  final AnswerExtras extras;
  final UnknownFields unknown;

  /// The light words of this finding ([TagCategory.lightsource]; plan glow-tags): what kind of light
  /// it is; empty for most findings.
  List<String> get lightWords =>
      tags.words[TagCategory.lightsource] ?? const [];

  /// The glow words of this finding ([TagCategory.glow]): `optional` and a colour hint.
  List<String> get glowWords => tags.words[TagCategory.glow] ?? const [];
}

/// The AI's new assessment of one figure (plan ask-the-ai-again): its cut-out sent on its own,
/// answered with the scan's figure fields except the box and the colours (they are measured on
/// the device). [finding] holds the answer as the parser kept it (its box and colours empty,
/// what it couldn't map in its extras); [formatVersion] is the assessment format's version,
/// stored with the result; [model] the model that answered and [costUsd] what it charged.
final class FigureAssessment {
  FigureAssessment({
    required this.formatVersion,
    required this.model,
    this.costUsd,
    required this.language,
    required this.finding,
  });

  final int formatVersion;
  final String model;
  final double? costUsd;
  final String language;
  final FigureFinding finding;

  /// The answer's fields the parser couldn't map ([FigureFinding.extras]).
  AnswerExtras get extras => finding.extras;
}

/// The parts of one figure. [formatVersion] is the parts format's version, stored with the
/// result; [extras] holds the answer's top-level fields the parser didn't map (entries of
/// `parts` that weren't objects under `parts`, a mouth box it couldn't use).
final class FigureParts {
  FigureParts({
    required this.formatVersion,
    required this.model,
    this.costUsd,
    required this.language,
    required List<PartFinding> parts,
    this.mouth,
    AnswerExtras extras = const {},
  })  : parts = List.unmodifiable(parts),
        extras = Map.unmodifiable(extras);

  final int formatVersion;
  final String model;
  final double? costUsd;
  final String language;
  final List<PartFinding> parts;

  /// The figure's drawn mouth (a mouth, a beak, a snout's mouth) in 0..1 of the figure image
  /// that was sent; null when none is drawn (parts format 2, plan mouths). Beside the parts, not
  /// one of them: a part has a joint and a parent, the mouth is a region the stage moves while
  /// the figure speaks.
  final NormRect? mouth;
  final AnswerExtras extras;
}

/// How a part is connected to what it is attached to.
enum PartLink {
  /// It moves around a joint (an arm, a tail, a wing).
  joint,

  /// It is held (a wand, a balloon).
  held,

  /// It is worn (a crown, a hat).
  worn,

  /// It is fixed (a wheel on a car, a chimney).
  fixed,
}

/// One part of a figure: a part that could move on its own or be taken off or swapped. Every
/// field may be missing; what the parser couldn't map (a raw box, a link to a missing part, an
/// unknown link word) is in [extras].
final class PartFinding {
  PartFinding({
    this.label,
    this.summary,
    this.box,
    this.attach,
    this.attachedTo,
    this.link,
    AnswerExtras extras = const {},
  }) : extras = Map.unmodifiable(extras);

  final String? label;
  final String? summary;

  /// In 0..1 of the figure image that was sent.
  final NormRect? box;

  /// Where the part joins what it is attached to, in 0..1 of the figure image.
  final NormPoint? attach;

  /// The index of the part it is attached to in the list; null = the figure's body.
  final int? attachedTo;
  final PartLink? link;
  final AnswerExtras extras;
}
