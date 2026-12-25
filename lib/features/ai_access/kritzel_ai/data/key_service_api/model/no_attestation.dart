// SPDX-License-Identifier: AGPL-3.0-or-later
//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of key_service_api;

class NoAttestation {
  /// Returns a new [NoAttestation] instance.
  NoAttestation({
    required this.kind,
  });

  NoAttestationKindEnum kind;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is NoAttestation && other.kind == kind;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (kind.hashCode);

  @override
  String toString() => 'NoAttestation[kind=$kind]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'kind'] = this.kind;
    return json;
  }

  /// Returns a new [NoAttestation] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static NoAttestation? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'kind'),
            'Required key "NoAttestation[kind]" is missing from JSON.');
        assert(json[r'kind'] != null,
            'Required key "NoAttestation[kind]" has a null value in JSON.');
        return true;
      }());

      return NoAttestation(
        kind: NoAttestationKindEnum.fromJson(json[r'kind'])!,
      );
    }
    return null;
  }

  static List<NoAttestation> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <NoAttestation>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = NoAttestation.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, NoAttestation> mapFromJson(dynamic json) {
    final map = <String, NoAttestation>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = NoAttestation.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of NoAttestation-objects as value to a dart map
  static Map<String, List<NoAttestation>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<NoAttestation>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = NoAttestation.listFromJson(
          entry.value,
          growable: growable,
        );
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'kind',
  };
}

enum NoAttestationKindEnum {
  none._(r'none'),
  ;

  /// Instantiate a new enum with the provided value.
  const NoAttestationKindEnum._(this._value);

  /// The underlying value of this enum member.
  final String _value;

  @override
  String toString() => _value;

  /// Encodes this enum as a value suitable for JSON.
  String toJson() => _value;

  /// Returns the instance of [NoAttestationKindEnum] that was successfully decoded
  /// from the passed [value] on success, null otherwise.
  static NoAttestationKindEnum? fromJson(dynamic value) =>
      NoAttestationKindEnumTypeTransformer().decode(value);

  /// Returns a [List] containing instances of [NoAttestationKindEnum]
  /// that were successfully decoded from the passed [JSON][json].
  static List<NoAttestationKindEnum> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <NoAttestationKindEnum>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = NoAttestationKindEnum.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }
}

/// Transformation class that can [encode] an instance of [NoAttestationKindEnum] to String,
/// and [decode] dynamic data back to [NoAttestationKindEnum].
class NoAttestationKindEnumTypeTransformer {
  factory NoAttestationKindEnumTypeTransformer() =>
      _instance ??= const NoAttestationKindEnumTypeTransformer._();

  const NoAttestationKindEnumTypeTransformer._();

  String encode(NoAttestationKindEnum data) => data._value;

  /// Returns the instance of [NoAttestationKindEnum] that was successfully decoded
  /// from the passed [data] value on success, null otherwise.
  ///
  /// If [allowNull] is true and the [dynamic value][data] cannot be decoded successfully,
  /// then null is returned. However, if [allowNull] is false and the [dynamic value][data]
  /// cannot be decoded successfully, then an [UnimplementedError] is thrown.
  ///
  /// The [allowNull] is very handy when an API changes and a new enum value is added or removed,
  /// and users are still using an old app with the old code.
  NoAttestationKindEnum? decode(dynamic data, {bool allowNull = true}) {
    if (data is NoAttestationKindEnum) {
      return data;
    }
    if (data != null) {
      switch (data) {
        case r'none':
          return NoAttestationKindEnum.none;
        default:
          if (!allowNull) {
            throw ArgumentError('Unknown enum value to decode: $data');
          }
      }
    }
    return null;
  }

  /// The singleton instance of this transformer.
  static NoAttestationKindEnumTypeTransformer? _instance;
}
