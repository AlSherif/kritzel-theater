// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

/// The app's anonymous install id for Kritzel AI (ADR-0027 decision 7: no personal account): a
/// random UUID (version 4: 122 random bits from [Random.secure]), the format the key service
/// takes. Kept only in the device's secure storage with the key and the install secret, deleted
/// with "Disconnect Kritzel AI".
extension type const InstallId._(String value) {
  /// A new random id.
  factory InstallId.random([Random? random]) {
    final r = random ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
    final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
    return InstallId._(
        '${hex.sublist(0, 4).join()}-${hex.sublist(4, 6).join()}-'
        '${hex.sublist(6, 8).join()}-${hex.sublist(8, 10).join()}-'
        '${hex.sublist(10).join()}');
  }

  /// [value] when it is a UUID as the service takes it, otherwise null (a damaged entry).
  static InstallId? tryParse(String? value) =>
      value != null && _uuid.hasMatch(value) ? InstallId._(value) : null;

  static final _uuid =
      RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
}
