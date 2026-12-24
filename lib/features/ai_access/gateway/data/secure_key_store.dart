// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/ai_ports.dart';

/// The provider key in the device's secure storage (Keychain / Keystore), and nowhere else
/// (ADR-0016 item 4). On iOS it stays on this device (no iCloud Keychain, no backup to another
/// device).
/// The entry is the chosen provider definition's `keyEntry` (OpenRouter's own key:
/// `ai_access.openrouter_key`, as before plan provider-port).
final class SecureKeyStore implements KeyStore {
  SecureKeyStore(
      [FlutterSecureStorage? storage, Future<String> Function()? entry])
      : _entry = entry ?? (() async => defaultEntry),
        _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(
                  accessibility:
                      KeychainAccessibility.first_unlock_this_device),
            );

  final FlutterSecureStorage _storage;
  final Future<String> Function() _entry;

  /// The entry of the built-in OpenRouter definition.
  static const defaultEntry = 'ai_access.openrouter_key';

  @override
  Future<String?> read() async => _storage.read(key: await _entry());

  @override
  Future<void> write(String key) async =>
      _storage.write(key: await _entry(), value: key);

  @override
  Future<void> delete() async => _storage.delete(key: await _entry());
}
