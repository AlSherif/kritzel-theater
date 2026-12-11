// SPDX-License-Identifier: AGPL-3.0-or-later

/// The family's tags on stage sets and placed figures: words for organising, kept on the device,
/// never sent anywhere. The same rule as the drawings module's tags (its `TagLimits` and
/// `normalizeTags`; a test checks they agree), kept here so `stories/domain` stays free of the
/// drawings barrel.
abstract final class StageSetTagLimits {
  /// Longest tag, in Unicode code points.
  static const maxLength = 30;

  /// Most tags on one item.
  static const maxPerItem = 20;
}

/// A tag as stored: trimmed, inner whitespace collapsed to one space, cut to
/// [StageSetTagLimits.maxLength] code points; null if nothing is left.
String? normalizeStageSetTag(String tag) {
  final collapsed = tag.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (collapsed.isEmpty) return null;
  final runes = collapsed.runes;
  if (runes.length <= StageSetTagLimits.maxLength) return collapsed;
  return String.fromCharCodes(runes.take(StageSetTagLimits.maxLength)).trim();
}

/// The key two tags are the same by: tags that differ only by case are one tag.
String stageSetTagKey(String tag) => tag.toLowerCase();

/// Orders tags alphabetically: case-insensitively, a letter with a diacritic next to its base
/// letter (Ä with A, ß as ss), ties by their exact spelling.
int compareStageSetTags(String a, String b) {
  final folded = _sortKey(a).compareTo(_sortKey(b));
  if (folded != 0) return folded;
  final byKey = stageSetTagKey(a).compareTo(stageSetTagKey(b));
  return byKey != 0 ? byKey : a.compareTo(b);
}

const _folds = {
  'ä': 'a', 'à': 'a', 'á': 'a', 'â': 'a', 'å': 'a', 'ã': 'a', 'æ': 'ae', //
  'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'í': 'i', 'ì': 'i',
  'î': 'i', 'ï': 'i', 'ñ': 'n', 'ö': 'o', 'ó': 'o', 'ò': 'o', 'ô': 'o',
  'õ': 'o', 'ø': 'o', 'œ': 'oe', 'ß': 'ss', 'ü': 'u', 'ú': 'u', 'ù': 'u',
  'û': 'u', 'ý': 'y', 'ÿ': 'y',
};

String _sortKey(String tag) {
  final buffer = StringBuffer();
  for (final rune in stageSetTagKey(tag).runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_folds[char] ?? char);
  }
  return buffer.toString();
}

/// The tags of one item as stored: each normalized ([normalizeStageSetTag]), empty ones and
/// case-insensitive duplicates dropped (the first spelling kept), at most
/// [StageSetTagLimits.maxPerItem], sorted with [compareStageSetTags].
List<String> normalizeStageSetTags(Iterable<String> tags) {
  final seen = <String>{};
  final kept = <String>[];
  for (final tag in tags) {
    if (kept.length == StageSetTagLimits.maxPerItem) break;
    final normalized = normalizeStageSetTag(tag);
    if (normalized == null || !seen.add(stageSetTagKey(normalized))) continue;
    kept.add(normalized);
  }
  return List.unmodifiable(kept..sort(compareStageSetTags));
}

/// A tag in use and on how many stage sets it is (the same shape as the drawings module's
/// `TagCount`).
typedef StageSetTagCount = ({String tag, int count});

/// The tags of all [items], counted case-insensitively: one entry per tag with the spelling that
/// sorts first, ordered alphabetically.
List<StageSetTagCount> countStageSetTags(Iterable<List<String>> items) {
  final spelling = <String, String>{};
  final counts = <String, int>{};
  for (final tags in items) {
    for (final tag in tags) {
      final key = stageSetTagKey(tag);
      final known = spelling[key];
      if (known == null || compareStageSetTags(tag, known) < 0) {
        spelling[key] = tag;
      }
      counts[key] = (counts[key] ?? 0) + 1;
    }
  }
  final keys = spelling.keys.toList()
    ..sort((a, b) => compareStageSetTags(spelling[a]!, spelling[b]!));
  return [for (final key in keys) (tag: spelling[key]!, count: counts[key]!)];
}
