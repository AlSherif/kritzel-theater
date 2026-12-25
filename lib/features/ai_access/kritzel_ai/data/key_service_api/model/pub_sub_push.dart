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

class PubSubPush {
  /// Returns a new [PubSubPush] instance.
  PubSubPush({
    required this.message,
    this.subscription,
  });

  PubSubPushMessage message;

  ///
  /// Please note: This property should have been non-nullable! Since the specification file
  /// does not include a default value (using the "default:" property), however, the generated
  /// source code must fall back to having a nullable type.
  /// Consider adding a "default:" property in the specification file to hide this note.
  ///
  String? subscription;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PubSubPush &&
          other.message == message &&
          other.subscription == subscription;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (message.hashCode) + (subscription == null ? 0 : subscription!.hashCode);

  @override
  String toString() =>
      'PubSubPush[message=$message, subscription=$subscription]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'message'] = this.message;
    if (this.subscription != null) {
      json[r'subscription'] = this.subscription;
    } else {
      json[r'subscription'] = null;
    }
    return json;
  }

  /// Returns a new [PubSubPush] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PubSubPush? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'message'),
            'Required key "PubSubPush[message]" is missing from JSON.');
        assert(json[r'message'] != null,
            'Required key "PubSubPush[message]" has a null value in JSON.');
        return true;
      }());

      return PubSubPush(
        message: PubSubPushMessage.fromJson(json[r'message'])!,
        subscription: mapValueOfType<String>(json, r'subscription'),
      );
    }
    return null;
  }

  static List<PubSubPush> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <PubSubPush>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PubSubPush.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PubSubPush> mapFromJson(dynamic json) {
    final map = <String, PubSubPush>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PubSubPush.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PubSubPush-objects as value to a dart map
  static Map<String, List<PubSubPush>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<PubSubPush>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PubSubPush.listFromJson(
          entry.value,
          growable: growable,
        );
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'message',
  };
}
