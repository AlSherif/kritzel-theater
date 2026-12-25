// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/install_id.dart';
import '../domain/kritzel_ai_ports.dart';

/// Kritzel AI's install id, key and install secret in the device's secure storage (Keychain /
/// Keystore) and nowhere else, like the own key (ADR-0016 item 4, ADR-0027); on iOS they stay on
/// this device (no iCloud Keychain, no backup to another device). The key's entry is the
/// `kritzel-ai` definition's `keyEntry` (`assets/ai_access/providers.json`), so the gateway sends
/// with it (a test checks both name the same entry).
final class SecureKritzelAiVault implements KritzelAiVault {
  SecureKritzelAiVault([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(
                  accessibility:
                      KeychainAccessibility.first_unlock_this_device),
            );

  final FlutterSecureStorage _storage;

  static const installIdEntry = 'ai_access.kritzelAi.installId';
  static const keyEntry = 'ai_access.kritzelAi.key';
  static const secretEntry = 'ai_access.kritzelAi.secret';
  static const monthlyEntry = 'ai_access.kritzelAi.monthly';
  static const periodEndEntry = 'ai_access.kritzelAi.periodEnd';

  /// Every entry it writes.
  static const entries = [
    installIdEntry,
    keyEntry,
    secretEntry,
    monthlyEntry,
    periodEndEntry
  ];

  /// The entries a disconnect forgets (the install id and secret stay).
  static const keyEntries = [keyEntry, monthlyEntry, periodEndEntry];

  @override
  Future<KritzelAiCredentials> read() async {
    final monthly = await _storage.read(key: monthlyEntry);
    return KritzelAiCredentials(
      installId: InstallId.tryParse(await _storage.read(key: installIdEntry)),
      key: await _storage.read(key: keyEntry),
      installSecret: await _storage.read(key: secretEntry),
      monthly: monthly == null ? null : monthly == 'true',
      periodEnd: await _storage.read(key: periodEndEntry),
    );
  }

  @override
  Future<void> saveInstallId(InstallId id) =>
      _storage.write(key: installIdEntry, value: id.value);

  @override
  Future<void> saveRegistration(
      {required String key,
      required String installSecret,
      required bool monthly}) async {
    // The secret first: with it a lost key can be rotated, a key without it could not.
    await _storage.write(key: secretEntry, value: installSecret);
    await _storage.write(key: keyEntry, value: key);
    await _storage.write(key: monthlyEntry, value: '$monthly');
  }

  @override
  Future<void> saveMonthly(bool monthly) =>
      _storage.write(key: monthlyEntry, value: '$monthly');

  @override
  Future<void> savePeriodEnd(String? periodEnd) => periodEnd == null
      ? _storage.delete(key: periodEndEntry)
      : _storage.write(key: periodEndEntry, value: periodEnd);

  @override
  Future<void> clearKey() async {
    for (final entry in keyEntries) {
      await _storage.delete(key: entry);
    }
  }

  @override
  Future<void> clear() async {
    for (final entry in entries) {
      await _storage.delete(key: entry);
    }
  }
}
