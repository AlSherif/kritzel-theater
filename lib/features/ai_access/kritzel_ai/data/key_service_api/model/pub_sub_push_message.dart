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

class PubSubPushMessage {
  /// Returns a new [PubSubPushMessage] instance.
  PubSubPushMessage({
    required this.data,
    this.messageId,
    this.publishTime,
  });

  /// Base64 JSON of the DeveloperNotification.
  String data;

  ///
  /// Please note: This property should have been non-nullable! Since the specification file
  /// does not include a default value (using the "default:" property), however, the generated
  /// source code must fall back to having a nullable type.
  /// Consider adding a "default:" property in the specification file to hide this note.
  ///
  String? messageId;

  ///
  /// Please note: This property should have been non-nullable! Since the specification file
  /// does not include a default value (using the "default:" property), however, the generated
  /// source code must fall back to having a nullable type.
  /// Consider adding a "default:" property in the specification file to hide this note.
  ///
  String? publishTime;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PubSubPushMessage &&
          other.data == data &&
          other.messageId == messageId &&
          other.publishTime == publishTime;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (data.hashCode) +
      (messageId == null ? 0 : messageId!.hashCode) +
      (publishTime == null ? 0 : publishTime!.hashCode);

  @override
  String toString() =>
      'PubSubPushMessage[data=$data, messageId=$messageId, publishTime=$publishTime]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'data'] = this.data;
    if (this.messageId != null) {
      json[r'messageId'] = this.messageId;
    } else {
      json[r'messageId'] = null;
    }
    if (this.publishTime != null) {
      json[r'publishTime'] = this.publishTime;
    } else {
      json[r'publishTime'] = null;
    }
    return json;
  }

  /// Returns a new [PubSubPushMessage] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PubSubPushMessage? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'data'),
            'Required key "PubSubPushMessage[data]" is missing from JSON.');
        assert(json[r'data'] != null,
            'Required key "PubSubPushMessage[data]" has a null value in JSON.');
        return true;
      }());

      return PubSubPushMessage(
        data: mapValueOfType<String>(json, r'data')!,
        messageId: mapValueOfType<String>(json, r'messageId'),
        publishTime: mapValueOfType<String>(json, r'publishTime'),
      );
    }
    return null;
  }

  static List<PubSubPushMessage> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <PubSubPushMessage>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PubSubPushMessage.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PubSubPushMessage> mapFromJson(dynamic json) {
    final map = <String, PubSubPushMessage>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PubSubPushMessage.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PubSubPushMessage-objects as value to a dart map
  static Map<String, List<PubSubPushMessage>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<PubSubPushMessage>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PubSubPushMessage.listFromJson(
          entry.value,
          growable: growable,
        );
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'data',
  };
}
