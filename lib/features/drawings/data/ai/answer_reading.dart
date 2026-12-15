// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:characters/characters.dart';

import '../../domain/drawing_analysis.dart';

/// Helpers shared by the scan's and the parts request's parsers: they read one field of a
/// model's answer leniently (a wrong type is a missing value) and apply the box convention.

/// How a model writes its boxes and points. The scan asks for [unit]; a model that answers
/// consistently in another convention gets an entry in [modelBoxConventions] (with the
/// evaluation's evidence, plan ai-scan-contract Decision 5).
enum BoxConvention {
  /// `[x0, y0, x1, y1]` and `[x, y]` in 0..1, as asked.
  unit,

  /// `[x0, y0, x1, y1]` and `[x, y]` in 0..1000.
  thousand,

  /// `[y0, x0, y1, x1]` and `[y, x]` in 0..1000.
  thousandYFirst,
}

/// The models known to answer in another box convention, by model id prefix. Empty until the
/// evaluation shows one (docs/evaluations/ai-scan.md).
const modelBoxConventions = <String, BoxConvention>{};

/// The convention of [model]: the entry whose key starts its id, else [BoxConvention.unit].
BoxConvention boxConventionOf(String model) {
  for (final MapEntry(:key, :value) in modelBoxConventions.entries) {
    if (model.startsWith(key)) return value;
  }
  return BoxConvention.unit;
}

/// The numbers of [value] when it is a list of exactly [count] numbers; null otherwise.
List<double>? numbers(Object? value, int count) {
  if (value is! List || value.length != count) return null;
  final result = <double>[];
  for (final item in value) {
    if (item is! num) return null;
    result.add(item.toDouble());
  }
  return result;
}

/// The box [value] means under [convention]; null when it isn't four numbers or is unusable
/// ([NormRect.sanitized]).
NormRect? readBox(Object? value, BoxConvention convention) {
  final v = numbers(value, 4);
  if (v == null) return null;
  return switch (convention) {
    BoxConvention.unit => NormRect.sanitized(v[0], v[1], v[2], v[3]),
    BoxConvention.thousand =>
      NormRect.sanitized(v[0] / 1000, v[1] / 1000, v[2] / 1000, v[3] / 1000),
    BoxConvention.thousandYFirst =>
      NormRect.sanitized(v[1] / 1000, v[0] / 1000, v[3] / 1000, v[2] / 1000),
  };
}

/// The point [value] means under [convention]; null when it isn't two numbers.
NormPoint? readPoint(Object? value, BoxConvention convention) {
  final v = numbers(value, 2);
  if (v == null) return null;
  return switch (convention) {
    BoxConvention.unit => NormPoint.sanitized(v[0], v[1]),
    BoxConvention.thousand => NormPoint.sanitized(v[0] / 1000, v[1] / 1000),
    BoxConvention.thousandYFirst =>
      NormPoint.sanitized(v[1] / 1000, v[0] / 1000),
  };
}

/// [value] as text: trimmed, inner whitespace (newlines included) collapsed to one space, cut to
/// [maxLength] user-perceived characters; null when it isn't a string or nothing is left.
String? readText(Object? value, int maxLength) {
  if (value is! String) return null;
  final collapsed = value.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (collapsed.isEmpty) return null;
  final characters = collapsed.characters;
  if (characters.length <= maxLength) return collapsed;
  return characters.take(maxLength).toString().trim();
}

/// The value of [values] named [value]; null for anything else.
T? readEnum<T extends Enum>(Object? value, List<T> values) {
  if (value is! String) return null;
  for (final candidate in values) {
    if (candidate.name == value) return candidate;
  }
  return null;
}

/// [value] when it is a bool.
bool? readBool(Object? value) => value is bool ? value : null;

/// The tags of [value] (an object of category id → list of words) in [allowed] categories;
/// unknown categories, categories outside [allowed] and words that aren't strings are dropped.
TagSet readTags(Object? value, List<TagCategory> allowed) {
  if (value is! Map) return TagSet.empty;
  final words = <TagCategory, Iterable<String>>{};
  for (final MapEntry(:key, value: list) in value.entries) {
    final category = key is String ? TagCategory.byId(key) : null;
    if (category == null || !allowed.contains(category) || list is! List) {
      continue;
    }
    words[category] = list.whereType<String>();
  }
  return TagSet(words);
}
