// SPDX-License-Identifier: AGPL-3.0-or-later

/// What both directions of the story storage format share (ADR-0006, ADR-0022, ADR-0026): the
/// format's id and version, its exception, the JSON path helpers, the patterns of colours and
/// dates, and the view of a checked object with its unknown keys. Public inside `library/data`
/// only (not exported from `library.dart`); `story_storage_codec.dart` is the entry.
library;

import 'dart:convert';

import 'package:kritzel_theater/features/stories/script/script.dart'
    show Facing, JsonExtras, StageDirection, StagePoint, StageSide;

/// Value of the envelope's `format` key.
const storyFormatId = 'kritzel-theater.story';

/// The version `encodeStory` writes and the newest one `decodeStory` reads.
const storyFormatVersion = 6;

/// Why `decodeStory` rejected a document.
enum StoryFormatProblem {
  /// Not a story document at all (not an object, or another `format`).
  notAStory,

  /// A story from a newer app version whose known parts don't read here; the app needs an
  /// update to read it.
  newerVersion,

  /// A story document with a wrong shape or type.
  invalid,
}

/// Thrown by `decodeStory` at the first problem found.
final class StoryFormatException implements Exception {
  const StoryFormatException(this.problem, this.path, this.message);

  final StoryFormatProblem problem;

  /// JSON path of the offending value, e.g. `$.story.content.script.scenes[0].timeline[2].durationMs`.
  final String path;

  /// English, for logs and tests. Never contains story text.
  final String message;

  @override
  String toString() => 'StoryFormatException(${problem.name}, $path): $message';
}

/// [known] followed by the [extras] whose keys it doesn't hold.
Map<String, Object?> withExtras(
        Map<String, Object?> known, JsonExtras extras) =>
    extras.isEmpty
        ? known
        : {
            ...known,
            for (final MapEntry(:key, :value) in extras.values.entries)
              if (!known.containsKey(key)) key: value,
          };

/// [value] as an int if it is a JSON integer or a number without fractional part, else null.
int? asInt(Object? value) => switch (value) {
      int() => value,
      double() when value.isFinite && value == value.truncateToDouble() =>
        value.toInt(),
      _ => null,
    };

/// A colour as the format writes it: `#AARRGGBB`.
final colorPattern = RegExp(r'^#[0-9A-Fa-f]{8}$');

/// A date as the format writes it: ISO 8601 in UTC, ending in `Z`.
final datePattern =
    RegExp(r'^[+-]?\d{4,6}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?Z$');
final _identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

/// The JSON path of [key] inside the object at [path].
String childPath(String path, String key) =>
    _identifier.hasMatch(key) ? '$path.$key' : '$path[${jsonEncode(key)}]';

/// Rejects the document at [path] as [StoryFormatProblem.invalid].
Never invalidAt(String path, String message) =>
    throw StoryFormatException(StoryFormatProblem.invalid, path, message);

/// A JSON object whose keys have been checked against the expected ones.
extension type const JsonObject(
    ({Map<String, Object?> map, String path, List<String> keys}) _) {
  Object? operator [](String key) => _.map[key];

  String at(String key) => '${_.path}.$key';

  /// The keys this version doesn't know, with their values (ADR-0026; empty in a strict read).
  JsonExtras get extras => JsonExtras({
        for (final MapEntry(:key, :value) in _.map.entries)
          if (!_.keys.contains(key)) key: value,
      });
}

/// The reading primitives both readers share (the story's and its lighting objects'): checked
/// objects and variants, lists, scalars, enums, points and directions, each failing at its path.
abstract class JsonReading {
  JsonReading({required this.strict});

  /// Versions 1 to 3: unknown keys, steps, marks, moods and styles are rejected as before.
  final bool strict;

  StagePoint point(Object? json, String path) {
    final o = object(json, path, const ['x', 'y']);
    return StagePoint(number(o['x'], o.at('x')), number(o['y'], o.at('y')),
        extras: o.extras);
  }

  // --- Shapes and scalars ---

  /// [json] as an object with [keys]: a missing key fails at its path; an unknown key fails
  /// at its path in a [strict] read and is kept in [JsonObject.extras] otherwise (ADR-0026).
  JsonObject object(Object? json, String path, List<String> keys) {
    if (json is! Map<String, Object?>) invalidAt(path, 'expected an object');
    for (final key in keys) {
      if (!json.containsKey(key)) invalidAt('$path.$key', 'missing key');
    }
    if (strict) {
      for (final key in json.keys) {
        if (!keys.contains(key)) invalidAt(childPath(path, key), 'unknown key');
      }
    }
    return JsonObject((map: json, path: path, keys: keys));
  }

  /// [json] as an object with a `"type"` discriminator naming one of [variants], each with its
  /// other keys. Returns the type and the checked object.
  (String, JsonObject) variant(
      Object? json, String path, Map<String, List<String>> variants) {
    if (json is! Map<String, Object?>) invalidAt(path, 'expected an object');
    if (!json.containsKey('type')) invalidAt('$path.type', 'missing key');
    final type = json['type'];
    if (type is! String) invalidAt('$path.type', 'expected a string');
    final keys = variants[type];
    if (keys == null) invalidAt('$path.type', 'unknown type');
    return (type, object(json, path, ['type', ...keys]));
  }

  List<T> list<T>(
      Object? json, String path, T Function(Object? json, String path) item) {
    if (json is! List<Object?>) invalidAt(path, 'expected an array');
    return [for (final (i, e) in json.indexed) item(e, '$path[$i]')];
  }

  String string(Object? json, String path) =>
      json is String ? json : invalidAt(path, 'expected a string');

  double number(Object? json, String path) =>
      json is num ? json.toDouble() : invalidAt(path, 'expected a number');

  bool boolean(Object? json, String path) =>
      json is bool ? json : invalidAt(path, 'expected true or false');

  int integer(Object? json, String path) =>
      asInt(json) ?? invalidAt(path, 'expected an integer');

  Duration duration(Object? json, String path) =>
      Duration(milliseconds: integer(json, path));

  int color(Object? json, String path) {
    if (json is! String || !colorPattern.hasMatch(json)) {
      invalidAt(path, 'expected a color #AARRGGBB');
    }
    return int.parse(json.substring(1), radix: 16);
  }

  DateTime date(Object? json, String path) {
    final parsed = json is String && datePattern.hasMatch(json)
        ? DateTime.tryParse(json)
        : null;
    if (parsed == null || !parsed.isUtc) {
      invalidAt(path, 'expected an ISO 8601 UTC date ending in Z');
    }
    return parsed;
  }

  /// [json] if it is null, else [read] of it.
  T? nullable<T>(Object? json, String path,
          T Function(Object? json, String path) read) =>
      json == null ? null : read(json, path);

  /// The value of [values] whose name is [json].
  T enumValue<T extends Enum>(List<T> values, Object? json, String path) {
    for (final value in values) {
      if (value.name == json) return value;
    }
    invalidAt(
        path, 'expected one of ${values.map((v) => '"${v.name}"').join(', ')}');
  }

  Facing facing(Object? json, String path) =>
      enumValue(Facing.values, json, path);

  StageDirection direction(Object? json, String path) =>
      enumValue(StageDirection.values, json, path);

  StageSide side(Object? json, String path) => switch (json) {
        'left' => StageSide.left,
        'right' => StageSide.right,
        _ => invalidAt(path, 'expected "left" or "right"'),
      };

  /// The value of [values] named by the string at `o[key]`, or [fallback] for a string this
  /// version doesn't know: its raw value goes into [raw] under [key], to be written back as read
  /// (ADR-0026, rule 2a; the closed lists of format v5 with their documented fallbacks).
  T open<T extends Enum>(JsonObject o, String key, List<T> values, T fallback,
      Map<String, Object?> raw) {
    final json = o[key];
    if (strict || values.any((v) => v.name == json)) {
      return enumValue(values, json, o.at(key));
    }
    raw[key] = string(json, o.at(key));
    return fallback;
  }
}
