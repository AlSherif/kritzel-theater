// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/ai_ports.dart';

/// The provider key in the device's secure storage (Keychain / Keystore), and nowhere else
/// (ADR-0016 item 4). On iOS it stays on this device (no iCloud Keychain, no backup to another
/// device).
final class SecureKeyStore implements KeyStore {
  SecureKeyStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(
                  accessibility:
                      KeychainAccessibility.first_unlock_this_device),
            );

  final FlutterSecureStorage _storage;

  static const _key = 'ai_access.openrouter_key';

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String key) => _storage.write(key: _key, value: key);

  @override
  Future<void> delete() => _storage.delete(key: _key);
}
