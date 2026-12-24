// SPDX-License-Identifier: AGPL-3.0-or-later

/// The categories of the AI's descriptive tags. Their ids are fixed English keys (shown
/// localized). The words are stored in English, whatever the app's language (owner, 2026-12-16):
/// form, style, mood, character, pose and technique have a fixed word list ([fixedWords]: English
/// ids, shown localized); kind, theme and setting are open (English words). Shown as
/// `category:word`. Fixed from the evaluation of 2026-12-15 (docs/evaluations/ai-scan.md).
/// Shared by the drawings' and the stage sets' descriptions, so it lives in `resources`
/// (ADR-0020's admission rule; moved from `drawings` by ADR-0023). Light and glow (fixed lists)
/// were added by plan glow-tags (2026-12-22): what glows or could glow on a figure.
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
  technique,

  /// What kind of light source a figure is (sun, moon, lamp, window, rainbow, magic, …; plan
  /// glow-tags): a figure without one doesn't glow by itself. Its id was `light` until plan
  /// effects-round-2 (Decision 9): [byId] still reads `light` as this category, and it is
  /// written back as `lightsource`; the AI scan keeps the wire key `light` (Q2).
  lightsource,

  /// How a light glows: `optional` (it glows only when the story says so) and a colour hint
  /// (warm, golden, …, `changing`; the looks spike's list).
  glow;

  /// The categories of a figure's tags.
  static const figureCategories = [
    kind, form, mood, character, pose, lightsource, glow, //
  ];

  /// The categories of what glows on a figure ([lightsource], [glow]; plan glow-tags).
  static const lightCategories = [lightsource, glow];

  /// The categories of a drawing's tags.
  static const drawingCategories = [theme, setting, style, mood, technique];

  /// The id `light` stored before plan effects-round-2, read as [lightsource].
  static const oldLightId = 'light';

  /// The category with the id [id] (the old `light` reads as [lightsource]); null for an
  /// unknown one.
  static TagCategory? byId(String id) {
    if (id == oldLightId) return lightsource;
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
  // Plan glow-tags, Decision 1: the lighting spike's kinds plus rainbow and magic (owner,
  // 2026-12-20).
  TagCategory.lightsource: [
    'sun', 'moon', 'star', 'lamp', 'candle', 'fire', 'window', 'rainbow', //
    'magic', 'other_light',
  ],
  // `optional` (owner, 2026-12-20: "they only glow if the writer says so") and the looks
  // spike's colour hints (docs/evaluations/looks.md, "Parameters for format v5").
  // Plan effects-round-2 (T6): yellow, orange, colourful and cold, the tints the writer gives
  // a light.
  TagCategory.glow: [
    'optional', 'warm', 'golden', 'white', 'silver', 'blue', 'green', 'pink', //
    'purple', 'red', 'changing', 'yellow', 'orange', 'colourful', 'cold',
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
    final words = <TagCategory, List<String>>{};
    final extra = <String, Iterable<String>>{};
    for (final MapEntry(key: id, value: list) in lists.entries) {
      if (TagCategory.byId(id) case final category?) {
        // Two ids of one category (`light` and `lightsource`) add up.
        (words[category] ??= []).addAll([
          for (final word in list) category.fixedWordOf(word) ?? word,
        ]);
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

  /// This set with the words of [categories] taken from [other] (a category [other] has no
  /// words in has none here); the other categories and [extra] stay (plan glow-tags: the light
  /// and glow fields' undo).
  TagSet withCategoriesFrom(TagSet other, Iterable<TagCategory> categories) {
    final replaced = categories.toSet();
    return TagSet({
      for (final MapEntry(:key, :value) in words.entries)
        if (!replaced.contains(key)) key: value,
      for (final category in replaced)
        if (other.words[category] case final list?) category: list,
    }, extra: extra);
  }

  /// Whether [other] has the same words as this set in [categories], in the same order.
  bool sameIn(TagSet other, Iterable<TagCategory> categories) {
    for (final category in categories) {
      final (a, b) = (
        words[category] ?? const <String>[],
        other.words[category] ?? const <String>[]
      );
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) return false;
      }
    }
    return true;
  }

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
