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

class PurchaseRequest {
  /// Returns a new [PurchaseRequest] instance.
  PurchaseRequest({
    required this.installId,
    required this.store,
    this.signedTransaction,
    this.purchaseToken,
  });

  String installId;

  PurchaseRequestStoreEnum store;

  /// appStore: StoreKit 2's signed transaction (JWS) of the subscription.
  ///
  /// Please note: This property should have been non-nullable! Since the specification file
  /// does not include a default value (using the "default:" property), however, the generated
  /// source code must fall back to having a nullable type.
  /// Consider adding a "default:" property in the specification file to hide this note.
  ///
  String? signedTransaction;

  /// googlePlay: the subscription's purchase token.
  ///
  /// Please note: This property should have been non-nullable! Since the specification file
  /// does not include a default value (using the "default:" property), however, the generated
  /// source code must fall back to having a nullable type.
  /// Consider adding a "default:" property in the specification file to hide this note.
  ///
  String? purchaseToken;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PurchaseRequest &&
          other.installId == installId &&
          other.store == store &&
          other.signedTransaction == signedTransaction &&
          other.purchaseToken == purchaseToken;

  @override
  int get hashCode =>
      // ignore: unnecessary_parenthesis
      (installId.hashCode) +
      (store.hashCode) +
      (signedTransaction == null ? 0 : signedTransaction!.hashCode) +
      (purchaseToken == null ? 0 : purchaseToken!.hashCode);

  @override
  String toString() =>
      'PurchaseRequest[installId=$installId, store=$store, signedTransaction=$signedTransaction, purchaseToken=$purchaseToken]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json[r'installId'] = this.installId;
    json[r'store'] = this.store;
    if (this.signedTransaction != null) {
      json[r'signedTransaction'] = this.signedTransaction;
    } else {
      json[r'signedTransaction'] = null;
    }
    if (this.purchaseToken != null) {
      json[r'purchaseToken'] = this.purchaseToken;
    } else {
      json[r'purchaseToken'] = null;
    }
    return json;
  }

  /// Returns a new [PurchaseRequest] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PurchaseRequest? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'installId'),
            'Required key "PurchaseRequest[installId]" is missing from JSON.');
        assert(json[r'installId'] != null,
            'Required key "PurchaseRequest[installId]" has a null value in JSON.');
        assert(json.containsKey(r'store'),
            'Required key "PurchaseRequest[store]" is missing from JSON.');
        assert(json[r'store'] != null,
            'Required key "PurchaseRequest[store]" has a null value in JSON.');
        return true;
      }());

      return PurchaseRequest(
        installId: mapValueOfType<String>(json, r'installId')!,
        store: PurchaseRequestStoreEnum.fromJson(json[r'store'])!,
        signedTransaction: mapValueOfType<String>(json, r'signedTransaction'),
        purchaseToken: mapValueOfType<String>(json, r'purchaseToken'),
      );
    }
    return null;
  }

  static List<PurchaseRequest> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <PurchaseRequest>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PurchaseRequest.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PurchaseRequest> mapFromJson(dynamic json) {
    final map = <String, PurchaseRequest>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PurchaseRequest.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PurchaseRequest-objects as value to a dart map
  static Map<String, List<PurchaseRequest>> mapListFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final map = <String, List<PurchaseRequest>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PurchaseRequest.listFromJson(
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
    'store',
  };
}

enum PurchaseRequestStoreEnum {
  appStore._(r'appStore'),
  googlePlay._(r'googlePlay'),
  ;

  /// Instantiate a new enum with the provided value.
  const PurchaseRequestStoreEnum._(this._value);

  /// The underlying value of this enum member.
  final String _value;

  @override
  String toString() => _value;

  /// Encodes this enum as a value suitable for JSON.
  String toJson() => _value;

  /// Returns the instance of [PurchaseRequestStoreEnum] that was successfully decoded
  /// from the passed [value] on success, null otherwise.
  static PurchaseRequestStoreEnum? fromJson(dynamic value) =>
      PurchaseRequestStoreEnumTypeTransformer().decode(value);

  /// Returns a [List] containing instances of [PurchaseRequestStoreEnum]
  /// that were successfully decoded from the passed [JSON][json].
  static List<PurchaseRequestStoreEnum> listFromJson(
    dynamic json, {
    bool growable = false,
  }) {
    final result = <PurchaseRequestStoreEnum>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PurchaseRequestStoreEnum.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }
}

/// Transformation class that can [encode] an instance of [PurchaseRequestStoreEnum] to String,
/// and [decode] dynamic data back to [PurchaseRequestStoreEnum].
class PurchaseRequestStoreEnumTypeTransformer {
  factory PurchaseRequestStoreEnumTypeTransformer() =>
      _instance ??= const PurchaseRequestStoreEnumTypeTransformer._();

  const PurchaseRequestStoreEnumTypeTransformer._();

  String encode(PurchaseRequestStoreEnum data) => data._value;

  /// Returns the instance of [PurchaseRequestStoreEnum] that was successfully decoded
  /// from the passed [data] value on success, null otherwise.
  ///
  /// If [allowNull] is true and the [dynamic value][data] cannot be decoded successfully,
  /// then null is returned. However, if [allowNull] is false and the [dynamic value][data]
  /// cannot be decoded successfully, then an [UnimplementedError] is thrown.
  ///
  /// The [allowNull] is very handy when an API changes and a new enum value is added or removed,
  /// and users are still using an old app with the old code.
  PurchaseRequestStoreEnum? decode(dynamic data, {bool allowNull = true}) {
    if (data is PurchaseRequestStoreEnum) {
      return data;
    }
    if (data != null) {
      switch (data) {
        case r'appStore':
          return PurchaseRequestStoreEnum.appStore;
        case r'googlePlay':
          return PurchaseRequestStoreEnum.googlePlay;
        default:
          if (!allowNull) {
            throw ArgumentError('Unknown enum value to decode: $data');
          }
      }
    }
    return null;
  }

  /// The singleton instance of this transformer.
  static PurchaseRequestStoreEnumTypeTransformer? _instance;
}
