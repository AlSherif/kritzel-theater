// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'ai_failure.dart';

/// At most this many bytes of JSON (UTF-8) in an answer.
const maxOutputBytes = 64 * 1024;

/// Every string in an answer is cut to this many characters (Unicode code points).
const maxOutputStringLength = 500;

/// The structural check of an answer (M3): it must be one JSON object of at most
/// [maxOutputBytes]; every string value loses its control characters (all but the newline) and
/// is cut at [maxOutputStringLength] characters. Throws [AiInvalidOutput] otherwise. What the
/// fields mean stays with the consumer's parser (ADR-0005); a check of the words themselves is
/// an M5 task.
Map<String, Object?> checkOutput(Object? answer) {
  if (answer is! Map<String, Object?>) throw const AiInvalidOutput();
  final List<int> encoded;
  try {
    encoded = utf8.encode(jsonEncode(answer));
  } on JsonUnsupportedObjectError {
    throw const AiInvalidOutput();
  }
  if (encoded.length > maxOutputBytes) throw const AiInvalidOutput();
  return _cleanMap(answer);
}

Map<String, Object?> _cleanMap(Map<String, Object?> map) => {
      for (final MapEntry(:key, :value) in map.entries) key: _clean(value),
    };

Object? _clean(Object? value) => switch (value) {
      String() => cleanOutputString(value),
      Map<String, Object?>() => _cleanMap(value),
      List() => [for (final item in value) _clean(item)],
      _ => value,
    };

/// C0 and C1 control characters except the newline (U+000A).
final _controlCharacters = RegExp(r'[\x00-\x09\x0B-\x1F\x7F-\x9F]');

/// [text] without control characters (but newlines) and cut at [maxOutputStringLength]
/// characters, never inside a character.
String cleanOutputString(String text) {
  final cleaned = text.replaceAll(_controlCharacters, '');
  final runes = cleaned.runes;
  if (runes.length <= maxOutputStringLength) return cleaned;
  return String.fromCharCodes(runes.take(maxOutputStringLength));
}
