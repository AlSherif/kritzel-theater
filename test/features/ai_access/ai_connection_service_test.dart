// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_connection.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';

import 'support.dart';

/// Connecting, checking and disconnecting the key (ADR-0016 items 3 and 4).
void main() {
  const info = KeyInfo(label: 'Kritzel-Theater', limitUsd: 5, usageUsd: 0.5);

  test('a pasted key is trimmed, checked, then stored', () async {
    final keys = MemoryKeyStore();
    final provider = FakeProvider(info: info);
    final service = AiConnectionService(keys: keys, provider: provider);
    final connected = await service.connectWithKey('  sk-or-v1-abc \n');
    expect(provider.calls, ['checkKey sk-or-v1-abc']);
    expect(keys.key, 'sk-or-v1-abc');
    expect(connected.info, same(info));
  });

  test('a key that fails the check is not stored', () async {
    for (final failure in [const AiInvalidKey(), const AiOffline()]) {
      final keys = MemoryKeyStore();
      final service = AiConnectionService(
          keys: keys, provider: FakeProvider(failure: failure));
      await expectLater(
          service.connectWithKey('sk-or-v1-bad'), throwsA(same(failure)));
      expect(keys.key, isNull);
    }
    final keys = MemoryKeyStore();
    final provider = FakeProvider();
    await expectLater(
        AiConnectionService(keys: keys, provider: provider)
            .connectWithKey('   '),
        throwsA(isA<AiInvalidKey>()));
    expect(provider.calls, isEmpty);
  });

  test('a login key is checked and stored like a pasted one', () async {
    final keys = MemoryKeyStore();
    final service =
        AiConnectionService(keys: keys, provider: FakeProvider(info: info));
    final connected =
        await service.connectByLogin(() async => 'sk-or-v1-login');
    expect(keys.key, 'sk-or-v1-login');
    expect(connected.info, same(info));
  });

  test('a login key is kept when only the check fails for another reason',
      () async {
    // It already exists on the parent's account: dropping it would leave an orphan key.
    for (final failure in [
      const AiOffline(),
      const AiProviderUnavailable(),
      const AiRateLimited(),
    ]) {
      final keys = MemoryKeyStore();
      final connected = await AiConnectionService(
              keys: keys, provider: FakeProvider(failure: failure))
          .connectByLogin(() async => 'sk-or-v1-login');
      expect(keys.key, 'sk-or-v1-login');
      expect(connected.info, isNull);
    }
    final keys = MemoryKeyStore();
    await expectLater(
        AiConnectionService(
                keys: keys,
                provider: FakeProvider(failure: const AiInvalidKey()))
            .connectByLogin(() async => 'sk-or-v1-login'),
        throwsA(isA<AiInvalidKey>()));
    expect(keys.key, isNull);
  });

  test('the status tells disconnected, connected, rejected and offline apart',
      () async {
    final keys = MemoryKeyStore();
    final provider = FakeProvider(info: info);
    final service = AiConnectionService(keys: keys, provider: provider);
    expect(await service.status(), isA<AiDisconnected>());
    expect(provider.calls, isEmpty);

    keys.key = 'sk';
    expect(await service.status(),
        isA<AiConnected>().having((state) => state.info, 'info', same(info)));
    provider.failure = const AiInvalidKey();
    expect(await service.status(), isA<AiKeyRejected>());
    provider.failure = const AiOffline();
    expect(await service.status(),
        isA<AiConnected>().having((state) => state.info, 'info', isNull));
  });

  test('disconnect deletes the key', () async {
    final keys = MemoryKeyStore('sk');
    await AiConnectionService(keys: keys, provider: FakeProvider())
        .disconnect();
    expect(keys.key, isNull);
  });
}
