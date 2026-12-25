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

class PlayIntegrityAttestation {
  /// Returns a new [PlayIntegrityAttestation] instance.
  PlayIntegrityAttestation({
    required this.kind,
    required this.token,
  });

  PlayIntegrityAttestationKindEnum kind;

  /// A Play Integrity token whose nonce is a challenge from GET /v1/challenge.
  String token;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayIntegrityAttestation &&
          other.kind == kind &&
          other.token == token;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (kind.hashCode) + (token.hashCode);

  @override
  String toString() => 'PlayIntegrityAttestation[kind=$kind, token=$token]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'kind'] = this.kind;
    json[r'token'] = this.token;
    return json;
  }

  /// Returns a new [PlayIntegrityAttestation] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PlayIntegrityAttestation? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'kind'),
            'Required key "PlayIntegrityAttestation[kind]" is missing from JSON.');
        assert(json[r'kind'] != null,
            'Required key "PlayIntegrityAttestation[kind]" has a null value in JSON.');
        assert(json.containsKey(r'token'),
            'Required key "PlayIntegrityAttestation[token]" is missing from JSON.');
        assert(json[r'token'] != null,
            'Required key "PlayIntegrityAttestation[token]" has a null value in JSON.');
        return true;
      }());

      return PlayIntegrityAttestation(
        kind: PlayIntegrityAttestationKindEnum.fromJson(json[r'kind'])!,
        token: mapValueOfType<String>(json, r'token')!,
      );
    }
    return null;
  }

  static List<PlayIntegrityAttestation> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <PlayIntegrityAttestation>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PlayIntegrityAttestation.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PlayIntegrityAttestation> mapFromJson(dynamic json) {
    final map = <String, PlayIntegrityAttestation>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PlayIntegrityAttestation.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PlayIntegrityAttestation-objects as value to a dart map
  static Map<String, List<PlayIntegrityAttestation>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<PlayIntegrityAttestation>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PlayIntegrityAttestation.listFromJson(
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
    'token',
  };
}

enum PlayIntegrityAttestationKindEnum {
  playIntegrity._(r'playIntegrity'),
  ;

  /// Instantiate a new enum with the provided value.
  const PlayIntegrityAttestationKindEnum._(this._value);

  /// The underlying value of this enum member.
  final String _value;

  @override
  String toString() => _value;

  /// Encodes this enum as a value suitable for JSON.
  String toJson() => _value;

  /// Returns the instance of [PlayIntegrityAttestationKindEnum] that was successfully decoded
  /// from the passed [value] on success, null otherwise.
  static PlayIntegrityAttestationKindEnum? fromJson(dynamic value) =>
      PlayIntegrityAttestationKindEnumTypeTransformer().decode(value);

  /// Returns a [List] containing instances of [PlayIntegrityAttestationKindEnum]
  /// that were successfully decoded from the passed [JSON][json].
  static List<PlayIntegrityAttestationKindEnum> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <PlayIntegrityAttestationKindEnum>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PlayIntegrityAttestationKindEnum.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }
}

/// Transformation class that can [encode] an instance of [PlayIntegrityAttestationKindEnum] to String,
/// and [decode] dynamic data back to [PlayIntegrityAttestationKindEnum].
class PlayIntegrityAttestationKindEnumTypeTransformer {
  factory PlayIntegrityAttestationKindEnumTypeTransformer() =>
      _instance ??= const PlayIntegrityAttestationKindEnumTypeTransformer._();

  const PlayIntegrityAttestationKindEnumTypeTransformer._();

  String encode(PlayIntegrityAttestationKindEnum data) => data._value;

  /// Returns the instance of [PlayIntegrityAttestationKindEnum] that was successfully decoded
  /// from the passed [data] value on success, null otherwise.
  ///
  /// If [allowNull] is true and the [dynamic value][data] cannot be decoded successfully,
  /// then null is returned. However, if [allowNull] is false and the [dynamic value][data]
  /// cannot be decoded successfully, then an [UnimplementedError] is thrown.
  ///
  /// The [allowNull] is very handy when an API changes and a new enum value is added or removed,
  /// and users are still using an old app with the old code.
  PlayIntegrityAttestationKindEnum? decode(dynamic data,
      {bool allowNull = true}) {
    if (data is PlayIntegrityAttestationKindEnum) {
      return data;
    }
    if (data != null) {
      switch (data) {
        case r'playIntegrity':
          return PlayIntegrityAttestationKindEnum.playIntegrity;
        default:
          if (!allowNull) {
            throw ArgumentError('Unknown enum value to decode: $data');
          }
      }
    }
    return null;
  }

  /// The singleton instance of this transformer.
  static PlayIntegrityAttestationKindEnumTypeTransformer? _instance;
}
