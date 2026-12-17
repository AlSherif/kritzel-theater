// SPDX-License-Identifier: AGPL-3.0-or-later

import 'portable_schema.dart';

/// Reads the fields of one answer object ([source]) for a consumer's parser, and keeps what it
/// can't map, and every field nobody read, in [extras] (architecture review A5). It never cuts or
/// drops what an answer says (owner, 2026-12-15: "We never want to drop or cut anything"). What
/// the fields mean stays with the consumer (ADR-0005).
class AnswerReader {
  AnswerReader(this.source);

  final Map<Object?, Object?> source;
  final _extras = <String, Object?>{};
  final _taken = <Object?>{};

  /// [key]'s value, marked as read.
  Object? take(String key) {
    _taken.add(key);
    return source[key];
  }

  /// Marks [key] as read by the caller (it is not kept as an extra).
  void markRead(String key) => _taken.add(key);

  /// Keeps [key]'s value as written.
  void keep(String key) {
    if (source[key] != null) _extras[key] = source[key];
  }

  /// Puts [value] into the extras under [key].
  void addExtra(String key, Object? value) => _extras[key] = value;

  /// [key] as text, trimmed; null when missing or blank. Any other value is kept as written.
  String? text(String key) {
    final value = take(key);
    if (value == null) return null;
    if (value is! String) {
      keep(key);
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// The value of [values] that [key] names; null for [PortableSchema.unknown]; any other word is
  /// kept as written.
  T? choice<T extends Enum>(String key, List<T> values) {
    final value = take(key);
    if (value == null || value == PortableSchema.unknown) return null;
    for (final candidate in values) {
      if (candidate.name == value) return candidate;
    }
    keep(key);
    return null;
  }

  /// The known [values] named in the list [key], duplicates merged; unknown words, and a value
  /// that isn't a list, are kept as written.
  List<T> choices<T extends Enum>(String key, List<T> values) {
    final value = take(key);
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

  /// [key] as a bool; any other value is kept as written.
  bool? flag(String key) {
    final value = take(key);
    if (value == null || value is bool) return value as bool?;
    keep(key);
    return null;
  }

  /// [key] as an integer (a whole number written as `1.0` too); any other value is kept.
  int? integer(String key) {
    final value = take(key);
    if (value == null) return null;
    if (value is num && value.isFinite && value == value.roundToDouble()) {
      return value.toInt();
    }
    keep(key);
    return null;
  }

  /// [key] as a list of exactly [count] numbers; null when missing; any other value is kept as
  /// written (then null).
  List<double>? numbers(String key, int count) {
    final value = take(key);
    if (value == null) return null;
    final result = numbersOf(value, count);
    if (result == null) keep(key);
    return result;
  }

  /// The word lists of [key], an object of list id → list of words (tags by category): numbers
  /// and booleans among the words as text, a single word as a one-word list. A value that isn't
  /// such an object, and lists with items that are objects or lists, are kept as written (the
  /// words read from them are still returned).
  Map<String, List<String>> wordLists(String key) {
    final value = take(key);
    if (value == null) return const {};
    if (value is! Map) {
      keep(key);
      return const {};
    }
    final lists = <String, List<String>>{};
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
      lists[name] = read;
    }
    if (unread.isNotEmpty) _extras[key] = unread;
    return lists;
  }

  /// The extras: what couldn't be mapped, plus every field nobody read.
  Map<String, Object?> get extras => {
        for (final MapEntry(:key, :value) in source.entries)
          if (!_taken.contains(key) && value != null) '$key': value,
        ..._extras,
      };
}

/// The numbers of [value] when it is a list of exactly [count] numbers; null otherwise.
List<double>? numbersOf(Object? value, int count) {
  if (value is! List || value.length != count) return null;
  final result = <double>[];
  for (final item in value) {
    if (item is! num) return null;
    result.add(item.toDouble());
  }
  return result;
}
