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

class Attestation {
  /// Returns a new [Attestation] instance.
  Attestation({
    required this.kind,
    required this.keyId,
    required this.attestationObject,
    required this.challenge,
    required this.token,
  });

  AttestationKindEnum kind;

  /// App Attest key id (base64).
  String keyId;

  /// CBOR attestation object (base64).
  String attestationObject;

  /// A challenge from GET /v1/challenge; clientDataHash = SHA-256 of its UTF-8 bytes.
  String challenge;

  /// A Play Integrity token whose nonce is a challenge from GET /v1/challenge.
  String token;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Attestation &&
          other.kind == kind &&
          other.keyId == keyId &&
          other.attestationObject == attestationObject &&
          other.challenge == challenge &&
          other.token == token;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (kind.hashCode) +
      (keyId.hashCode) +
      (attestationObject.hashCode) +
      (challenge.hashCode) +
      (token.hashCode);

  @override
  String toString() =>
      'Attestation[kind=$kind, keyId=$keyId, attestationObject=$attestationObject, challenge=$challenge, token=$token]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'kind'] = this.kind;
    json[r'keyId'] = this.keyId;
    json[r'attestationObject'] = this.attestationObject;
    json[r'challenge'] = this.challenge;
    json[r'token'] = this.token;
    return json;
  }

  /// Returns a new [Attestation] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static Attestation? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'kind'),
            'Required key "Attestation[kind]" is missing from JSON.');
        assert(json[r'kind'] != null,
            'Required key "Attestation[kind]" has a null value in JSON.');
        assert(json.containsKey(r'keyId'),
            'Required key "Attestation[keyId]" is missing from JSON.');
        assert(json[r'keyId'] != null,
            'Required key "Attestation[keyId]" has a null value in JSON.');
        assert(json.containsKey(r'attestationObject'),
            'Required key "Attestation[attestationObject]" is missing from JSON.');
        assert(json[r'attestationObject'] != null,
            'Required key "Attestation[attestationObject]" has a null value in JSON.');
        assert(json.containsKey(r'challenge'),
            'Required key "Attestation[challenge]" is missing from JSON.');
        assert(json[r'challenge'] != null,
            'Required key "Attestation[challenge]" has a null value in JSON.');
        assert(json.containsKey(r'token'),
            'Required key "Attestation[token]" is missing from JSON.');
        assert(json[r'token'] != null,
            'Required key "Attestation[token]" has a null value in JSON.');
        return true;
      }());

      return Attestation(
        kind: AttestationKindEnum.fromJson(json[r'kind'])!,
        keyId: mapValueOfType<String>(json, r'keyId')!,
        attestationObject: mapValueOfType<String>(json, r'attestationObject')!,
        challenge: mapValueOfType<String>(json, r'challenge')!,
        token: mapValueOfType<String>(json, r'token')!,
      );
    }
    return null;
  }

  static List<Attestation> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <Attestation>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = Attestation.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, Attestation> mapFromJson(dynamic json) {
    final map = <String, Attestation>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = Attestation.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of Attestation-objects as value to a dart map
  static Map<String, List<Attestation>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<Attestation>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = Attestation.listFromJson(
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
    'keyId',
    'attestationObject',
    'challenge',
    'token',
  };
}

enum AttestationKindEnum {
  none._(r'none'),
  ;

  /// Instantiate a new enum with the provided value.
  const AttestationKindEnum._(this._value);

  /// The underlying value of this enum member.
  final String _value;

  @override
  String toString() => _value;

  /// Encodes this enum as a value suitable for JSON.
  String toJson() => _value;

  /// Returns the instance of [AttestationKindEnum] that was successfully decoded
  /// from the passed [value] on success, null otherwise.
  static AttestationKindEnum? fromJson(dynamic value) =>
      AttestationKindEnumTypeTransformer().decode(value);

  /// Returns a [List] containing instances of [AttestationKindEnum]
  /// that were successfully decoded from the passed [JSON][json].
  static List<AttestationKindEnum> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <AttestationKindEnum>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = AttestationKindEnum.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }
}

/// Transformation class that can [encode] an instance of [AttestationKindEnum] to String,
/// and [decode] dynamic data back to [AttestationKindEnum].
class AttestationKindEnumTypeTransformer {
  factory AttestationKindEnumTypeTransformer() =>
      _instance ??= const AttestationKindEnumTypeTransformer._();

  const AttestationKindEnumTypeTransformer._();

  String encode(AttestationKindEnum data) => data._value;

  /// Returns the instance of [AttestationKindEnum] that was successfully decoded
  /// from the passed [data] value on success, null otherwise.
  ///
  /// If [allowNull] is true and the [dynamic value][data] cannot be decoded successfully,
  /// then null is returned. However, if [allowNull] is false and the [dynamic value][data]
  /// cannot be decoded successfully, then an [UnimplementedError] is thrown.
  ///
  /// The [allowNull] is very handy when an API changes and a new enum value is added or removed,
  /// and users are still using an old app with the old code.
  AttestationKindEnum? decode(dynamic data, {bool allowNull = true}) {
    if (data is AttestationKindEnum) {
      return data;
    }
    if (data != null) {
      switch (data) {
        case r'none':
          return AttestationKindEnum.none;
        default:
          if (!allowNull) {
            throw ArgumentError('Unknown enum value to decode: $data');
          }
      }
    }
    return null;
  }

  /// The singleton instance of this transformer.
  static AttestationKindEnumTypeTransformer? _instance;
}
