// SPDX-License-Identifier: AGPL-3.0-or-later

/// The family's own tags on figures and saved backdrops: words for organising ("knights",
/// "Oma's visit"), kept on the device, never sent anywhere and kept apart from descriptive
/// metadata.
abstract final class TagLimits {
  /// Longest tag, in Unicode code points.
  static const maxLength = 30;

  /// Most tags on one item.
  static const maxPerItem = 20;
}

/// A tag as stored: trimmed, inner whitespace collapsed to one space, cut to
/// [TagLimits.maxLength] code points; null if nothing is left.
String? normalizeTag(String tag) {
  final collapsed = tag.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (collapsed.isEmpty) return null;
  final runes = collapsed.runes;
  if (runes.length <= TagLimits.maxLength) return collapsed;
  return String.fromCharCodes(runes.take(TagLimits.maxLength)).trim();
}

/// The key two tags are the same by: tags differ only by case are one tag.
String tagKey(String tag) => tag.toLowerCase();

/// Orders tags alphabetically: case-insensitively, a letter with a diacritic next to its base
/// letter (Ä with A, ß as ss), ties by their exact spelling, so the order is stable.
int compareTags(String a, String b) {
  final folded = _sortKey(a).compareTo(_sortKey(b));
  if (folded != 0) return folded;
  final byKey = tagKey(a).compareTo(tagKey(b));
  return byKey != 0 ? byKey : a.compareTo(b);
}

const _folds = {
  'ä': 'a', 'à': 'a', 'á': 'a', 'â': 'a', 'å': 'a', 'ã': 'a', 'æ': 'ae', //
  'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'í': 'i', 'ì': 'i',
  'î': 'i', 'ï': 'i', 'ñ': 'n', 'ö': 'o', 'ó': 'o', 'ò': 'o', 'ô': 'o',
  'õ': 'o', 'ø': 'o', 'œ': 'oe', 'ß': 'ss', 'ü': 'u', 'ú': 'u', 'ù': 'u',
  'û': 'u', 'ý': 'y', 'ÿ': 'y',
};

/// [tag] lowercased with common Latin diacritics folded to their base letters, for sorting.
String _sortKey(String tag) {
  final lower = tagKey(tag);
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_folds[char] ?? char);
  }
  return buffer.toString();
}

/// The tags of one item as stored: each normalized ([normalizeTag]), empty ones dropped,
/// duplicates (case-insensitively) dropped with the first spelling kept, at most
/// [TagLimits.maxPerItem] (the first ones), sorted with [compareTags].
List<String> normalizeTags(Iterable<String> tags) {
  final seen = <String>{};
  final kept = <String>[];
  for (final tag in tags) {
    if (kept.length == TagLimits.maxPerItem) break;
    final normalized = normalizeTag(tag);
    if (normalized == null || !seen.add(tagKey(normalized))) continue;
    kept.add(normalized);
  }
  return List.unmodifiable(kept..sort(compareTags));
}

/// A tag in use and on how many items (figures plus saved backdrops) it is.
typedef TagCount = ({String tag, int count});

/// The tags of all [items], counted case-insensitively: one entry per tag with the spelling
/// that sorts first ([compareTags]), ordered alphabetically.
List<TagCount> countTags(Iterable<List<String>> items) {
  final spelling = <String, String>{};
  final counts = <String, int>{};
  for (final tags in items) {
    for (final tag in tags) {
      final key = tagKey(tag);
      final known = spelling[key];
      if (known == null || compareTags(tag, known) < 0) spelling[key] = tag;
      counts[key] = (counts[key] ?? 0) + 1;
    }
  }
  final keys = spelling.keys.toList()
    ..sort((a, b) => compareTags(spelling[a]!, spelling[b]!));
  return [for (final key in keys) (tag: spelling[key]!, count: counts[key]!)];
}

/// One section of a grouped library view.
typedef LibrarySection<K, T> = ({K key, List<T> items});

/// [items] grouped by tag: one section per tag (alphabetical, case-insensitive; the spelling
/// that sorts first names it), an item under every tag it has, and the items without a tag in
/// a last section with the key null (left out if there are none). Items keep their order.
List<LibrarySection<String?, T>> groupByTag<T>(
    List<T> items, List<String> Function(T item) tagsOf) {
  final spelling = <String, String>{};
  final sections = <String, List<T>>{};
  final untagged = <T>[];
  for (final item in items) {
    final tags = tagsOf(item);
    if (tags.isEmpty) untagged.add(item);
    for (final tag in tags) {
      final key = tagKey(tag);
      final known = spelling[key];
      if (known == null || compareTags(tag, known) < 0) spelling[key] = tag;
      final section = sections.putIfAbsent(key, () => []);
      if (section.isEmpty || !identical(section.last, item)) section.add(item);
    }
  }
  final keys = sections.keys.toList()
    ..sort((a, b) => compareTags(spelling[a]!, spelling[b]!));
  return [
    for (final key in keys) (key: spelling[key], items: sections[key]!),
    if (untagged.isNotEmpty) (key: null, items: untagged),
  ];
}

/// [items] grouped by the drawing [drawingOf] gives, in the order of [drawings] with [first]
/// (if it is one of them) at the front (sections without items left out); items without a
/// drawing (null, or one not in [drawings]) go to a last section with the key null. Items keep
/// their order.
List<LibrarySection<D?, T>> groupByDrawing<D, T>(
    List<D> drawings, List<T> items, D? Function(T item) drawingOf,
    {D? first}) {
  final sections = {
    if (first != null && drawings.contains(first)) first: <T>[],
    for (final drawing in drawings)
      if (drawing != first) drawing: <T>[],
  };
  final other = <T>[];
  for (final item in items) {
    final section = sections[drawingOf(item)];
    (section ?? other).add(item);
  }
  return [
    for (final MapEntry(:key, :value) in sections.entries)
      if (value.isNotEmpty) (key: key, items: value),
    if (other.isNotEmpty) (key: null, items: other),
  ];
}
