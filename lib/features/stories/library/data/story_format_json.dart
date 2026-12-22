// SPDX-License-Identifier: AGPL-3.0-or-later

/// What both directions of the story storage format share (ADR-0006, ADR-0022, ADR-0026): the
/// format's id and version, its exception, the JSON path helpers, the patterns of colours and
/// dates, and the view of a checked object with its unknown keys. Public inside `library/data`
/// only (not exported from `library.dart`); `story_storage_codec.dart` is the entry.
library;

import 'dart:convert';

import 'package:kritzel_theater/features/stories/script/script.dart'
    show JsonExtras;

/// Value of the envelope's `format` key.
const storyFormatId = 'kritzel-theater.story';

/// The version `encodeStory` writes and the newest one `decodeStory` reads.
const storyFormatVersion = 4;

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
