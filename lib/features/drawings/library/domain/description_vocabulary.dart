// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'drawing_analysis.dart' show AnalysisLimits;
import 'figure.dart' show PixelBox;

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

  /// The tags of an AI answer's word [lists] (category id → words): known categories in
  /// [words], others in [extra]; a word of a fixed list, written loosely, becomes its id, any
  /// other word stays as written (never dropped, owner 2026-12-16). Shared by every AI answer
  /// with tags (architecture review A5).
  factory TagSet.fromAnswer(Map<String, Iterable<String>> lists) {
    final words = <TagCategory, Iterable<String>>{};
    final extra = <String, Iterable<String>>{};
    for (final MapEntry(key: id, value: list) in lists.entries) {
      if (TagCategory.byId(id) case final category?) {
        words[category] = [
          for (final word in list) category.fixedWordOf(word) ?? word,
        ];
      } else {
        extra[id] = list;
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

  /// The same tags in the same order (by [prefixed]).
  @override
  bool operator ==(Object other) {
    if (other is! TagSet) return false;
    final (a, b) = (prefixed, other.prefixed);
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(prefixed);

  @override
  String toString() => 'TagSet($prefixed)';
}
