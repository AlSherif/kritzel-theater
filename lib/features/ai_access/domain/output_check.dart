// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:characters/characters.dart';

import 'ai_failure.dart';

/// At most this many bytes of JSON (UTF-8) in an answer.
const maxOutputBytes = 64 * 1024;

/// At most this many user-perceived characters (grapheme clusters) in any string of an answer.
const maxOutputStringLength = 500;

/// The structural check of an answer (M3): it must be one JSON object of at most
/// [maxOutputBytes]; every string value loses its control characters (all but the newline), and
/// a string still longer than [maxOutputStringLength] characters fails the whole answer. Throws
/// [AiInvalidOutput] otherwise. Nothing is cut (owner, 2026-12-15): a cut story line would be
/// read aloud broken off, so the consumer retries or shows the error instead. What the fields
/// mean stays with the consumer's parser (ADR-0005); a check of the words themselves is an M5
/// task.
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

/// [text] without control characters (but newlines). Throws [AiInvalidOutput] when it is still
/// longer than [maxOutputStringLength] user-perceived characters (an emoji sequence or a letter
/// with its accents counts as one).
String cleanOutputString(String text) {
  final cleaned = text.replaceAll(_controlCharacters, '');
  if (cleaned.characters.length > maxOutputStringLength) {
    throw const AiInvalidOutput();
  }
  return cleaned;
}
