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

class DeleteKeyResponse {
  /// Returns a new [DeleteKeyResponse] instance.
  DeleteKeyResponse({
    required this.deleted,
  });

  bool deleted;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeleteKeyResponse && other.deleted == deleted;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (deleted.hashCode);

  @override
  String toString() => 'DeleteKeyResponse[deleted=$deleted]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'deleted'] = this.deleted;
    return json;
  }

  /// Returns a new [DeleteKeyResponse] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static DeleteKeyResponse? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'deleted'),
            'Required key "DeleteKeyResponse[deleted]" is missing from JSON.');
        assert(json[r'deleted'] != null,
            'Required key "DeleteKeyResponse[deleted]" has a null value in JSON.');
        return true;
      }());

      return DeleteKeyResponse(
        deleted: mapValueOfType<bool>(json, r'deleted')!,
      );
    }
    return null;
  }

  static List<DeleteKeyResponse> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <DeleteKeyResponse>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = DeleteKeyResponse.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, DeleteKeyResponse> mapFromJson(dynamic json) {
    final map = <String, DeleteKeyResponse>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = DeleteKeyResponse.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of DeleteKeyResponse-objects as value to a dart map
  static Map<String, List<DeleteKeyResponse>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<DeleteKeyResponse>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = DeleteKeyResponse.listFromJson(
          entry.value,
          growable: growable,
        );
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'deleted',
  };
}
