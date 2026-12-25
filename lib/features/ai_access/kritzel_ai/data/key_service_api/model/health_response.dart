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

class HealthResponse {
  /// Returns a new [HealthResponse] instance.
  HealthResponse({
    required this.ok,
    required this.version,
  });

  bool ok;

  String version;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HealthResponse && other.ok == ok && other.version == version;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (ok.hashCode) + (version.hashCode);

  @override
  String toString() => 'HealthResponse[ok=$ok, version=$version]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'ok'] = this.ok;
    json[r'version'] = this.version;
    return json;
  }

  /// Returns a new [HealthResponse] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static HealthResponse? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'ok'),
            'Required key "HealthResponse[ok]" is missing from JSON.');
        assert(json[r'ok'] != null,
            'Required key "HealthResponse[ok]" has a null value in JSON.');
        assert(json.containsKey(r'version'),
            'Required key "HealthResponse[version]" is missing from JSON.');
        assert(json[r'version'] != null,
            'Required key "HealthResponse[version]" has a null value in JSON.');
        return true;
      }());

      return HealthResponse(
        ok: mapValueOfType<bool>(json, r'ok')!,
        version: mapValueOfType<String>(json, r'version')!,
      );
    }
    return null;
  }

  static List<HealthResponse> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <HealthResponse>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = HealthResponse.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, HealthResponse> mapFromJson(dynamic json) {
    final map = <String, HealthResponse>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = HealthResponse.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of HealthResponse-objects as value to a dart map
  static Map<String, List<HealthResponse>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<HealthResponse>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = HealthResponse.listFromJson(
          entry.value,
          growable: growable,
        );
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'ok',
    'version',
  };
}
