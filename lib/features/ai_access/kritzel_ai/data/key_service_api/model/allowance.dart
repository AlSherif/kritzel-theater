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

class Allowance {
  /// Returns a new [Allowance] instance.
  Allowance({
    required this.kind,
    required this.limitUsd,
    required this.resets,
    this.periodEnd,
  });

  /// Clients keep a kind they don't know.
  AllowanceKindEnum kind;

  /// The allowance in USD (a subscription's: per period).
  num limitUsd;

  /// monthly: on the 1st (UTC); never: a one-off amount; period: with each period of the store subscription.
  AllowanceResetsEnum resets;

  /// The subscription period's last day, YYYY-MM-DD (UTC); only for `period`.
  ///
  /// Please note: This property should have been non-nullable! Since the specification file
  /// does not include a default value (using the "default:" property), however, the generated
  /// source code must fall back to having a nullable type.
  /// Consider adding a "default:" property in the specification file to hide this note.
  ///
  String? periodEnd;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Allowance &&
          other.kind == kind &&
          other.limitUsd == limitUsd &&
          other.resets == resets &&
          other.periodEnd == periodEnd;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (kind.hashCode) +
      (limitUsd.hashCode) +
      (resets.hashCode) +
      (periodEnd == null ? 0 : periodEnd!.hashCode);

  @override
  String toString() =>
      'Allowance[kind=$kind, limitUsd=$limitUsd, resets=$resets, periodEnd=$periodEnd]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'kind'] = this.kind;
    json[r'limitUsd'] = this.limitUsd;
    json[r'resets'] = this.resets;
    if (this.periodEnd != null) {
      json[r'periodEnd'] = this.periodEnd;
    } else {
      json[r'periodEnd'] = null;
    }
    return json;
  }

  /// Returns a new [Allowance] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static Allowance? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'kind'),
            'Required key "Allowance[kind]" is missing from JSON.');
        assert(json[r'kind'] != null,
            'Required key "Allowance[kind]" has a null value in JSON.');
        assert(json.containsKey(r'limitUsd'),
            'Required key "Allowance[limitUsd]" is missing from JSON.');
        assert(json[r'limitUsd'] != null,
            'Required key "Allowance[limitUsd]" has a null value in JSON.');
        assert(json.containsKey(r'resets'),
            'Required key "Allowance[resets]" is missing from JSON.');
        assert(json[r'resets'] != null,
            'Required key "Allowance[resets]" has a null value in JSON.');
        return true;
      }());

      return Allowance(
        kind: AllowanceKindEnum.fromJson(json[r'kind'])!,
        limitUsd: num.parse('${json[r'limitUsd']}'),
        resets: AllowanceResetsEnum.fromJson(json[r'resets'])!,
        periodEnd: mapValueOfType<String>(json, r'periodEnd'),
      );
    }
    return null;
  }

  static List<Allowance> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <Allowance>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = Allowance.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, Allowance> mapFromJson(dynamic json) {
    final map = <String, Allowance>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = Allowance.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of Allowance-objects as value to a dart map
  static Map<String, List<Allowance>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<Allowance>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = Allowance.listFromJson(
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
    'limitUsd',
    'resets',
  };
}

/// Clients keep a kind they don't know.
enum AllowanceKindEnum {
  invite._(r'invite'),
  starter._(r'starter'),
  subscription._(r'subscription'),
  ;

  /// Instantiate a new enum with the provided value.
  const AllowanceKindEnum._(this._value);

  /// The underlying value of this enum member.
  final String _value;

  @override
  String toString() => _value;

  /// Encodes this enum as a value suitable for JSON.
  String toJson() => _value;

  /// Returns the instance of [AllowanceKindEnum] that was successfully decoded
  /// from the passed [value] on success, null otherwise.
  static AllowanceKindEnum? fromJson(dynamic value) =>
      AllowanceKindEnumTypeTransformer().decode(value);

  /// Returns a [List] containing instances of [AllowanceKindEnum]
  /// that were successfully decoded from the passed [JSON][json].
  static List<AllowanceKindEnum> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <AllowanceKindEnum>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = AllowanceKindEnum.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }
}

/// Transformation class that can [encode] an instance of [AllowanceKindEnum] to String,
/// and [decode] dynamic data back to [AllowanceKindEnum].
class AllowanceKindEnumTypeTransformer {
  factory AllowanceKindEnumTypeTransformer() =>
      _instance ??= const AllowanceKindEnumTypeTransformer._();

  const AllowanceKindEnumTypeTransformer._();

  String encode(AllowanceKindEnum data) => data._value;

  /// Returns the instance of [AllowanceKindEnum] that was successfully decoded
  /// from the passed [data] value on success, null otherwise.
  ///
  /// If [allowNull] is true and the [dynamic value][data] cannot be decoded successfully,
  /// then null is returned. However, if [allowNull] is false and the [dynamic value][data]
  /// cannot be decoded successfully, then an [UnimplementedError] is thrown.
  ///
  /// The [allowNull] is very handy when an API changes and a new enum value is added or removed,
  /// and users are still using an old app with the old code.
  AllowanceKindEnum? decode(dynamic data, {bool allowNull = true}) {
    if (data is AllowanceKindEnum) {
      return data;
    }
    if (data != null) {
      switch (data) {
        case r'invite':
          return AllowanceKindEnum.invite;
        case r'starter':
          return AllowanceKindEnum.starter;
        case r'subscription':
          return AllowanceKindEnum.subscription;
        default:
          if (!allowNull) {
            throw ArgumentError('Unknown enum value to decode: $data');
          }
      }
    }
    return null;
  }

  /// The singleton instance of this transformer.
  static AllowanceKindEnumTypeTransformer? _instance;
}

/// monthly: on the 1st (UTC); never: a one-off amount; period: with each period of the store subscription.
enum AllowanceResetsEnum {
  monthly._(r'monthly'),
  never._(r'never'),
  period._(r'period'),
  ;

  /// Instantiate a new enum with the provided value.
  const AllowanceResetsEnum._(this._value);

  /// The underlying value of this enum member.
  final String _value;

  @override
  String toString() => _value;

  /// Encodes this enum as a value suitable for JSON.
  String toJson() => _value;

  /// Returns the instance of [AllowanceResetsEnum] that was successfully decoded
  /// from the passed [value] on success, null otherwise.
  static AllowanceResetsEnum? fromJson(dynamic value) =>
      AllowanceResetsEnumTypeTransformer().decode(value);

  /// Returns a [List] containing instances of [AllowanceResetsEnum]
  /// that were successfully decoded from the passed [JSON][json].
  static List<AllowanceResetsEnum> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <AllowanceResetsEnum>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = AllowanceResetsEnum.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }
}

/// Transformation class that can [encode] an instance of [AllowanceResetsEnum] to String,
/// and [decode] dynamic data back to [AllowanceResetsEnum].
class AllowanceResetsEnumTypeTransformer {
  factory AllowanceResetsEnumTypeTransformer() =>
      _instance ??= const AllowanceResetsEnumTypeTransformer._();

  const AllowanceResetsEnumTypeTransformer._();

  String encode(AllowanceResetsEnum data) => data._value;

  /// Returns the instance of [AllowanceResetsEnum] that was successfully decoded
  /// from the passed [data] value on success, null otherwise.
  ///
  /// If [allowNull] is true and the [dynamic value][data] cannot be decoded successfully,
  /// then null is returned. However, if [allowNull] is false and the [dynamic value][data]
  /// cannot be decoded successfully, then an [UnimplementedError] is thrown.
  ///
  /// The [allowNull] is very handy when an API changes and a new enum value is added or removed,
  /// and users are still using an old app with the old code.
  AllowanceResetsEnum? decode(dynamic data, {bool allowNull = true}) {
    if (data is AllowanceResetsEnum) {
      return data;
    }
    if (data != null) {
      switch (data) {
        case r'monthly':
          return AllowanceResetsEnum.monthly;
        case r'never':
          return AllowanceResetsEnum.never;
        case r'period':
          return AllowanceResetsEnum.period;
        default:
          if (!allowNull) {
            throw ArgumentError('Unknown enum value to decode: $data');
          }
      }
    }
    return null;
  }

  /// The singleton instance of this transformer.
  static AllowanceResetsEnumTypeTransformer? _instance;
}
