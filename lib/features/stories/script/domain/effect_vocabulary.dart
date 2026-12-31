// SPDX-License-Identifier: AGPL-3.0-or-later

import 'effect_id.dart';
import 'look_id.dart';

/// Where an effect plays: on the stage or on a role's figure.
enum EffectPlace { stage, figure }

/// A category of effects (ADR-0030): its id (the first segment of its ids), other words for it
/// ([aliases], per language: `transitions` → `transition`), and the id a bare or unreadable id of
/// the category plays ([defaultId]).
final class EffectCategory {
  EffectCategory(this.id,
      {Map<String, List<String>> aliases = const {}, required this.defaultId})
      : aliases = _unmodifiable(aliases);

  final String id;
  final Map<String, List<String>> aliases;
  final EffectId defaultId;
}

/// A setting a definition declares: the words it takes ([values]; empty for a number), plain
/// words that pick a value ([words]: `rot` → `red`, `flickering` → `normal`), a number range
/// ([min]..[max]), its default and one English sentence for the writer ([hint]).
///
/// A value is reached by `name:value` or, as a plain word, through [words] or [values] (a value
/// that is also a strength word, e.g. `strong`, is reached as a plain word only through [words]).
final class EffectSettingSpec {
  EffectSettingSpec(
      {List<String> values = const [],
      Map<String, String> words = const {},
      this.min,
      this.max,
      this.defaultValue,
      this.hint = ''})
      : values = List.unmodifiable(values),
        words = Map.unmodifiable(words);

  final List<String> values;
  final Map<String, String> words;
  final num? min;
  final num? max;
  final Object? defaultValue;
  final String hint;

  /// Whether it takes a number.
  bool get isNumber => min != null || max != null;
}

/// What a tail word means for a definition (`weather:rain` `downpour`: strength 0.9 and the
/// variant `rain.downpour`): settings it sets, a renderer variant and the step's [strength] (0..1;
/// null: the detail names none). A strength the step names itself (a strength word, or its own
/// strength) wins over the detail's (owner, 2026-12-31).
final class EffectDetail {
  EffectDetail(
      {Map<String, Object> settings = const {}, this.variant, this.strength})
      : settings = Map.unmodifiable(settings);

  final Map<String, Object> settings;
  final LookId? variant;
  final double? strength;
}

/// One effect the theater defines (ADR-0030): its [id], what the family sees ([labels], `de` and
/// `en`), one English sentence for the writer ([writerHint]), other words and phrases for it
/// ([aliases], per language; also old flat ids), its [settings] and [details], where it plays
/// ([on]), and for a steady state (the categories `time` and `dark`) the time look it sets
/// ([state]). Children inherit settings and details (the resolver looks at the ancestors).
final class EffectEntry {
  EffectEntry(
    this.id, {
    Map<String, String> labels = const {},
    this.writerHint = '',
    Map<String, List<String>> aliases = const {},
    Map<String, EffectSettingSpec> settings = const {},
    Map<String, EffectDetail> details = const {},
    this.on = EffectPlace.stage,
    this.state,
  })  : labels = Map.unmodifiable(labels),
        aliases = _unmodifiable(aliases),
        settings = Map.unmodifiable(settings),
        details = Map.unmodifiable(details);

  final EffectId id;
  final Map<String, String> labels;
  final String writerHint;
  final Map<String, List<String>> aliases;
  final Map<String, EffectSettingSpec> settings;
  final Map<String, EffectDetail> details;
  final EffectPlace on;
  final LookId? state;

  /// Whether it is a steady state (a time look), not an effect that plays.
  bool get isState => state != null;
}

/// The effects the theater can play (ADR-0030), read through the `LookVocabulary` port: the
/// categories and the definitions in the definitions' order. The one word list of the writer's
/// mapper and the stage (`resolveEffect`).
final class EffectVocabulary {
  EffectVocabulary(
      {List<EffectCategory> categories = const [],
      List<EffectEntry> entries = const []})
      : categories = List.unmodifiable(categories),
        entries = List.unmodifiable(entries);

  /// No effects (a vocabulary before the theater's definitions are wired, and test fakes).
  static final empty = EffectVocabulary();

  final List<EffectCategory> categories;
  final List<EffectEntry> entries;

  late final Map<String, EffectEntry> _byId = {
    for (final e in entries) e.id.id: e,
  };
  late final Map<String, EffectCategory> _categories = {
    for (final c in categories) c.id: c,
  };
  late final Map<String, List<EffectEntry>> _children = () {
    final children = <String, List<EffectEntry>>{};
    for (final e in entries) {
      final parent = e.id.parent;
      if (parent != null) (children[parent.id] ??= []).add(e);
    }
    return children;
  }();

  /// The category alias (normalized) → its category id.
  late final Map<String, String> _categoryAliases = {
    for (final c in categories)
      for (final words in c.aliases.values)
        for (final word in words) normalizeEffectWords(word): c.id,
  };

  /// Every alias phrase (normalized; explicit aliases first, then each id's last word where it is
  /// unique) → the id it names; the first definition wins a phrase two name.
  late final Map<String, EffectId> aliasIndex = () {
    final index = <String, EffectId>{};
    for (final e in entries) {
      for (final words in e.aliases.values) {
        for (final word in words) {
          index.putIfAbsent(normalizeEffectWords(word), () => e.id);
        }
      }
    }
    final lastWords = <String, List<EffectId>>{};
    for (final e in entries) {
      if (e.id.segments.length > 1) (lastWords[e.id.word] ??= []).add(e.id);
    }
    for (final MapEntry(key: word, value: ids) in lastWords.entries) {
      if (ids.length == 1) index.putIfAbsent(word, () => ids.single);
    }
    return index;
  }();

  /// The longest alias in words.
  late final int longestAlias = aliasIndex.keys.fold(
      1,
      (longest, phrase) => phrase.split(' ').length > longest
          ? phrase.split(' ').length
          : longest);

  /// The definition of [id], or null.
  EffectEntry? entry(EffectId id) => _byId[id.id];

  /// The category [id], or null.
  EffectCategory? category(String id) => _categories[id];

  /// The category a category word or alias names, or null.
  String? categoryOf(String word) =>
      _categories.containsKey(word) ? word : _categoryAliases[word];

  /// The definitions one segment below [id].
  List<EffectEntry> children(EffectId id) => _children[id.id] ?? const [];

  /// [id]'s definition and its defined ancestors, nearest first.
  List<EffectEntry> lineage(EffectId id) => [
        for (EffectId? at = id; at != null; at = at.parent)
          if (_byId[at.id] case final e?) e,
      ];
}

/// [text] lower case, `_` as `-`, without punctuation but `:` and `-`, single-spaced.
String normalizeEffectWords(String text) => text
    .toLowerCase()
    .replaceAll('_', '-')
    .replaceAll(RegExp(r'''(?<!\d)\.|\.(?!\d)|[,;!?"'()\[\]{}…]'''), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

Map<String, List<String>> _unmodifiable(Map<String, List<String>> map) =>
    Map.unmodifiable({
      for (final e in map.entries) e.key: List<String>.unmodifiable(e.value)
    });
