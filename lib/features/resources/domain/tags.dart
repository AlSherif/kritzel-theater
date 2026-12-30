// SPDX-License-Identifier: AGPL-3.0-or-later

/// The family's own tags on its resources (figures, saved backdrops, stage sets, later stories
/// and recordings): words for organising ("knights", "Oma's visit"), kept on the device, never
/// sent anywhere and kept apart from descriptive metadata. One rule for every kind (ADR-0020).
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
  final folded = foldText(a).compareTo(foldText(b));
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

/// [tag] lowercased with common Latin diacritics folded to their base letters (ä as a, ß as
/// ss): how tags are ordered and how a search compares text (`matchesText`).
String foldText(String tag) {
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

/// [existing] with [added], as stored ([normalizeTags]), and whether every one of [added] is
/// on it: with [TagLimits.maxPerItem] tags an item takes no more, and what it has stays.
({List<String> tags, bool allFit}) addTags(
    Iterable<String> existing, Iterable<String> added) {
  final tags = normalizeTags([...existing, ...added]);
  final keys = {for (final t in tags) tagKey(t)};
  return (
    tags: tags,
    allFit:
        added.map(normalizeTag).nonNulls.every((t) => keys.contains(tagKey(t))),
  );
}

/// A tag in use and on how many items it is.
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
