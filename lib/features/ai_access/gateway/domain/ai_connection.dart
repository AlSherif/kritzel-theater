// SPDX-License-Identifier: AGPL-3.0-or-later

import 'ai_failure.dart';
import 'ai_ports.dart';

/// The connection to the provider as the settings show it.
sealed class AiConnectionState {
  const AiConnectionState();
}

/// No key on this device.
final class AiDisconnected extends AiConnectionState {
  const AiDisconnected();
}

/// The parent is signing in on OpenRouter's page.
final class AiWaitingForLogin extends AiConnectionState {
  const AiWaitingForLogin();
}

/// A key is stored and the provider accepted it; [info] is null when it couldn't be checked
/// right now (offline).
final class AiConnected extends AiConnectionState {
  const AiConnected(this.info);

  final KeyInfo? info;
}

/// A key is stored but the provider no longer accepts it: reconnect.
final class AiKeyRejected extends AiConnectionState {
  const AiKeyRejected();
}

/// Why connecting failed.
enum LoginError {
  /// The parent closed the login or pressed Cancel.
  cancelled,

  /// No answer from OpenRouter's page within the time limit.
  timedOut,

  /// The parent declined, or the callback came without a code.
  denied,

  /// OpenRouter refused the code exchange (expired, used or wrong code).
  exchangeFailed,

  /// The browser couldn't be opened.
  noBrowser,
}

/// A failed login.
final class LoginFailure implements Exception {
  const LoginFailure(this.reason);

  final LoginError reason;

  @override
  String toString() => 'LoginFailure(${reason.name})';
}

/// Connecting, checking and disconnecting the provider key (ADR-0016 items 3 and 4): a key is
/// checked with the provider before it is stored; a failed check stores nothing.
final class AiConnectionService {
  AiConnectionService({required KeyStore keys, required AiProvider provider})
      : _keys = keys,
        _provider = provider;

  final KeyStore _keys;
  final AiProvider _provider;

  /// The current state: no key, accepted (with the key's details when the check succeeds) or
  /// rejected.
  Future<AiConnectionState> status() async {
    final key = await _keys.read();
    if (key == null) return const AiDisconnected();
    try {
      return AiConnected(await _provider.keyStatus(key));
    } on AiInvalidKey {
      return const AiKeyRejected();
    } on AiFailure {
      return const AiConnected(null);
    }
  }

  /// Checks a pasted or received [key] and stores it. Throws [AiInvalidKey] for an empty or
  /// rejected key, or another [AiFailure]; nothing is stored then.
  Future<AiConnected> connectWithKey(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) throw const AiInvalidKey();
    final info = await _provider.keyStatus(trimmed);
    await _keys.write(trimmed);
    return AiConnected(info);
  }

  /// Runs [login] (which returns a new key from OpenRouter) and stores the key. The key is
  /// checked like a pasted one, but only a rejection ([AiInvalidKey]) discards it: the key
  /// already exists on the parent's account, so a check that fails for another reason
  /// (offline, rate limit, provider down) keeps it, shown as connected but unchecked, instead
  /// of leaving an orphan key behind.
  Future<AiConnected> connectByLogin(Future<String> Function() login) async {
    final key = (await login()).trim();
    if (key.isEmpty) throw const AiInvalidKey();
    KeyInfo? info;
    try {
      info = await _provider.keyStatus(key);
    } on AiInvalidKey {
      rethrow;
    } on AiFailure {
      info = null;
    }
    await _keys.write(key);
    return AiConnected(info);
  }

  /// Deletes the key on this device (the parent can also delete it on OpenRouter).
  Future<void> disconnect() => _keys.delete();
}
