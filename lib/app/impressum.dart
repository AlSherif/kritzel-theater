// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter/services.dart'
    show AssetBundle, AssetManifest, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Impressum (§ 5 DDG) and the trader details the app shows on "About and legal" (plan
/// privacy-and-store-texts): read from `assets/legal/impressum.json`, the one source the website
/// is built from too (`scripts/build_website.py`). The repository is public (owner, 2026-12-26:
/// option B), so the owner's private details (name, street, postal code, city, phone) stay `<<…>>`
/// placeholders there and come from the git-ignored `assets/legal/impressum.local.json`, merged
/// over it when a build bundles it ([loadImpressum]). `scripts/check_release_texts.py` refuses a
/// store release while a placeholder is left.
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

/// The committed asset the Impressum is read from (placeholders in the private fields).
const impressumAsset = 'assets/legal/impressum.json';

/// The owner's private details, git-ignored and bundled only when the file exists at build time
/// (the pubspec names the folder `assets/legal/`; `scripts/write_impressum_local.py` writes it).
const impressumLocalAsset = 'assets/legal/impressum.local.json';

/// [committed] with [local]'s fields over it; keys starting with `_` (comments) stay the committed
/// file's.
Map<String, Object?> mergeImpressum(
        Map<String, Object?> committed, Map<String, Object?>? local) =>
    {
      ...committed,
      if (local != null)
        for (final MapEntry(:key, :value) in local.entries)
          if (!key.startsWith('_')) key: value,
    };

/// The Impressum from [bundle]: [impressumAsset] with [impressumLocalAsset] merged over it when
/// the build bundled one (its asset manifest lists it: the build's own record, unlike a file a
/// stale build folder may still hold). A build without it (development, CI) shows the
/// placeholders; a bundled local file that is broken is an error, never silently skipped.
Future<Impressum> loadImpressum(AssetBundle bundle) async {
  Map<String, Object?> read(String text, String name) =>
      switch (jsonDecode(text)) {
        final Map<String, Object?> json => json,
        _ => throw FormatException('$name: not an object'),
      };
  final committed =
      read(await bundle.loadString(impressumAsset), 'impressum.json');
  final manifest = await AssetManifest.loadFromAssetBundle(bundle);
  final local = manifest.listAssets().contains(impressumLocalAsset)
      ? read(
          await bundle.loadString(impressumLocalAsset), 'impressum.local.json')
      : null;
  return Impressum.fromJson(mergeImpressum(committed, local));
}

/// The app's Impressum, read once from the bundle ([loadImpressum]).
final impressumProvider =
    FutureProvider<Impressum>((ref) => loadImpressum(rootBundle));
