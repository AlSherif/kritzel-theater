// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'figure.dart';
import 'figure_orientation.dart';
import 'metadata.dart';

/// The AI scan of a drawing (ADR-0017): one request per straightened drawing returns a rough box
/// and descriptive findings per figure; a separate request lists the parts of one cut-out
/// figure. The cut itself stays on the device: no mask ever comes from the AI.
///
/// Implemented in `data/ai/` on `ai_access`'s gateway; this file stays pure Dart.
abstract interface class DrawingAnalyzer {
  /// Scans [input]. Throws an [AnalysisFailure].
  Future<DrawingAnalysis> analyze(AnalysisInput input);

  /// What [analyze] would cost; null when it can't be estimated now (offline, not connected,
  /// no consent yet).
  Future<AnalysisCost?> estimate(AnalysisInput input);

  /// Lists the parts of the one figure in [input]. Throws an [AnalysisFailure].
  Future<FigureParts> findParts(PartsInput input);

  /// What [findParts] would cost; null when it can't be estimated now.
  Future<AnalysisCost?> estimateParts(PartsInput input);
}

/// The languages the AI writes names, summaries and tag words in.
const analysisLanguages = {'de', 'en'};

/// Limits of the scan's and the parts request's answers (the JSON schemas use them as
/// `maxLength` and `maxItems`; the parsers apply them again).
abstract final class AnalysisLimits {
  /// Most figures in one scan.
  static const maxFigures = 24;

  /// Most parts of one figure.
  static const maxParts = 8;

  /// Most words per tag category.
  static const maxWordsPerCategory = 6;

  /// Longest tag word, in user-perceived characters.
  static const maxTagWordLength = 30;

  /// Longest figure name (as [FigureLimits.maxNameLength]).
  static const maxNameLength = FigureLimits.maxNameLength;

  /// Longest "what it is" of a figure.
  static const maxWhatLength = 40;

  /// Longest description of a figure or a drawing.
  static const maxSummaryLength = 300;

  /// Longest drawing or stage set title.
  static const maxTitleLength = 60;

  /// Longest stage setting ("a meadow under a rainbow").
  static const maxSettingLength = 150;

  /// Most main colours of a figure.
  static const maxColours = 3;

  /// Longest part label.
  static const maxPartLabelLength = 30;

  /// Longest part description.
  static const maxPartSummaryLength = 150;

  /// A box thinner than this share of the image's side (either side) is no box.
  static const minBoxSide = 0.01;
}

/// A box in 0..1 of the analysed image: left [x0], top [y0], right [x1], bottom [y1] (the
/// convention of `test/fixtures/drawings/real/expected.json`).
final class NormRect {
  NormRect(this.x0, this.y0, this.x1, this.y1) {
    for (final v in [x0, y0, x1, y1]) {
      if (!(v >= 0 && v <= 1)) {
        throw ArgumentError('A box lies in 0..1: [$x0, $y0, $x1, $y1]');
      }
    }
    if (x1 <= x0 || y1 <= y0) {
      throw ArgumentError('A box has a positive size: [$x0, $y0, $x1, $y1]');
    }
  }

  /// The box an answer meant: each value clamped to 0..1, inverted corners swapped; null when it
  /// is thinner than [minSide] on either side (or a value is not a number).
  static NormRect? sanitized(double a, double b, double c, double d,
      {double minSide = AnalysisLimits.minBoxSide}) {
    if (![a, b, c, d].every((v) => v.isFinite)) return null;
    double clamp(double v) => v.clamp(0.0, 1.0);
    final x0 = clamp(math.min(a, c)), x1 = clamp(math.max(a, c));
    final y0 = clamp(math.min(b, d)), y1 = clamp(math.max(b, d));
    if (x1 - x0 < minSide || y1 - y0 < minSide) return null;
    return NormRect(x0, y0, x1, y1);
  }

  final double x0;
  final double y0;
  final double x1;
  final double y1;

  double get width => x1 - x0;
  double get height => y1 - y0;
  double get area => width * height;

  /// Intersection over union with [other] (0 when they don't overlap).
  double iou(NormRect other) {
    final w = math.min(x1, other.x1) - math.max(x0, other.x0);
    final h = math.min(y1, other.y1) - math.max(y0, other.y0);
    if (w <= 0 || h <= 0) return 0;
    final inter = w * h;
    return inter / (area + other.area - inter);
  }

  /// The box in the pixels of a [width] × [height] image: rounded outwards, at least one pixel,
  /// inside the image.
  PixelBox toPixels(int width, int height) {
    final left = (x0 * width).floor().clamp(0, width - 1);
    final top = (y0 * height).floor().clamp(0, height - 1);
    final right = (x1 * width).ceil().clamp(left + 1, width);
    final bottom = (y1 * height).ceil().clamp(top + 1, height);
    return PixelBox(x: left, y: top, width: right - left, height: bottom - top);
  }

  /// `[x0, y0, x1, y1]`.
  List<double> toList() => [x0, y0, x1, y1];

  @override
  bool operator ==(Object other) =>
      other is NormRect &&
      other.x0 == x0 &&
      other.y0 == y0 &&
      other.x1 == x1 &&
      other.y1 == y1;

  @override
  int get hashCode => Object.hash(x0, y0, x1, y1);

  @override
  String toString() => 'NormRect($x0, $y0, $x1, $y1)';
}

/// A point in 0..1 of the analysed image: [x] from the left, [y] from the top.
final class NormPoint {
  NormPoint(this.x, this.y) {
    if (!(x >= 0 && x <= 1 && y >= 0 && y <= 1)) {
      throw ArgumentError('A point lies in 0..1: [$x, $y]');
    }
  }

  /// The point an answer meant, clamped to 0..1; null when a value is not a number.
  static NormPoint? sanitized(double x, double y) => x.isFinite && y.isFinite
      ? NormPoint(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0))
      : null;

  final double x;
  final double y;

  /// `[x, y]`.
  List<double> toList() => [x, y];

  @override
  bool operator ==(Object other) =>
      other is NormPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'NormPoint($x, $y)';
}

/// How big a thing is in its own world, as a starting scale on stage: a mouse is smaller than a
/// house even when both are drawn the same size.
enum SizeClass { tiny, small, medium, large, huge }

/// The categories of the AI's descriptive tags. Their ids are fixed English keys (shown
/// localized); the words are in the scan's language. Shown as `category:word`.
enum TagCategory {
  /// What kind of thing a figure is (animal, person, plant, vehicle, …).
  kind,

  /// Its shape (round, tall, long, …).
  form,

  /// How it is drawn or how it looks (elegant, wild, cute, …); figure and drawing.
  style,

  /// The feeling it gives (cheerful, sinister, calm, …); figure and drawing.
  mood,

  /// Personality, actors only (brave, shy, cheeky, …).
  character,

  /// How it stands or moves (standing, flying, sitting, …).
  pose,

  /// What a drawing is about (family, animals, princesses, …).
  theme,

  /// Where a drawing takes place (meadow, zoo, bedroom, …).
  setting,

  /// How a drawing was made (pencil, paint, felt pen, …).
  technique;

  /// The categories of a figure's tags.
  static const figureCategories = [kind, form, style, mood, character, pose];

  /// The categories of a drawing's tags.
  static const drawingCategories = [theme, setting, style, mood, technique];

  /// The category with the id [id]; null for an unknown one.
  static TagCategory? byId(String id) {
    for (final category in values) {
      if (category.name == id) return category;
    }
    return null;
  }
}

/// Descriptive tags by category, each list normalized: words trimmed with inner whitespace
/// collapsed, empty ones and ones longer than [AnalysisLimits.maxTagWordLength] characters
/// dropped (a cut word says something else), duplicates (case-insensitively) removed with the
/// first spelling kept, at most [AnalysisLimits.maxWordsPerCategory] words in answer order;
/// categories without words are left out.
final class TagSet {
  TagSet(Map<TagCategory, Iterable<String>> words)
      : words = Map.unmodifiable({
          for (final MapEntry(:key, :value) in words.entries)
            if (_normalized(value) case final list when list.isNotEmpty)
              key: list,
        });

  /// No tags.
  static final empty = TagSet(const {});

  /// The tags of [prefixed] (`style:elegant`); entries without a known category are dropped.
  factory TagSet.fromPrefixed(Iterable<String> prefixed) {
    final words = <TagCategory, List<String>>{};
    for (final tag in prefixed) {
      final colon = tag.indexOf(':');
      if (colon <= 0) continue;
      final category = TagCategory.byId(tag.substring(0, colon).trim());
      if (category == null) continue;
      (words[category] ??= []).add(tag.substring(colon + 1));
    }
    return TagSet(words);
  }

  final Map<TagCategory, List<String>> words;

  bool get isEmpty => words.isEmpty;

  /// Every tag as `category:word`, by category in [TagCategory] order, words in answer order.
  List<String> get prefixed => [
        for (final category in TagCategory.values)
          for (final word in words[category] ?? const <String>[])
            '${category.name}:$word',
      ];

  static List<String> _normalized(Iterable<String> words) {
    final seen = <String>{};
    final kept = <String>[];
    for (final word in words) {
      final collapsed = word.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (collapsed.isEmpty ||
          collapsed.runes.length > AnalysisLimits.maxTagWordLength) {
        continue;
      }
      if (!seen.add(collapsed.toLowerCase())) continue;
      kept.add(collapsed);
      if (kept.length == AnalysisLimits.maxWordsPerCategory) break;
    }
    return List.unmodifiable(kept);
  }

  @override
  String toString() => 'TagSet($prefixed)';
}

/// What a scan or a parts request would cost, in USD: the input alone ([minUsd]) up to the full
/// output cap ([maxUsd]).
final class AnalysisCost {
  const AnalysisCost({required this.minUsd, required this.maxUsd});

  final double minUsd;
  final double maxUsd;
}

void _checkImage(Uint8List bytes, int width, int height, String language) {
  if (bytes.isEmpty) throw ArgumentError('No image');
  if (width <= 0 || height <= 0) {
    throw ArgumentError('An image has a positive size: $width × $height');
  }
  if (!analysisLanguages.contains(language)) {
    throw ArgumentError.value(language, 'language', 'must be de or en');
  }
}

/// What a scan gets: the stored straightened drawing ([jpeg], [width] × [height] pixels) and
/// the app's language at scan time ('de' or 'en').
final class AnalysisInput {
  AnalysisInput(
      {required this.jpeg,
      required this.width,
      required this.height,
      required this.language}) {
    _checkImage(jpeg, width, height, language);
  }

  final Uint8List jpeg;
  final int width;
  final int height;
  final String language;
}

/// What the scan found in one drawing. [formatVersion] is the scan format's version, stored
/// with the result; [model] the model that answered and [costUsd] what it charged, when known.
final class DrawingAnalysis {
  DrawingAnalysis({
    required this.formatVersion,
    required this.model,
    this.costUsd,
    required this.language,
    required this.drawing,
    required List<FigureFinding> figures,
  }) : figures = List.unmodifiable(figures);

  final int formatVersion;
  final String model;
  final double? costUsd;
  final String language;
  final DrawingFindings drawing;
  final List<FigureFinding> figures;
}

/// What the scan says about the drawing as a whole.
final class DrawingFindings {
  DrawingFindings(
      {this.title,
      this.summary,
      TagSet? tags,
      this.stageSetTitle,
      this.setting})
      : tags = tags ?? TagSet.empty;

  final String? title;

  /// A short description (it flows into stories later).
  final String? summary;
  final TagSet tags;

  /// A suggested title for a stage set made from this drawing.
  final String? stageSetTitle;

  /// Where it takes place ("a meadow under a rainbow").
  final String? setting;
}

/// One figure the scan found: its rough [box] (a seed for the local cut) and what it is.
/// Every field but the box may be missing.
final class FigureFinding {
  FigureFinding({
    required this.box,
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
  })  : tags = tags ?? TagSet.empty,
        colours = List.unmodifiable(colours);

  final NormRect box;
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
}

/// What the parts request gets: one figure cut out of the straightened drawing ([image]: its
/// sprite, PNG with transparency or an opaque JPEG, [width] × [height] pixels; transparent
/// pixels are sent as white), the app's language and, when known, the figure's [name] and
/// [what] it is.
final class PartsInput {
  PartsInput({
    required this.image,
    required this.width,
    required this.height,
    required this.language,
    this.name,
    this.what,
  }) {
    _checkImage(image, width, height, language);
  }

  final Uint8List image;
  final int width;
  final int height;
  final String language;
  final String? name;
  final String? what;
}

/// The parts of one figure. [formatVersion] is the parts format's version, stored with the
/// result.
final class FigureParts {
  FigureParts({
    required this.formatVersion,
    required this.model,
    this.costUsd,
    required this.language,
    required List<PartFinding> parts,
  }) : parts = List.unmodifiable(parts);

  final int formatVersion;
  final String model;
  final double? costUsd;
  final String language;
  final List<PartFinding> parts;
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

/// One part of a figure: a part that could move on its own or be taken off or swapped.
final class PartFinding {
  PartFinding({
    required this.label,
    this.summary,
    required this.box,
    this.attach,
    this.attachedTo,
    this.link,
  });

  final String label;
  final String? summary;

  /// In 0..1 of the figure image that was sent.
  final NormRect box;

  /// Where the part joins what it is attached to, in 0..1 of the figure image.
  final NormPoint? attach;

  /// The index of the part it is attached to in the list; null = the figure's body.
  final int? attachedTo;
  final PartLink? link;
}

/// Why a scan or a parts request failed. Nothing is retried automatically: each call may cost
/// money, so the screen offers "try again".
sealed class AnalysisFailure implements Exception {
  const AnalysisFailure();
}

/// No AI account is connected on this device.
final class AnalysisNotConnected extends AnalysisFailure {
  const AnalysisNotConnected();
}

/// The parent hasn't given the current consent: nothing was sent.
final class AnalysisNoConsent extends AnalysisFailure {
  const AnalysisNoConsent();
}

/// The provider doesn't accept the key: reconnect.
final class AnalysisInvalidKey extends AnalysisFailure {
  const AnalysisInvalidKey();
}

/// The key's limit or the account's credit is used up.
final class AnalysisNoCredit extends AnalysisFailure {
  const AnalysisNoCredit();
}

/// Too many requests: try again later.
final class AnalysisRateLimited extends AnalysisFailure {
  const AnalysisRateLimited();
}

/// No network.
final class AnalysisOffline extends AnalysisFailure {
  const AnalysisOffline();
}

/// The provider or the model is down, timed out or answered with an error.
final class AnalysisProviderUnavailable extends AnalysisFailure {
  const AnalysisProviderUnavailable();
}

/// The chosen model can't handle the request: choose another model.
final class AnalysisModelUnsupported extends AnalysisFailure {
  const AnalysisModelUnsupported();
}

/// The answer couldn't be read.
final class AnalysisInvalidOutput extends AnalysisFailure {
  const AnalysisInvalidOutput();
}
