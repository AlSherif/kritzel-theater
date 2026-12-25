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

class RegisterResponse {
  /// Returns a new [RegisterResponse] instance.
  RegisterResponse({
    required this.openRouterKey,
    required this.installSecret,
    required this.allowance,
  });

  /// The install's OpenRouter key, returned only here.
  String openRouterKey;

  /// Authenticates later calls (Authorization: Bearer); unchanged on a rotation.
  String installSecret;

  Allowance allowance;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RegisterResponse &&
          other.openRouterKey == openRouterKey &&
          other.installSecret == installSecret &&
          other.allowance == allowance;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (openRouterKey.hashCode) +
      (installSecret.hashCode) +
      (allowance.hashCode);

  @override
  String toString() =>
      'RegisterResponse[openRouterKey=$openRouterKey, installSecret=$installSecret, allowance=$allowance]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'openRouterKey'] = this.openRouterKey;
    json[r'installSecret'] = this.installSecret;
    json[r'allowance'] = this.allowance;
    return json;
  }

  /// Returns a new [RegisterResponse] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static RegisterResponse? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'openRouterKey'),
            'Required key "RegisterResponse[openRouterKey]" is missing from JSON.');
        assert(json[r'openRouterKey'] != null,
            'Required key "RegisterResponse[openRouterKey]" has a null value in JSON.');
        assert(json.containsKey(r'installSecret'),
            'Required key "RegisterResponse[installSecret]" is missing from JSON.');
        assert(json[r'installSecret'] != null,
            'Required key "RegisterResponse[installSecret]" has a null value in JSON.');
        assert(json.containsKey(r'allowance'),
            'Required key "RegisterResponse[allowance]" is missing from JSON.');
        assert(json[r'allowance'] != null,
            'Required key "RegisterResponse[allowance]" has a null value in JSON.');
        return true;
      }());

      return RegisterResponse(
        openRouterKey: mapValueOfType<String>(json, r'openRouterKey')!,
        installSecret: mapValueOfType<String>(json, r'installSecret')!,
        allowance: Allowance.fromJson(json[r'allowance'])!,
      );
    }
    return null;
  }

  static List<RegisterResponse> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <RegisterResponse>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = RegisterResponse.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, RegisterResponse> mapFromJson(dynamic json) {
    final map = <String, RegisterResponse>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = RegisterResponse.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of RegisterResponse-objects as value to a dart map
  static Map<String, List<RegisterResponse>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<RegisterResponse>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = RegisterResponse.listFromJson(
          entry.value,
          growable: growable,
        );
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'openRouterKey',
    'installSecret',
    'allowance',
  };
}
