// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/allowance_view.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/install_id.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/kritzel_ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/kritzel_ai_registration_use_case.dart';

import 'fakes.dart';

void main() {
  late FakeKeyService service;
  late FakeAttestation attestation;
  late MemoryVault vault;

  KritzelAiRegistration registration() => KritzelAiRegistration(
      service: service,
      attestation: attestation,
      vault: vault,
      random: Random(1));

  setUp(() {
    service = FakeKeyService();
    attestation = FakeAttestation();
    vault = MemoryVault();
  });

  group('the first registration', () {
    test('challenge, attestation, register, store', () async {
      final allowance =
          await registration().register(inviteCode: ' ABCD-1234 ');
      expect(service.calls, ['challenge', 'register']);
      expect(attestation.challenges, ['challenge-1']);
      final sent = service.registrations.single;
      expect(InstallId.tryParse(sent.installId.value), isNotNull);
      expect(sent.platform, 'ios');
      expect(sent.inviteCode, 'ABCD-1234');
      expect(sent.installSecret, isNull);
      expect(sent.attestation, isA<AppAttestProof>());
      expect((sent.attestation as AppAttestProof).challenge, 'challenge-1');
      // The id is kept before the service is asked, the key and secret after.
      expect(vault.writes, ['id', 'registration', 'periodEnd']);
      expect(vault.credentials.installId, sent.installId);
      expect(vault.credentials.key, 'sk-or-v1-install');
      expect(vault.credentials.installSecret, 'secret-1');
      expect(vault.credentials.monthly, isTrue);
      expect(allowance.kind, 'invite');
    });

    test('without a code no code is sent; an unsupported device sends none',
        () async {
      attestation =
          FakeAttestation(platform: 'android', proof: const NoAttestation());
      await registration().register(inviteCode: '   ');
      final sent = service.registrations.single;
      expect(sent.inviteCode, isNull);
      expect(sent.platform, 'android');
      expect(sent.attestation, isA<NoAttestation>());
    });

    test('a kept install id is used again', () async {
      final id = InstallId.random(Random(7));
      vault = MemoryVault(KritzelAiCredentials(installId: id));
      await registration().register();
      expect(service.registrations.single.installId, id);
      expect(vault.writes, ['registration', 'periodEnd']);
    });
  });

  group('a lost key', () {
    test('is rotated with the kept secret, without an attestation', () async {
      final id = InstallId.random(Random(3));
      vault = MemoryVault(
          KritzelAiCredentials(installId: id, installSecret: 'kept'));
      await registration().register();
      expect(service.calls, ['register']);
      final sent = service.registrations.single;
      expect(sent.installId, id);
      expect(sent.installSecret, 'kept');
      expect(sent.attestation, isA<NoAttestation>());
      expect(vault.credentials.key, 'sk-or-v1-install');
    });

    test('a code given with a rotation is redeemed after it', () async {
      vault = MemoryVault(KritzelAiCredentials(
          installId: InstallId.random(Random(3)), installSecret: 'kept'));
      await registration().register(inviteCode: 'CODE');
      expect(service.calls, ['register', 'invite CODE']);
    });

    test('an install the service knows with another secret starts over once',
        () async {
      final id = InstallId.random(Random(3));
      vault = MemoryVault(
          KritzelAiCredentials(installId: id, installSecret: 'old'));
      service.answers
          .add(const KeyServiceFailure(409, 'install_secret_mismatch'));
      await registration().register();
      expect(service.calls, ['register', 'challenge', 'register']);
      expect(service.registrations.last.installId, isNot(id));
      expect(service.registrations.last.installSecret, isNull);
      expect(vault.credentials.key, 'sk-or-v1-install');
    });

    for (final (status, code) in [
      (403, 'attestation_required'),
      (401, 'install_unknown'),
    ]) {
      test(
          'an install the service no longer knows ($status) starts over once '
          'with an attestation', () async {
        final id = InstallId.random(Random(3));
        vault = MemoryVault(
            KritzelAiCredentials(installId: id, installSecret: 'old'));
        service.answers.add(KeyServiceFailure(status, code));
        await registration().register();
        expect(service.calls, ['register', 'challenge', 'register']);
        expect(service.registrations.first.attestation, isA<NoAttestation>());
        expect(service.registrations.last.installId, isNot(id));
        expect(service.registrations.last.installSecret, isNull);
        expect(vault.credentials.key, 'sk-or-v1-install');
      });
    }

    test('a second refusal after starting over is the message', () async {
      vault = MemoryVault(KritzelAiCredentials(
          installId: InstallId.random(Random(3)), installSecret: 'old'));
      service.answers
        ..add(const KeyServiceFailure(403, 'attestation_required'))
        ..add(const KeyServiceFailure(403, 'attestation_required'));
      await expectLater(
          registration().register(),
          throwsA(isA<KritzelAiFailure>().having(
              (f) => f.problem, 'problem', KritzelAiProblem.deviceNotChecked)));
      expect(service.calls, ['register', 'challenge', 'register']);
    });

    test('a failing secure storage or channel reads as "failed"', () async {
      vault = _BrokenVault();
      await expectLater(
          registration().register(),
          throwsA(isA<KritzelAiFailure>()
              .having((f) => f.problem, 'problem', KritzelAiProblem.failed)));
      vault = _BrokenVault(KritzelAiCredentials(
          installId: InstallId.random(Random(3)), installSecret: 's'));
      await expectLater(
          registration().redeemInvite('CODE'),
          throwsA(isA<KritzelAiFailure>()
              .having((f) => f.problem, 'problem', KritzelAiProblem.failed)));
    });
  });

  group('the service says no', () {
    for (final (status, code, problem) in [
      (403, 'attestation_required', KritzelAiProblem.deviceNotChecked),
      (403, 'attestation_invalid', KritzelAiProblem.deviceNotChecked),
      (410, 'invite_used_up', KritzelAiProblem.inviteNotValid),
      (410, 'invite_expired', KritzelAiProblem.inviteNotValid),
      (410, 'allowance_spent', KritzelAiProblem.allowanceSpent),
      (429, 'daily_cap', KritzelAiProblem.tooMany),
      (503, 'unavailable', KritzelAiProblem.unavailable),
      (0, null, KritzelAiProblem.offline),
      // An unknown code is read by its status (ADR-0026).
      (403, 'something_new', KritzelAiProblem.deviceNotChecked),
      (418, 'teapot', KritzelAiProblem.failed),
    ]) {
      test('$status $code: ${problem.name}, no key stored', () async {
        service.answers.add(KeyServiceFailure(status, code));
        await expectLater(
            registration().register(inviteCode: 'X'),
            throwsA(isA<KritzelAiFailure>()
                .having((f) => f.problem, 'problem', problem)));
        expect(vault.credentials.key, isNull);
        expect(vault.credentials.installSecret, isNull);
      });
    }

    test('install_busy is asked again, at most three times', () async {
      vault = MemoryVault(KritzelAiCredentials(
          installId: InstallId.random(Random(3)), installSecret: 'kept'));
      service.answers.add(const KeyServiceFailure(409, 'install_busy'));
      await registration().register();
      expect(service.calls, ['register', 'register']);

      service.calls.clear();
      service.answers
          .addAll(List.filled(3, const KeyServiceFailure(409, 'install_busy')));
      await expectLater(
          registration().register(),
          throwsA(isA<KritzelAiFailure>()
              .having((f) => f.problem, 'problem', KritzelAiProblem.failed)));
      expect(service.calls, ['register', 'register', 'register']);
    });
  });

  group('an invite code for a registered install', () {
    test('is redeemed and the allowance kept', () async {
      vault = MemoryVault(KritzelAiCredentials(
          installId: InstallId.random(Random(3)),
          key: 'k',
          installSecret: 's',
          monthly: false));
      final allowance = await registration().redeemInvite('  CODE ');
      expect(service.calls, ['invite CODE']);
      expect(allowance.monthly, isTrue);
      expect(vault.credentials.monthly, isTrue);
    });

    test('needs a registration', () async {
      await expectLater(
          registration().redeemInvite('CODE'),
          throwsA(isA<KritzelAiFailure>().having(
              (f) => f.problem, 'problem', KritzelAiProblem.notRegistered)));
      expect(service.calls, isEmpty);
    });

    test('401 and 410 give their messages', () async {
      vault = MemoryVault(KritzelAiCredentials(
          installId: InstallId.random(Random(3)),
          key: 'k',
          installSecret: 's'));
      service.answers.addAll(const [
        KeyServiceFailure(401, 'unauthorized'),
        KeyServiceFailure(410, 'invite_unknown'),
      ]);
      for (final problem in [
        KritzelAiProblem.notRegistered,
        KritzelAiProblem.inviteNotValid
      ]) {
        await expectLater(
            registration().redeemInvite('CODE'),
            throwsA(isA<KritzelAiFailure>()
                .having((f) => f.problem, 'problem', problem)));
      }
    });
  });

  group('disconnect (owner, 2026-12-25)', () {
    test(
        'deletes the key at the service and forgets it here, keeping the install id '
        'and secret for the reconnect', () async {
      final id = InstallId.random(Random(3));
      vault = MemoryVault(KritzelAiCredentials(
          installId: id,
          key: 'k',
          installSecret: 's',
          periodEnd: '2027-02-14'));
      expect(await registration().disconnect(), isTrue);
      expect(service.calls, ['delete']);
      expect(vault.credentials.key, isNull);
      expect(vault.credentials.periodEnd, isNull);
      expect(vault.credentials.installId, id);
      expect(vault.credentials.installSecret, 's');

      // Setting up again rotates with the kept secret: no attestation, no code.
      await registration().register();
      expect(service.registrations.last.installSecret, 's');
      expect(service.registrations.last.attestation, isA<NoAttestation>());
      expect(service.challenges, 0);
    });

    test('forgets the key here even when the service can\'t be reached',
        () async {
      vault = MemoryVault(KritzelAiCredentials(
          installId: InstallId.random(Random(4)),
          key: 'k',
          installSecret: 's'));
      service.answers.add(const KeyServiceFailure(0));
      expect(await registration().disconnect(), isFalse);
      expect(vault.credentials.key, isNull);
      expect(vault.credentials.installSecret, 's');
    });

    test('asks nothing of the service without a key', () async {
      vault = MemoryVault(KritzelAiCredentials(
          installId: InstallId.random(Random(5)), installSecret: 's'));
      expect(await registration().disconnect(), isFalse);
      expect(service.calls, isEmpty);
    });
  });

  group('confirmPurchase (plan subscription)', () {
    test(
        'sends the store\'s proof with the install secret and keeps the period',
        () async {
      vault = MemoryVault(KritzelAiCredentials(
          installId: InstallId.random(Random(6)),
          key: 'k',
          installSecret: 's'));
      final allowance =
          await registration().confirmPurchase(PurchaseStore.appStore, 'jws');
      expect(allowance.subscription, isTrue);
      expect(service.purchases, [(PurchaseStore.appStore, 'jws')]);
      expect(vault.credentials.periodEnd, '2027-02-14');
      expect(vault.credentials.monthly, isTrue);
    });

    test('maps the service\'s purchase answers to problems', () async {
      vault = MemoryVault(KritzelAiCredentials(
          installId: InstallId.random(Random(7)),
          key: 'k',
          installSecret: 's'));
      for (final (failure, problem) in [
        (
          const KeyServiceFailure(400, 'purchase_invalid'),
          KritzelAiProblem.purchaseInvalid
        ),
        (
          const KeyServiceFailure(403, 'purchase_not_accepted'),
          KritzelAiProblem.purchaseNotAccepted
        ),
        (
          const KeyServiceFailure(410, 'purchase_inactive'),
          KritzelAiProblem.purchaseInactive
        ),
        (
          const KeyServiceFailure(404, 'not_found'),
          KritzelAiProblem.purchasesOff
        ),
        (
          const KeyServiceFailure(503, 'unavailable'),
          KritzelAiProblem.unavailable
        ),
      ]) {
        service.answers.add(failure);
        await expectLater(
            registration().confirmPurchase(PurchaseStore.googlePlay, 'token'),
            throwsA(isA<KritzelAiFailure>()
                .having((f) => f.problem, 'problem', problem)));
      }
      expect(vault.credentials.periodEnd, isNull);
    });

    test('needs a set-up install', () async {
      await expectLater(
          registration().confirmPurchase(PurchaseStore.appStore, 'jws'),
          throwsA(isA<KritzelAiFailure>().having(
              (f) => f.problem, 'problem', KritzelAiProblem.notRegistered)));
      expect(service.calls, isEmpty);
    });
  });

  test('a beta service without the starter asks for an invite code', () {
    expect(
        KritzelAiRegistration.problemOf(
            const KeyServiceFailure(403, 'invite_required')),
        KritzelAiProblem.inviteRequired);
  });

  group('InstallId', () {
    test('is a random version-4 UUID', () {
      final ids = {for (var i = 0; i < 50; i++) InstallId.random().value};
      expect(ids, hasLength(50));
      for (final id in ids) {
        expect(
            id,
            matches(RegExp(
                r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
      }
    });

    test('reads only a UUID', () {
      expect(InstallId.tryParse('not-an-id'), isNull);
      expect(InstallId.tryParse(null), isNull);
      expect(InstallId.tryParse('0f8fad5b-d9cb-469f-a165-70867728950e'),
          isNotNull);
    });

    test('credentials never print the key or the secret', () {
      final text = KritzelAiCredentials(
              installId: InstallId.random(Random(1)),
              key: 'sk-secret',
              installSecret: 'very-secret')
          .toString();
      expect(text, isNot(contains('sk-secret')));
      expect(text, isNot(contains('very-secret')));
      expect(FakeKeyService.registration.toString(),
          isNot(contains('sk-or-v1-install')));
    });
  });

  group('AllowanceView', () {
    AllowanceView? view(double? usd, {bool monthly = true}) =>
        AllowanceView.of(usd, storyCostUsd: 0.0072, monthly: monthly);

    test('the 1 EUR allowance is about 150 stories', () {
      expect(view(1.08)!.aboutStories, 150);
    });

    test('rounds down to tens', () {
      expect(view(0.30)!.stories, 41);
      expect(view(0.30)!.aboutStories, 40);
      expect(view(1.0)!.aboutStories, 130);
    });

    test('fewer than ten, used up, unknown', () {
      expect(view(0.05)!.fewerThanTen, isTrue);
      expect(view(0.05)!.usedUp, isFalse);
      expect(view(0.0)!.usedUp, isTrue);
      expect(view(-0.01)!.usedUp, isTrue);
      expect(view(null), isNull);
      expect(AllowanceView.of(1, storyCostUsd: 0, monthly: true), isNull);
      expect(view(0.5, monthly: false)!.monthly, isFalse);
    });
  });
}

/// A vault whose writes fail like a locked keychain.
final class _BrokenVault extends MemoryVault {
  _BrokenVault([super.credentials]);

  @override
  Future<void> saveInstallId(InstallId id) async =>
      throw StateError('keychain locked');

  @override
  Future<void> saveRegistration(
          {required String key,
          required String installSecret,
          required bool monthly}) async =>
      throw StateError('keychain locked');

  @override
  Future<void> saveMonthly(bool monthly) async =>
      throw StateError('keychain locked');
}
