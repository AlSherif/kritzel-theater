// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'install_id.dart';
import 'kritzel_ai_ports.dart';

/// Why setting up Kritzel AI or redeeming a code failed, as the family is told.
enum KritzelAiProblem {
  /// 403: no invite code and no valid attestation.
  deviceNotChecked,

  /// 403 `invite_required`: the service takes invite codes only (the beta).
  inviteRequired,

  /// 400 `purchase_invalid`: the store's purchase didn't verify.
  purchaseInvalid,

  /// 403 `purchase_not_accepted`: another product, or a real purchase while the service takes only
  /// sandbox ones.
  purchaseNotAccepted,

  /// 410 `purchase_inactive`: the subscription is expired, refunded or revoked.
  purchaseInactive,

  /// 404 on a purchase: the service sells nothing (yet).
  purchasesOff,

  /// 410: the invite code is unknown, used up or expired.
  inviteNotValid,

  /// 410 `allowance_spent`: a one-off allowance is spent, there is nothing to rotate to.
  allowanceSpent,

  /// 429: a cap was reached (daily, rotations, rate).
  tooMany,

  /// 503 or another server error: the service or OpenRouter is unreachable.
  unavailable,

  /// No connection.
  offline,

  /// 401 on an invite: the service doesn't know this install (set it up again).
  notRegistered,

  /// Anything else (a 409 that stays busy, an unknown answer).
  failed,
}

/// Setting up Kritzel AI failed (nothing usable was stored).
final class KritzelAiFailure implements Exception {
  const KritzelAiFailure(this.problem);

  final KritzelAiProblem problem;

  @override
  String toString() => 'KritzelAiFailure(${problem.name})';
}

/// Registering this install with the Kritzel AI key service (plan kritzel-ai-provider, ADR-0027),
/// a use case of the part `kritzel_ai`: ensure the install id → a challenge → the attestation →
/// register (with an optional invite code) → keep the key and the install secret in the vault.
/// An install that kept its secret but lost its key (or whose key OpenRouter no longer takes)
/// gets a new key with the secret, no attestation needed (the service's rotation). Throws
/// [KritzelAiFailure].
final class KritzelAiRegistration {
  KritzelAiRegistration({
    required KeyService service,
    required InstallAttestation attestation,
    required KritzelAiVault vault,
    Random? random,
    this.maxBusyTries = 3,
  })  : _service = service,
        _attestation = attestation,
        _vault = vault,
        _random = random;

  final KeyService _service;
  final InstallAttestation _attestation;
  final KritzelAiVault _vault;
  final Random? _random;

  /// How often a 409 `install_busy` (another rotation or redemption came first) is asked again.
  final int maxBusyTries;

  /// Registers (or, with a kept install secret, rotates the key) and stores the result; redeems
  /// [inviteCode] after a rotation, where the service ignores a code. Returns the allowance.
  Future<Allowance> register({String? inviteCode}) =>
      _failingAsProblem(() => _register(inviteCode));

  Future<Allowance> _register(String? inviteCode) async {
    final code = _clean(inviteCode);
    var credentials = await _read();
    var startedOver = false;
    while (true) {
      final installId = credentials.installId ?? await _newInstallId();
      final secret = credentials.installSecret;
      try {
        final registration = await _busyRetried(() async => _service.register(
              installId: installId,
              platform: _attestation.platform,
              attestation: secret != null
                  ? const NoAttestation()
                  : await _attestation.attest(await _service.challenge()),
              inviteCode: code,
              installSecret: secret,
            ));
        await _vault.saveRegistration(
            key: registration.key,
            installSecret: registration.installSecret,
            monthly: registration.allowance.monthly);
        await _vault.savePeriodEnd(registration.allowance.periodEnd);
        if (secret != null && code != null) {
          return await _redeemInvite(code);
        }
        return registration.allowance;
      } on KeyServiceFailure catch (failure) {
        // The service knows this id but not with this secret (a lost answer), or no longer knows
        // the install a secret is stored for (a rotation answered as a new install without an
        // attestation: 403, or 401): start over once as a new install.
        final mismatch =
            failure.status == 409 && failure.code == 'install_secret_mismatch';
        final unknownInstall =
            secret != null && (failure.status == 403 || failure.status == 401);
        if ((mismatch || unknownInstall) && !startedOver) {
          startedOver = true;
          await _vault.clear();
          credentials = const KritzelAiCredentials();
          continue;
        }
        throw KritzelAiFailure(problemOf(failure));
      }
    }
  }

  /// Redeems [inviteCode] for this install; returns its allowance afterwards.
  Future<Allowance> redeemInvite(String inviteCode) =>
      _failingAsProblem(() => _redeemInvite(inviteCode));

  Future<Allowance> _redeemInvite(String inviteCode) async {
    final code = _clean(inviteCode);
    final credentials = await _read();
    final installId = credentials.installId;
    final secret = credentials.installSecret;
    if (code == null) {
      throw const KritzelAiFailure(KritzelAiProblem.inviteNotValid);
    }
    if (installId == null || secret == null) {
      throw const KritzelAiFailure(KritzelAiProblem.notRegistered);
    }
    try {
      final allowance = await _busyRetried(() => _service.redeemInvite(
          installId: installId, installSecret: secret, inviteCode: code));
      await _vault.saveMonthly(allowance.monthly);
      return allowance;
    } on KeyServiceFailure catch (failure) {
      throw KritzelAiFailure(problemOf(failure));
    }
  }

  /// Runs [step]; anything else than a [KritzelAiFailure] (the secure storage, the attestation
  /// channel, an unexpected answer) becomes [KritzelAiProblem.failed], so the screens always
  /// have a message to show.
  Future<T> _failingAsProblem<T>(Future<T> Function() step) async {
    try {
      return await step();
    } on KritzelAiFailure {
      rethrow;
    } on Object {
      throw const KritzelAiFailure(KritzelAiProblem.failed);
    }
  }

  /// Disconnects Kritzel AI on this device (owner, 2026-12-25): the service deletes the key and
  /// keeps what is left of the allowance; the device forgets the key but keeps the install id and
  /// secret, so setting up again gets back what was held. Offline or failing, the key is still
  /// forgotten here (the service's clean-up deletes it after two months unused, and a reconnect
  /// replaces it). Returns whether the service deleted it. A store subscription runs on: only the
  /// store can cancel it.
  Future<bool> disconnect() async {
    final credentials = await _read();
    final installId = credentials.installId;
    final secret = credentials.installSecret;
    var deleted = false;
    if (installId != null && secret != null && credentials.key != null) {
      try {
        await _busyRetried(() =>
            _service.deleteKey(installId: installId, installSecret: secret));
        deleted = true;
      } on Object {
        deleted = false;
      }
    }
    try {
      await _vault.clearKey();
    } on Object {
      // An unreadable store has no key to forget.
    }
    return deleted;
  }

  /// Confirms a store purchase or restore with the service ([verification]: the signed
  /// transaction or purchase token) and keeps the allowance it answers. Throws [KritzelAiFailure].
  Future<Allowance> confirmPurchase(PurchaseStore store, String verification) =>
      _failingAsProblem(() async {
        final credentials = await _read();
        final installId = credentials.installId;
        final secret = credentials.installSecret;
        if (installId == null || secret == null || credentials.key == null) {
          throw const KritzelAiFailure(KritzelAiProblem.notRegistered);
        }
        try {
          final allowance = await _busyRetried(() => _service.confirmPurchase(
              installId: installId,
              installSecret: secret,
              store: store,
              verification: verification));
          await _vault.saveMonthly(allowance.monthly);
          await _vault.savePeriodEnd(allowance.periodEnd);
          return allowance;
        } on KeyServiceFailure catch (failure) {
          throw KritzelAiFailure(problemOf(failure));
        }
      });

  Future<KritzelAiCredentials> _read() async {
    try {
      return await _vault.read();
    } on Object {
      // An unreadable store is an empty one: the registration starts as a new install.
      return const KritzelAiCredentials();
    }
  }

  Future<InstallId> _newInstallId() async {
    final id = InstallId.random(_random);
    // Kept before the service is asked, so a lost answer leaves a known id behind.
    await _vault.saveInstallId(id);
    return id;
  }

  Future<T> _busyRetried<T>(Future<T> Function() call) async {
    for (var attempt = 1;; attempt++) {
      try {
        return await call();
      } on KeyServiceFailure catch (failure) {
        if (failure.status != 409 ||
            failure.code != 'install_busy' ||
            attempt >= maxBusyTries) {
          rethrow;
        }
      }
    }
  }

  static String? _clean(String? code) {
    final trimmed = code?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  /// The family's problem for a failure: by its code where it tells more, otherwise by its status
  /// (an unknown code is read by its status, ADR-0026).
  static KritzelAiProblem problemOf(KeyServiceFailure failure) =>
      switch (failure.status) {
        0 => KritzelAiProblem.offline,
        400 when failure.code == 'purchase_invalid' =>
          KritzelAiProblem.purchaseInvalid,
        401 => KritzelAiProblem.notRegistered,
        403 when failure.code == 'invite_required' =>
          KritzelAiProblem.inviteRequired,
        403 when failure.code == 'purchase_not_accepted' =>
          KritzelAiProblem.purchaseNotAccepted,
        403 => KritzelAiProblem.deviceNotChecked,
        404 => KritzelAiProblem.purchasesOff,
        410 when failure.code == 'purchase_inactive' =>
          KritzelAiProblem.purchaseInactive,
        410 when failure.code == 'allowance_spent' =>
          KritzelAiProblem.allowanceSpent,
        410 => KritzelAiProblem.inviteNotValid,
        429 => KritzelAiProblem.tooMany,
        >= 500 => KritzelAiProblem.unavailable,
        _ => KritzelAiProblem.failed,
      };
}
