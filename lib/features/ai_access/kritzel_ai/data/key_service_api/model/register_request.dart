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

class RegisterRequest {
  /// Returns a new [RegisterRequest] instance.
  RegisterRequest({
    required this.installId,
    required this.platform,
    required this.attestation,
    this.inviteCode,
  });

  /// The app's random install id (no personal data).
  String installId;

  RegisterRequestPlatformEnum platform;

  Attestation attestation;

  /// A beta invite code; case, spaces and dashes are ignored.
  ///
  /// Please note: This property should have been non-nullable! Since the specification file
  /// does not include a default value (using the "default:" property), however, the generated
  /// source code must fall back to having a nullable type.
  /// Consider adding a "default:" property in the specification file to hide this note.
  ///
  String? inviteCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RegisterRequest &&
          other.installId == installId &&
          other.platform == platform &&
          other.attestation == attestation &&
          other.inviteCode == inviteCode;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (installId.hashCode) +
      (platform.hashCode) +
      (attestation.hashCode) +
      (inviteCode == null ? 0 : inviteCode!.hashCode);

  @override
  String toString() =>
      'RegisterRequest[installId=$installId, platform=$platform, attestation=$attestation, inviteCode=$inviteCode]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'installId'] = this.installId;
    json[r'platform'] = this.platform;
    json[r'attestation'] = this.attestation;
    if (this.inviteCode != null) {
      json[r'inviteCode'] = this.inviteCode;
    } else {
      json[r'inviteCode'] = null;
    }
    return json;
  }

  /// Returns a new [RegisterRequest] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static RegisterRequest? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'installId'),
            'Required key "RegisterRequest[installId]" is missing from JSON.');
        assert(json[r'installId'] != null,
            'Required key "RegisterRequest[installId]" has a null value in JSON.');
        assert(json.containsKey(r'platform'),
            'Required key "RegisterRequest[platform]" is missing from JSON.');
        assert(json[r'platform'] != null,
            'Required key "RegisterRequest[platform]" has a null value in JSON.');
        assert(json.containsKey(r'attestation'),
            'Required key "RegisterRequest[attestation]" is missing from JSON.');
        assert(json[r'attestation'] != null,
            'Required key "RegisterRequest[attestation]" has a null value in JSON.');
        return true;
      }());

      return RegisterRequest(
        installId: mapValueOfType<String>(json, r'installId')!,
        platform: RegisterRequestPlatformEnum.fromJson(json[r'platform'])!,
        attestation: Attestation.fromJson(json[r'attestation'])!,
        inviteCode: mapValueOfType<String>(json, r'inviteCode'),
      );
    }
    return null;
  }

  static List<RegisterRequest> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <RegisterRequest>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = RegisterRequest.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, RegisterRequest> mapFromJson(dynamic json) {
    final map = <String, RegisterRequest>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = RegisterRequest.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of RegisterRequest-objects as value to a dart map
  static Map<String, List<RegisterRequest>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<RegisterRequest>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = RegisterRequest.listFromJson(
          entry.value,
          growable: growable,
        );
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'installId',
    'platform',
    'attestation',
  };
}

enum RegisterRequestPlatformEnum {
  ios._(r'ios'),
  android._(r'android'),
  ;

  /// Instantiate a new enum with the provided value.
  const RegisterRequestPlatformEnum._(this._value);

  /// The underlying value of this enum member.
  final String _value;

  @override
  String toString() => _value;

  /// Encodes this enum as a value suitable for JSON.
  String toJson() => _value;

  /// Returns the instance of [RegisterRequestPlatformEnum] that was successfully decoded
  /// from the passed [value] on success, null otherwise.
  static RegisterRequestPlatformEnum? fromJson(dynamic value) =>
      RegisterRequestPlatformEnumTypeTransformer().decode(value);

  /// Returns a [List] containing instances of [RegisterRequestPlatformEnum]
  /// that were successfully decoded from the passed [JSON][json].
  static List<RegisterRequestPlatformEnum> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <RegisterRequestPlatformEnum>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = RegisterRequestPlatformEnum.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }
}

/// Transformation class that can [encode] an instance of [RegisterRequestPlatformEnum] to String,
/// and [decode] dynamic data back to [RegisterRequestPlatformEnum].
class RegisterRequestPlatformEnumTypeTransformer {
  factory RegisterRequestPlatformEnumTypeTransformer() =>
      _instance ??= const RegisterRequestPlatformEnumTypeTransformer._();

  const RegisterRequestPlatformEnumTypeTransformer._();

  String encode(RegisterRequestPlatformEnum data) => data._value;

  /// Returns the instance of [RegisterRequestPlatformEnum] that was successfully decoded
  /// from the passed [data] value on success, null otherwise.
  ///
  /// If [allowNull] is true and the [dynamic value][data] cannot be decoded successfully,
  /// then null is returned. However, if [allowNull] is false and the [dynamic value][data]
  /// cannot be decoded successfully, then an [UnimplementedError] is thrown.
  ///
  /// The [allowNull] is very handy when an API changes and a new enum value is added or removed,
  /// and users are still using an old app with the old code.
  RegisterRequestPlatformEnum? decode(dynamic data, {bool allowNull = true}) {
    if (data is RegisterRequestPlatformEnum) {
      return data;
    }
    if (data != null) {
      switch (data) {
        case r'ios':
          return RegisterRequestPlatformEnum.ios;
        case r'android':
          return RegisterRequestPlatformEnum.android;
        default:
          if (!allowNull) {
            throw ArgumentError('Unknown enum value to decode: $data');
          }
      }
    }
    return null;
  }

  /// The singleton instance of this transformer.
  static RegisterRequestPlatformEnumTypeTransformer? _instance;
}
