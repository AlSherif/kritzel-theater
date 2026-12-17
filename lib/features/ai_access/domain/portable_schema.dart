// SPDX-License-Identifier: AGPL-3.0-or-later

/// Builders for an answer's JSON schema in the subset every candidate provider accepts
/// (ADR-0017 Decision 3; architecture review A5): every object closed and every field required,
/// one type per value, no `null`, no length, count or number limits (Anthropic answers 400 to
/// them, Gemini drops them). What would be a limit is asked for in the instructions; what would
/// be null is a placeholder: [PortableSchema.unknown] in a choice, `""` for a text, an empty
/// list. The gateway checks every request's schema with [checkPortableSchema].
abstract final class PortableSchema {
  /// The word a choice answers when it can't tell (see [choice]).
  static const unknown = 'unknown';

  static const Map<String, Object?> text = {'type': 'string'};
  static const Map<String, Object?> number = {'type': 'number'};
  static const Map<String, Object?> integer = {'type': 'integer'};
  static const Map<String, Object?> boolean = {'type': 'boolean'};

  /// A list of numbers (a box or a point; the count is asked for in the instructions).
  static const Map<String, Object?> numbers = {
    'type': 'array',
    'items': number,
  };

  /// One of [values]; with [orUnknown], also [unknown].
  static Map<String, Object?> choice(Iterable<String> values,
          {bool orUnknown = false}) =>
      {
        'type': 'string',
        'enum': [...values, if (orUnknown) unknown],
      };

  /// A list of [items].
  static Map<String, Object?> list(Map<String, Object?> items) =>
      {'type': 'array', 'items': items};

  /// A closed object with every one of [properties] required.
  static Map<String, Object?> object(
          Map<String, Map<String, Object?>> properties) =>
      {
        'type': 'object',
        'properties': properties,
        'required': properties.keys.toList(),
        'additionalProperties': false,
      };
}

const _types = {'object', 'array', 'string', 'number', 'integer', 'boolean'};
const _keywords = {
  'type',
  'properties',
  'required',
  'additionalProperties',
  'items',
  'enum',
  'description',
};

/// Throws an [ArgumentError] when [schema] leaves the portable subset ([PortableSchema]): a
/// keyword beyond `type`, `properties`, `required`, `additionalProperties`, `items`, `enum` and
/// `description` (so no `maxLength`, `minItems`, `minimum`, `anyOf`, …), a type list or `null`
/// type, `null` in an enum, or an object that isn't closed with every field required. A consumer
/// bug, found before anything is sent.
void checkPortableSchema(Map<String, Object?> schema) => _check(schema, r'$');

void _check(Object? schema, String at) {
  if (schema is! Map) throw ArgumentError.value(schema, at, 'not a schema');
  for (final key in schema.keys) {
    if (!_keywords.contains(key)) {
      throw ArgumentError.value(key, at, 'not in the portable schema subset');
    }
  }
  final type = schema['type'];
  if (type is! String || !_types.contains(type)) {
    throw ArgumentError.value(type, '$at.type', 'one portable type, no null');
  }
  if (schema['enum'] case final values?) {
    if (values is! List || values.isEmpty || values.any((v) => v == null)) {
      throw ArgumentError.value(values, '$at.enum', 'values without null');
    }
  }
  switch (type) {
    case 'object':
      final properties = schema['properties'];
      if (properties is! Map) {
        throw ArgumentError.value(properties, '$at.properties', 'missing');
      }
      final required = schema['required'];
      if (schema['additionalProperties'] != false ||
          required is! List ||
          required.length != properties.length ||
          !properties.keys.every(required.contains)) {
        throw ArgumentError.value(
            schema, at, 'objects are closed and require every field');
      }
      for (final MapEntry(:key, :value) in properties.entries) {
        _check(value, '$at.$key');
      }
    case 'array':
      if (schema['items'] case final items?) _check(items, '$at[]');
    default:
      if (schema.containsKey('properties') ||
          schema.containsKey('items') ||
          schema.containsKey('required') ||
          schema.containsKey('additionalProperties')) {
        throw ArgumentError.value(schema, at, 'keywords of another type');
      }
  }
}
