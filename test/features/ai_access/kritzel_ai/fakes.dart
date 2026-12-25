// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/install_id.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/kritzel_ai_ports.dart';

/// A key service that records its calls and answers from a script (each call takes the next
/// answer: a [Registration], an [Allowance], a challenge text or a [KeyServiceFailure] to throw).
final class FakeKeyService implements KeyService {
  FakeKeyService({List<Object>? answers}) : answers = answers ?? [];

  final List<Object> answers;
  final calls = <String>[];
  final registrations = <({
    InstallId installId,
    String platform,
    AttestationProof attestation,
    String? inviteCode,
    String? installSecret
  })>[];
  var challenges = 0;

  static const allowance =
      Allowance(kind: 'invite', limitUsd: 1.08, monthly: true);
  static const registration = Registration(
      key: 'sk-or-v1-install', installSecret: 'secret-1', allowance: allowance);

  Object _next(Object fallback) {
    final answer = answers.isEmpty ? fallback : answers.removeAt(0);
    if (answer is KeyServiceFailure) throw answer;
    return answer;
  }

  @override
  Future<String> challenge() async {
    calls.add('challenge');
    challenges++;
    return 'challenge-$challenges';
  }

  @override
  Future<Registration> register({
    required InstallId installId,
    required String platform,
    required AttestationProof attestation,
    String? inviteCode,
    String? installSecret,
  }) async {
    calls.add('register');
    registrations.add((
      installId: installId,
      platform: platform,
      attestation: attestation,
      inviteCode: inviteCode,
      installSecret: installSecret
    ));
    return _next(registration) as Registration;
  }

  @override
  Future<Allowance> redeemInvite(
      {required InstallId installId,
      required String installSecret,
      required String inviteCode}) async {
    calls.add('invite $inviteCode');
    return _next(allowance) as Allowance;
  }
}

/// An attestation that answers [proof] (or, by default, an App Attest proof for the challenge).
final class FakeAttestation implements InstallAttestation {
  FakeAttestation({this.platform = 'ios', this.proof});

  @override
  final String platform;
  final AttestationProof? proof;
  final challenges = <String>[];

  @override
  Future<AttestationProof> attest(String challenge) async {
    challenges.add(challenge);
    return proof ??
        AppAttestProof(
            keyId: 'key-id', attestationObject: 'object', challenge: challenge);
  }
}

/// A vault in memory, recording the order of its writes.
final class MemoryVault implements KritzelAiVault {
  MemoryVault([this.credentials = const KritzelAiCredentials()]);

  KritzelAiCredentials credentials;
  final writes = <String>[];

  @override
  Future<KritzelAiCredentials> read() async => credentials;

  @override
  Future<void> saveInstallId(InstallId id) async {
    writes.add('id');
    credentials = KritzelAiCredentials(
        installId: id,
        key: credentials.key,
        installSecret: credentials.installSecret,
        monthly: credentials.monthly);
  }

  @override
  Future<void> saveRegistration(
      {required String key,
      required String installSecret,
      required bool monthly}) async {
    writes.add('registration');
    credentials = KritzelAiCredentials(
        installId: credentials.installId,
        key: key,
        installSecret: installSecret,
        monthly: monthly);
  }

  @override
  Future<void> saveMonthly(bool monthly) async {
    writes.add('monthly');
    credentials = KritzelAiCredentials(
        installId: credentials.installId,
        key: credentials.key,
        installSecret: credentials.installSecret,
        monthly: monthly);
  }

  @override
  Future<void> clear() async {
    writes.add('clear');
    credentials = const KritzelAiCredentials();
  }
}
