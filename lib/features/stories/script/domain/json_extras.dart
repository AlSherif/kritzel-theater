// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:collection';

/// What a reader didn't know in an object it knows: its unknown keys with their JSON values,
/// kept beside the typed model and written back unchanged (ADR-0026, rule 2; story format v4).
///
/// An unmodifiable JSON map (values: null, bool, num, String, lists and maps of them, as
/// `jsonDecode` returns them) with value equality, so a model object that keeps its extras
/// through an edit still compares equal where it should. Features never read it; only the
/// format's codec does.
final class JsonExtras {
  const JsonExtras._(this._values);

  /// Nothing unknown (every object the app makes itself).
  static const empty = JsonExtras._(<String, Object?>{});

  /// A deep, unmodifiable copy of [values]; [empty] when there are none.
  factory JsonExtras(Map<String, Object?> values) => values.isEmpty
      ? empty
      : JsonExtras._(UnmodifiableMapView({
          for (final MapEntry(:key, :value) in values.entries)
            key: _frozen(value)
        }));

  final Map<String, Object?> _values;

  /// The unknown keys and their values, unmodifiable.
  Map<String, Object?> get values => _values;

  bool get isEmpty => _values.isEmpty;

  bool get isNotEmpty => _values.isNotEmpty;

  Iterable<String> get keys => _values.keys;

  Object? operator [](String key) => _values[key];

  @override
  bool operator ==(Object other) =>
      other is JsonExtras && _jsonEquals(_values, other._values);

  @override
  int get hashCode => _jsonHash(_values);

  @override
  String toString() => 'JsonExtras(${_values.keys.join(', ')})';
}

Object? _frozen(Object? value) => switch (value) {
      final Map<String, Object?> map => UnmodifiableMapView({
          for (final MapEntry(:key, :value) in map.entries) key: _frozen(value)
        }),
      final List<Object?> list => List<Object?>.unmodifiable(list.map(_frozen)),
      _ => value,
    };

bool _jsonEquals(Object? a, Object? b) {
  if (a is Map<String, Object?> && b is Map<String, Object?>) {
    if (a.length != b.length) return false;
    for (final MapEntry(:key, :value) in a.entries) {
      if (!b.containsKey(key) || !_jsonEquals(value, b[key])) return false;
    }
    return true;
  }
  if (a is List<Object?> && b is List<Object?>) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_jsonEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

int _jsonHash(Object? value) => switch (value) {
      final Map<String, Object?> map => Object.hashAllUnordered(
          map.entries.map((e) => Object.hash(e.key, _jsonHash(e.value)))),
      final List<Object?> list => Object.hashAll(list.map(_jsonHash)),
      _ => value.hashCode,
    };
