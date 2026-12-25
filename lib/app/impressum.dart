// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Impressum (§ 5 DDG) and the trader details the app shows on "About and legal" (plan
/// privacy-and-store-texts): read from `assets/legal/impressum.json`, the one source the website
/// is built from too (`scripts/build_website.py`). Until the owner fills them, its fields hold
/// `<<…>>` placeholders, which `scripts/check_release_texts.py` refuses for a store release.
final class Impressum {
  const Impressum({
    required this.name,
    required this.street,
    required this.postalCode,
    required this.city,
    required this.country,
    required this.email,
    this.phone,
    this.vatId,
    required this.website,
    required this.source,
  });

  /// Reads the asset's JSON; an empty optional field ([phone], [vatId]) reads as absent, an
  /// unknown key is ignored (ADR-0026).
  factory Impressum.fromJson(Map<String, Object?> json) {
    String text(String key) => switch (json[key]) {
          final String value => value.trim(),
          _ => throw FormatException('impressum.json: "$key" is missing'),
        };
    String? optional(String key) => switch (json[key]) {
          final String value when value.trim().isNotEmpty => value.trim(),
          _ => null,
        };
    return Impressum(
      name: text('name'),
      street: text('street'),
      postalCode: text('postalCode'),
      city: text('city'),
      country: text('country'),
      email: text('email'),
      phone: optional('phone'),
      vatId: optional('vatId'),
      website: text('website'),
      source: text('source'),
    );
  }

  final String name;
  final String street;
  final String postalCode;
  final String city;

  /// ISO 3166-1 alpha-2 (`DE`).
  final String country;
  final String email;
  final String? phone;
  final String? vatId;

  /// The project's website (`https://kritzeltheater.app`).
  final String website;

  /// The source code's repository (AGPL-3.0 § 13).
  final String source;

  /// Whether a `<<…>>` placeholder is still left (the owner's step before a release).
  bool get hasPlaceholders => [
        name,
        street,
        postalCode,
        city,
        country,
        email,
        if (phone case final phone?) phone,
        if (vatId case final vatId?) vatId,
        website,
        source,
      ].any(isPlaceholder);

  /// Whether [value] is (or holds) a `<<…>>` placeholder.
  static bool isPlaceholder(String value) =>
      RegExp(r'<<[^>]*>>').hasMatch(value);
}

/// The asset the Impressum is read from.
const impressumAsset = 'assets/legal/impressum.json';

/// The app's Impressum, read once from [impressumAsset].
final impressumProvider = FutureProvider<Impressum>((ref) async {
  final json = jsonDecode(await rootBundle.loadString(impressumAsset));
  if (json is! Map<String, Object?>) {
    throw const FormatException('impressum.json: not an object');
  }
  return Impressum.fromJson(json);
});
