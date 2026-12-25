// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/kritzel_ai/data/generated_key_service.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/kritzel_ai_registration_use_case.dart';

import 'fakes.dart';

/// Plan kritzel-ai-provider, decision 5: the generated client and the registration against the
/// key service running locally (`wrangler dev --local`, local D1, a fake OpenRouter management
/// API on localhost; never the deployed service). Skipped unless `KRITZEL_KEY_SERVICE_LOCAL` names
/// the local address (`http://127.0.0.1:8787`) and `KRITZEL_KEY_SERVICE_INVITES` two unused invite
/// codes of that local database, comma-separated (made with `services/key_service/scripts/make_invites.ts`
/// and the local pepper). The steps are in the plan's execution notes.
void main() {
  final url = Platform.environment['KRITZEL_KEY_SERVICE_LOCAL'];
  final invites =
      Platform.environment['KRITZEL_KEY_SERVICE_INVITES']?.split(',') ?? [];
  final skip = url == null || invites.length < 2
      ? 'set KRITZEL_KEY_SERVICE_LOCAL and KRITZEL_KEY_SERVICE_INVITES to run it'
      : null;

  test('register without attestation, with an invite, rotate and redeem',
      skip: skip, () async {
    final uri = Uri.parse(url!);
    expect(uri.host, anyOf('127.0.0.1', 'localhost'),
        reason: 'only a local key service');
    final client = http.Client();
    addTearDown(client.close);
    final service = GeneratedKeyService(uri, client: client);
    final vault = MemoryVault();
    final registration = KritzelAiRegistration(
        service: service,
        attestation: FakeAttestation(platform: 'android'),
        vault: vault);

    // No attestation and no code: the service asks for an invite code.
    await expectLater(
        registration.register(),
        throwsA(isA<KritzelAiFailure>().having(
            (f) => f.problem, 'problem', KritzelAiProblem.deviceNotChecked)));
    expect(vault.credentials.key, isNull);

    // With an invite code: a key, the install secret and a monthly allowance.
    final first = await registration.register(inviteCode: invites[0]);
    expect(first.kind, 'invite');
    expect(first.monthly, isTrue);
    final key = vault.credentials.key;
    final secret = vault.credentials.installSecret;
    expect(key, isNotNull);
    expect(secret, isNotNull);

    // The same code again for the same install is no new use: the service answers its allowance.
    final again = await service.redeemInvite(
        installId: vault.credentials.installId!,
        installSecret: secret!,
        inviteCode: invites[0]);
    expect(again.kind, 'invite');

    // Registering again with the stored secret rotates the key; the install secret stays.
    await registration.register();
    expect(vault.credentials.key, isNot(key));
    expect(vault.credentials.installSecret, secret);

    // A second code is redeemed for the install.
    final redeemed = await registration.redeemInvite(invites[1]);
    expect(redeemed.kind, 'invite');
  });
}
