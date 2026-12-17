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

/// Limits of the scan and the parts request. The `asked…` limits are what the requests ask the
/// model for (the JSON schemas' `maxLength` and `maxItems`); an answer above them is kept as it is:
/// nothing is cut or dropped (owner, 2026-12-15). The only limit on an answer is the gateway's
/// whole-answer check (a string over 500 user-perceived characters fails the whole answer,
/// owner 2026-12-14).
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

  /// The longest text an analysis can hold, in user-perceived characters: a safe margin above
  /// the gateway's 500 (which no answer passes). Not enforced here; whatever stores an analysis
  /// holds texts at least this long: the scan record and the descriptions have no limit, a
  /// figure's name holds [FigureLimits.maxNameLength] (plan ai-scan).
  static const maxTextLength = 1000;

  /// A box thinner than this share of the image's side (either side) is no box.
  static const minBoxSide = 0.01;

  /// The shortest long side, in pixels of the stored drawing, of a figure whose parts are asked
  /// for: below it the evaluation saw invented parts (a crown on a tiny bird), so the app says
  /// so instead of sending (plan figure-parts; docs/evaluations/ai-scan.md, "Parts").
  static const minPartsLongSide = 200;
}

/// Whether the parts of [figure] may be asked for: a cut-out (not a background plate) whose box
/// is at least [AnalysisLimits.minPartsLongSide] on its long side.
bool canFindParts(Figure figure) =>
    !figure.isPlate &&
    math.max(figure.box.width, figure.box.height) >=
        AnalysisLimits.minPartsLongSide;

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
/// localized). The words are stored in English, whatever the app's language (owner, 2026-12-16):
/// form, style, mood, character, pose and technique have a fixed word list ([fixedWords]: English
/// ids, shown localized); kind, theme and setting are open (English words). Shown as
/// `category:word`. Fixed from the evaluation of 2026-12-15 (docs/evaluations/ai-scan.md).
enum TagCategory {
  /// What kind of thing a figure is, general to specific (animal, cat; person, princess; …).
  kind,

  /// A figure's outline shape (round, long, angular, heart-shaped, …).
  form,

  /// A drawing's look beyond being a child's drawing (comic, detailed, scribbly, …). Not a
  /// figure category: per figure the models answered the drawing's technique or "child-like".
  style,

  /// The feeling it gives (cheerful, sinister, calm, …); figure and drawing.
  mood,

  /// Personality, actors only (brave, shy, cheeky, …).
  character,

  /// What a figure's body does (standing, flying, sitting, …); not its view.
  pose,

  /// What a drawing is about (family, animals, princesses, …).
  theme,

  /// Where a drawing takes place (meadow, zoo, bedroom, …).
  setting,

  /// How a drawing was made (pencil, paint, felt pen, …).
  technique;

  /// The categories of a figure's tags.
  static const figureCategories = [kind, form, mood, character, pose];

  /// The categories of a drawing's tags.
  static const drawingCategories = [theme, setting, style, mood, technique];

  /// The category with the id [id]; null for an unknown one.
  static TagCategory? byId(String id) {
    for (final category in values) {
      if (category.name == id) return category;
    }
    return null;
  }

  /// The fixed word list of this category (English ids, shown localized), or null for an open
  /// category (kind, theme, setting).
  List<String>? get fixedWords => _tagWords[this];

  /// The id of this category's fixed list that [word] names, written loosely ("Heart-shaped",
  /// "heart shaped" → `heart_shaped`); null for an open category or a word outside the list.
  String? fixedWordOf(String word) {
    final id = word.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
    return (fixedWords?.contains(id) ?? false) ? id : null;
  }
}

/// The fixed tag words (owner, 2026-12-16), built from the words the models answered in both
/// rounds of the AI scan evaluation (docs/evaluations/ai-scan.md, 1,357 figures): synonyms merged
/// into one child-friendly word, size and colour words left out (they have fields of their own),
/// a few common words added that a family would expect (sad, angry, scared; walking, jumping).
const _tagWords = <TagCategory, List<String>>{
  TagCategory.form: [
    'round', 'oval', 'long', 'thin', 'wide', 'angular', 'rectangular', //
    'square', 'triangular', 'pointed', 'jagged', 'curved', 'wavy',
    'heart_shaped', 'star_shaped', 'rayed', 'irregular',
  ],
  TagCategory.style: [
    'simple', 'cute', 'comic', 'manga', 'colourful', 'scribbly', 'sketchy', //
    'line_drawing', 'stick_figures', 'painterly', 'detailed', 'bold',
    'delicate', 'playful',
  ],
  TagCategory.mood: [
    'cheerful', 'calm', 'loving', 'friendly', 'cosy', 'cute', 'bright', //
    'surprised', 'curious', 'gentle', 'dreamy', 'sleepy', 'excited', 'proud',
    'mysterious', 'magical', 'funny', 'sad', 'angry', 'scared', 'neutral',
  ],
  TagCategory.character: [
    'friendly', 'kind', 'curious', 'cheerful', 'playful', 'funny', 'calm', //
    'gentle', 'lively', 'shy', 'brave', 'wise', 'cuddly', 'sleepy', 'proud',
    'cheeky', 'protective', 'strong', 'loyal', 'sociable', 'elegant',
    'grumpy',
  ],
  TagCategory.pose: [
    'standing', 'sitting', 'lying', 'sleeping', 'walking', 'running', //
    'jumping', 'flying', 'floating', 'swimming', 'hanging', 'crouching',
    'hiding', 'dancing', 'waving', 'arms_out', 'wings_spread', 'held',
    'growing',
  ],
  TagCategory.technique: [
    'pencil', 'coloured_pencil', 'felt_pen', 'crayon', 'watercolour', //
    'paint', 'finger_paint', 'ink', 'ballpoint_pen', 'chalk',
  ],
};

/// Descriptive tags by category. Each list is tidied without losing anything: words trimmed with
/// inner whitespace collapsed, empty ones left out, duplicates (case-insensitively) merged with the
/// first spelling kept, in answer order; categories without words are left out. Words of a
/// category the app doesn't know are kept in [extra] by the category's id (`''`: words without a
/// category); nothing is cut or dropped (owner, 2026-12-15).
final class TagSet {
  TagSet(Map<TagCategory, Iterable<String>> words,
      {Map<String, Iterable<String>> extra = const {}})
      : words = Map.unmodifiable({
          for (final MapEntry(:key, :value) in words.entries)
            if (_tidied(value) case final list when list.isNotEmpty) key: list,
        }),
        extra = Map.unmodifiable({
          for (final MapEntry(:key, :value) in extra.entries)
            if (_tidied(value) case final list when list.isNotEmpty) key: list,
        });

  /// No tags.
  static final empty = TagSet(const {});

  /// The tags of [prefixed] (`style:elegant`): known categories in [words], others in [extra],
  /// words without a prefix in `extra['']`.
  factory TagSet.fromPrefixed(Iterable<String> prefixed) {
    final words = <TagCategory, List<String>>{};
    final extra = <String, List<String>>{};
    for (final tag in prefixed) {
      final colon = tag.indexOf(':');
      final id = colon < 0 ? '' : tag.substring(0, colon).trim();
      final word = colon < 0 ? tag : tag.substring(colon + 1);
      final category = TagCategory.byId(id);
      if (category != null) {
        (words[category] ??= []).add(word);
      } else {
        (extra[id] ??= []).add(word);
      }
    }
    return TagSet(words, extra: extra);
  }

  final Map<TagCategory, List<String>> words;

  /// Words of categories the app doesn't know, by the category's id.
  final Map<String, List<String>> extra;

  bool get isEmpty => words.isEmpty && extra.isEmpty;

  /// Every tag as `category:word`: the known categories in [TagCategory] order, then [extra] in
  /// answer order (words without a category without a prefix); words in answer order.
  List<String> get prefixed => [
        for (final category in TagCategory.values)
          for (final word in words[category] ?? const <String>[])
            '${category.name}:$word',
        for (final MapEntry(key: id, value: list) in extra.entries)
          for (final word in list) id.isEmpty ? word : '$id:$word',
      ];

  /// This set without [word] of [category], or of the unknown category [extraId] (`''`: a
  /// word without a category) when [category] is null.
  TagSet without(String word, {TagCategory? category, String extraId = ''}) =>
      TagSet({
        for (final MapEntry(:key, :value) in words.entries)
          key: [
            for (final w in value)
              if (category != key || w != word) w
          ],
      }, extra: {
        for (final MapEntry(:key, :value) in extra.entries)
          key: [
            for (final w in value)
              if (category != null || key != extraId || w != word) w
          ],
      });

  static List<String> _tidied(Iterable<String> words) {
    final seen = <String>{};
    final kept = <String>[];
    for (final word in words) {
      final collapsed = word.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (collapsed.isEmpty || !seen.add(collapsed.toLowerCase())) continue;
      kept.add(collapsed);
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

/// Fields of an answer the parser couldn't map, with their values as the model wrote them (an
/// unknown word for a choice, a value of the wrong type, a field the format doesn't have, a box
/// that was clamped or unusable): kept, so nothing an answer said is lost (owner, 2026-12-15).
typedef AnswerExtras = Map<String, Object?>;

/// What the scan found in one drawing. [formatVersion] is the scan format's version, stored
/// with the result; [model] the model that answered and [costUsd] what it charged, when known.
/// [extras] holds the answer's top-level fields the parser didn't map (entries of `figures`
/// that weren't objects under `figures`).
final class DrawingAnalysis {
  DrawingAnalysis({
    required this.formatVersion,
    required this.model,
    this.costUsd,
    required this.language,
    required this.drawing,
    required List<FigureFinding> figures,
    AnswerExtras extras = const {},
  })  : figures = List.unmodifiable(figures),
        extras = Map.unmodifiable(extras);

  final int formatVersion;
  final String model;
  final double? costUsd;
  final String language;
  final DrawingFindings drawing;
  final List<FigureFinding> figures;
  final AnswerExtras extras;
}

/// What the scan says about the drawing as a whole.
final class DrawingFindings {
  DrawingFindings(
      {this.title,
      this.summary,
      TagSet? tags,
      this.stageSetTitle,
      this.setting,
      AnswerExtras extras = const {}})
      : tags = tags ?? TagSet.empty,
        extras = Map.unmodifiable(extras);

  final String? title;

  /// A short description (it flows into stories later).
  final String? summary;
  final TagSet tags;

  /// A suggested title for a stage set made from this drawing.
  final String? stageSetTitle;

  /// Where it takes place ("a meadow under a rainbow").
  final String? setting;
  final AnswerExtras extras;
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
  })  : tags = tags ?? TagSet.empty,
        colours = List.unmodifiable(colours),
        extras = Map.unmodifiable(extras);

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
/// result; [extras] holds the answer's top-level fields the parser didn't map (entries of
/// `parts` that weren't objects under `parts`).
final class FigureParts {
  FigureParts({
    required this.formatVersion,
    required this.model,
    this.costUsd,
    required this.language,
    required List<PartFinding> parts,
    AnswerExtras extras = const {},
  })  : parts = List.unmodifiable(parts),
        extras = Map.unmodifiable(extras);

  final int formatVersion;
  final String model;
  final double? costUsd;
  final String language;
  final List<PartFinding> parts;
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

/// Too many requests: try again later; with [dailyLimitResetsAt], the free models' daily limit
/// is used up until then (UTC).
final class AnalysisRateLimited extends AnalysisFailure {
  const AnalysisRateLimited({this.dailyLimitResetsAt});

  final DateTime? dailyLimitResetsAt;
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

/// The drawing or figure couldn't be prepared for sending (not a readable image, a pixel format
/// the preparation doesn't handle, or too large even at low quality); nothing was sent.
final class AnalysisImageUnusable extends AnalysisFailure {
  const AnalysisImageUnusable();
}
