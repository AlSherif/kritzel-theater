// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'ai_failure.dart';

/// At most this many bytes of JSON (UTF-8) in an answer: room for every field at its stored
/// limit in a long answer (architecture review A3).
const maxOutputBytes = 256 * 1024;

/// The stored limit of a string whose field the request names no limit for, in Unicode code
/// points: far above what any request asks for (architecture review A3).
const defaultFieldLimit = 4000;

/// The structural check of an answer: it must be one JSON object of at most [maxOutputBytes];
/// every string value loses its control characters (all but the newline), and a string still
/// longer than its field's stored limit fails the whole answer. Throws [AiInvalidOutput]
/// otherwise. Nothing is cut (owner, 2026-12-15): a cut story line would be read aloud broken
/// off, so the consumer retries or shows the error instead.
///
/// [fieldLimits] maps a field name (a JSON key at any depth) to the longest text the consumer
/// stores for it, in Unicode code points, the unit the stores cut by: so a string that passes is
/// never cut when it is stored. A string in a list counts for the list's field; any other field
/// gets [defaultFieldLimit]. The consumer asks the model for much less in its instructions
/// (architecture review A3: the limits asked for are lower than the stored ones). What the
/// fields mean stays with the consumer's parser (ADR-0005); a check of the words themselves is
/// an M5 task.
///
/// A failure keeps the answer and names the problem (`AiInvalidOutput.answer`, `.problems`), so
/// the gateway's repair can ask for a shorter text (plan provider-port, D3).
Map<String, Object?> checkOutput(Object? answer,
    {Map<String, int> fieldLimits = const {}}) {
  if (answer is! Map<String, Object?>) {
    throw const AiInvalidOutput(
        problems: ['the answer is not one JSON object']);
  }
  final List<int> encoded;
  try {
    encoded = utf8.encode(jsonEncode(answer));
  } on JsonUnsupportedObjectError {
    throw const AiInvalidOutput(
        problems: ['the answer is not one JSON object']);
  }
  if (encoded.length > maxOutputBytes) {
    throw AiInvalidOutput(
        answer: answer,
        problems: const ['the answer is far too long: write it much shorter']);
  }
  try {
    return _cleanMap(answer, fieldLimits);
  } on _TooLong catch (tooLong) {
    throw AiInvalidOutput(answer: answer, problems: [
      'a text in "${tooLong.field}" is longer than ${tooLong.limit} characters: '
          'write it shorter'
    ]);
  }
}

final class _TooLong implements Exception {
  const _TooLong(this.field, this.limit);

  final String field;
  final int limit;
}

Map<String, Object?> _cleanMap(
        Map<String, Object?> map, Map<String, int> limits) =>
    {
      for (final MapEntry(:key, :value) in map.entries)
        key: _clean(value, key, limits[key] ?? defaultFieldLimit, limits),
    };

Object? _clean(
        Object? value, String field, int limit, Map<String, int> limits) =>
    switch (value) {
      String() => _cleanString(value, field, limit),
      Map<String, Object?>() => _cleanMap(value, limits),
      List() => [for (final item in value) _clean(item, field, limit, limits)],
      _ => value,
    };

String _cleanString(String text, String field, int limit) {
  final cleaned = text.replaceAll(_controlCharacters, '');
  if (cleaned.runes.length > limit) throw _TooLong(field, limit);
  return cleaned;
}

/// C0 and C1 control characters except the newline (U+000A).
final _controlCharacters = RegExp(r'[\x00-\x09\x0B-\x1F\x7F-\x9F]');

/// [text] without control characters (but newlines). Throws [AiInvalidOutput] when it is still
/// longer than [limit] Unicode code points.
String cleanOutputString(String text, {int limit = defaultFieldLimit}) {
  final cleaned = text.replaceAll(_controlCharacters, '');
  if (cleaned.runes.length > limit) throw const AiInvalidOutput();
  return cleaned;
}
