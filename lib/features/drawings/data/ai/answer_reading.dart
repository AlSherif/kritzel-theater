// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../domain/description_vocabulary.dart';
import '../../domain/drawing_analysis.dart';

/// Helpers shared by the scan's and the parts request's parsers. They never cut or drop what an
/// answer says (owner, 2026-12-15: "We never want to drop or cut anything"): a value they can't
/// map, and every field the format doesn't have, is kept as written in the finding's extras.

/// The word a choice field answers when it can't tell (the schemas have no null: not every
/// provider accepts null in an `enum` or a union type). Read as "not known", not kept.
const unknownChoice = 'unknown';

/// How a model writes its boxes and points. The scan asks for [unit]; a model that answers
/// consistently in another convention gets an entry in [modelBoxConventions] (with the
/// evaluation's evidence, plan ai-scan-contract Decision 5).
enum BoxConvention {
  /// `[x0, y0, x1, y1]` and `[x, y]` in 0..1, as asked. A value above [thousandthsAbove] is
  /// read in 0..1000 instead: Gemini 3.1 Flash Lite answered most boxes in 0..1000 and mixed
  /// both within one box, even within one axis (`[0.026, 145, 0.194, 0.62]`; evaluation
  /// 2026-12-15); a model answering in 0..1 never writes such a value. A 1 meant as a
  /// thousandth is read as 1 (the far edge): the one value this can't tell apart.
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

/// Above this, a coordinate in the [BoxConvention.unit] convention is in thousandths.
const thousandthsAbove = 1.5;

/// [v] (`[x0, y0, x1, y1]` or `[x, y]` as written) in 0..1 coordinates, x first.
List<double> _converted(List<double> v, BoxConvention convention) =>
    switch (convention) {
      BoxConvention.unit => _unitOrThousandths(v),
      BoxConvention.thousand => [for (final n in v) n / 1000],
      BoxConvention.thousandYFirst => [
          for (var i = 0; i < v.length; i += 2) ...[
            v[i + 1] / 1000,
            v[i] / 1000
          ],
        ],
    };

/// [v] with each value above [thousandthsAbove] divided by 1000.
List<double> _unitOrThousandths(List<double> v) => [
      for (final n in v) n > thousandthsAbove ? n / 1000 : n,
    ];

/// Reads the fields of one answer object ([source]) and collects what it can't map, and every
/// field nobody read, in [extras].
final class FieldReader {
  FieldReader(this.source, this.convention);

  final Map<Object?, Object?> source;
  final BoxConvention convention;
  final _extras = <String, Object?>{};
  final _taken = <Object?>{};

  Object? _take(String key) {
    _taken.add(key);
    return source[key];
  }

  /// Marks [key] as read by the caller (it is not kept as an extra).
  void markRead(String key) => _taken.add(key);

  /// Keeps [key]'s value as written.
  void keep(String key) {
    if (source[key] != null) _extras[key] = source[key];
  }

  /// [key] as text, trimmed; null when missing or blank. Any other value is kept as written.
  String? text(String key) {
    final value = _take(key);
    if (value == null) return null;
    if (value is! String) {
      keep(key);
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// The value of [values] that [key] names; null for [unknownChoice]; any other word is kept
  /// as written.
  T? choice<T extends Enum>(String key, List<T> values) {
    final value = _take(key);
    if (value == null || value == unknownChoice) return null;
    for (final candidate in values) {
      if (candidate.name == value) return candidate;
    }
    keep(key);
    return null;
  }

  /// [key] as a bool; any other value is kept as written.
  bool? flag(String key) {
    final value = _take(key);
    if (value == null || value is bool) return value as bool?;
    keep(key);
    return null;
  }

  /// [key] as an integer (a whole number written as `1.0` too); any other value is kept.
  int? integer(String key) {
    final value = _take(key);
    if (value == null) return null;
    if (value is num && value.isFinite && value == value.roundToDouble()) {
      return value.toInt();
    }
    keep(key);
    return null;
  }

  /// The box [key] means under [convention] ([NormRect.sanitized]); the value as written is kept
  /// when the box had to be clamped or swapped, or is unusable (then null).
  NormRect? box(String key) {
    final value = _take(key);
    if (value == null) return null;
    final v = numbers(value, 4);
    if (v == null) {
      keep(key);
      return null;
    }
    final c = _converted(v, convention);
    final box = NormRect.sanitized(c[0], c[1], c[2], c[3]);
    if (box == null || !_same(box.toList(), c)) keep(key);
    return box;
  }

  /// The point [key] means under [convention], clamped to 0..1; null for an empty list ("not
  /// known"); the value as written is kept when it was clamped or isn't two numbers.
  NormPoint? point(String key) {
    final value = _take(key);
    if (value == null || (value is List && value.isEmpty)) return null;
    final v = numbers(value, 2);
    if (v == null) {
      keep(key);
      return null;
    }
    final c = _converted(v, convention);
    final point = NormPoint.sanitized(c[0], c[1]);
    if (point == null || !_same(point.toList(), c)) keep(key);
    return point;
  }

  /// The tags of [key] (an object of category id → list of words): known categories as such,
  /// others in [TagSet.extra]; numbers and booleans among the words as text. A word of a fixed
  /// list, written loosely, becomes its id; a word outside the list stays in its category as
  /// written (never dropped, owner 2026-12-16). A value that isn't such an object, and lists with
  /// items that are objects or lists, are kept as written.
  TagSet tags(String key) {
    final value = _take(key);
    if (value == null) return TagSet.empty;
    if (value is! Map) {
      keep(key);
      return TagSet.empty;
    }
    final words = <TagCategory, Iterable<String>>{};
    final extra = <String, Iterable<String>>{};
    final unread = <String, Object?>{};
    for (final MapEntry(key: id, value: list) in value.entries) {
      final name = '$id';
      final items = list is List ? list : [list];
      final read = [
        for (final item in items)
          if (item is String || item is num || item is bool) '$item',
      ];
      if (read.length != items.where((i) => i != null).length) {
        unread[name] = list;
      }
      if (TagCategory.byId(name) case final category?) {
        words[category] = [
          for (final word in read) category.fixedWordOf(word) ?? word,
        ];
      } else {
        extra[name] = read;
      }
    }
    if (unread.isNotEmpty) _extras[key] = unread;
    return TagSet(words, extra: extra);
  }

  /// The known [values] named in the list [key], duplicates merged; unknown words, and a value
  /// that isn't a list, are kept as written.
  List<T> choices<T extends Enum>(String key, List<T> values) {
    final value = _take(key);
    if (value == null) return const [];
    if (value is! List) {
      keep(key);
      return const [];
    }
    final known = <T>[];
    final unknown = <Object?>[];
    for (final item in value) {
      final match = values.where((v) => v.name == item).firstOrNull;
      if (match == null) {
        unknown.add(item);
      } else if (!known.contains(match)) {
        known.add(match);
      }
    }
    if (unknown.isNotEmpty) _extras[key] = unknown;
    return known;
  }

  /// Puts [value] into the extras under [key].
  void addExtra(String key, Object? value) => _extras[key] = value;

  /// The extras: what couldn't be mapped, plus every field nobody read.
  AnswerExtras get extras => {
        for (final MapEntry(:key, :value) in source.entries)
          if (!_taken.contains(key) && value != null) '$key': value,
        ..._extras,
      };
}

bool _same(List<double> a, List<double> b) {
  for (var i = 0; i < a.length; i++) {
    if ((a[i] - b[i]).abs() > 1e-9) return false;
  }
  return true;
}
