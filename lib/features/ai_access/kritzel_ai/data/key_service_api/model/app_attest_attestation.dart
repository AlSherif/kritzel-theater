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

class AppAttestAttestation {
  /// Returns a new [AppAttestAttestation] instance.
  AppAttestAttestation({
    required this.kind,
    required this.keyId,
    required this.attestationObject,
    required this.challenge,
  });

  AppAttestAttestationKindEnum kind;

  /// App Attest key id (base64).
  String keyId;

  /// CBOR attestation object (base64).
  String attestationObject;

  /// A challenge from GET /v1/challenge; clientDataHash = SHA-256 of its UTF-8 bytes.
  String challenge;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppAttestAttestation &&
          other.kind == kind &&
          other.keyId == keyId &&
          other.attestationObject == attestationObject &&
          other.challenge == challenge;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (kind.hashCode) +
      (keyId.hashCode) +
      (attestationObject.hashCode) +
      (challenge.hashCode);

  @override
  String toString() =>
      'AppAttestAttestation[kind=$kind, keyId=$keyId, attestationObject=$attestationObject, challenge=$challenge]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'kind'] = this.kind;
    json[r'keyId'] = this.keyId;
    json[r'attestationObject'] = this.attestationObject;
    json[r'challenge'] = this.challenge;
    return json;
  }

  /// Returns a new [AppAttestAttestation] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static AppAttestAttestation? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'kind'),
            'Required key "AppAttestAttestation[kind]" is missing from JSON.');
        assert(json[r'kind'] != null,
            'Required key "AppAttestAttestation[kind]" has a null value in JSON.');
        assert(json.containsKey(r'keyId'),
            'Required key "AppAttestAttestation[keyId]" is missing from JSON.');
        assert(json[r'keyId'] != null,
            'Required key "AppAttestAttestation[keyId]" has a null value in JSON.');
        assert(json.containsKey(r'attestationObject'),
            'Required key "AppAttestAttestation[attestationObject]" is missing from JSON.');
        assert(json[r'attestationObject'] != null,
            'Required key "AppAttestAttestation[attestationObject]" has a null value in JSON.');
        assert(json.containsKey(r'challenge'),
            'Required key "AppAttestAttestation[challenge]" is missing from JSON.');
        assert(json[r'challenge'] != null,
            'Required key "AppAttestAttestation[challenge]" has a null value in JSON.');
        return true;
      }());

      return AppAttestAttestation(
        kind: AppAttestAttestationKindEnum.fromJson(json[r'kind'])!,
        keyId: mapValueOfType<String>(json, r'keyId')!,
        attestationObject: mapValueOfType<String>(json, r'attestationObject')!,
        challenge: mapValueOfType<String>(json, r'challenge')!,
      );
    }
    return null;
  }

  static List<AppAttestAttestation> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <AppAttestAttestation>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = AppAttestAttestation.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, AppAttestAttestation> mapFromJson(dynamic json) {
    final map = <String, AppAttestAttestation>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = AppAttestAttestation.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of AppAttestAttestation-objects as value to a dart map
  static Map<String, List<AppAttestAttestation>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<AppAttestAttestation>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = AppAttestAttestation.listFromJson(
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
  };
}

enum AppAttestAttestationKindEnum {
  appAttest._(r'appAttest'),
  ;

  /// Instantiate a new enum with the provided value.
  const AppAttestAttestationKindEnum._(this._value);

  /// The underlying value of this enum member.
  final String _value;

  @override
  String toString() => _value;

  /// Encodes this enum as a value suitable for JSON.
  String toJson() => _value;

  /// Returns the instance of [AppAttestAttestationKindEnum] that was successfully decoded
  /// from the passed [value] on success, null otherwise.
  static AppAttestAttestationKindEnum? fromJson(dynamic value) =>
      AppAttestAttestationKindEnumTypeTransformer().decode(value);

  /// Returns a [List] containing instances of [AppAttestAttestationKindEnum]
  /// that were successfully decoded from the passed [JSON][json].
  static List<AppAttestAttestationKindEnum> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <AppAttestAttestationKindEnum>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = AppAttestAttestationKindEnum.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }
}

/// Transformation class that can [encode] an instance of [AppAttestAttestationKindEnum] to String,
/// and [decode] dynamic data back to [AppAttestAttestationKindEnum].
class AppAttestAttestationKindEnumTypeTransformer {
  factory AppAttestAttestationKindEnumTypeTransformer() =>
      _instance ??= const AppAttestAttestationKindEnumTypeTransformer._();

  const AppAttestAttestationKindEnumTypeTransformer._();

  String encode(AppAttestAttestationKindEnum data) => data._value;

  /// Returns the instance of [AppAttestAttestationKindEnum] that was successfully decoded
  /// from the passed [data] value on success, null otherwise.
  ///
  /// If [allowNull] is true and the [dynamic value][data] cannot be decoded successfully,
  /// then null is returned. However, if [allowNull] is false and the [dynamic value][data]
  /// cannot be decoded successfully, then an [UnimplementedError] is thrown.
  ///
  /// The [allowNull] is very handy when an API changes and a new enum value is added or removed,
  /// and users are still using an old app with the old code.
  AppAttestAttestationKindEnum? decode(dynamic data, {bool allowNull = true}) {
    if (data is AppAttestAttestationKindEnum) {
      return data;
    }
    if (data != null) {
      switch (data) {
        case r'appAttest':
          return AppAttestAttestationKindEnum.appAttest;
        default:
          if (!allowNull) {
            throw ArgumentError('Unknown enum value to decode: $data');
          }
      }
    }
    return null;
  }

  /// The singleton instance of this transformer.
  static AppAttestAttestationKindEnumTypeTransformer? _instance;
}
