// SPDX-License-Identifier: AGPL-3.0-or-later

import 'install_id.dart';

/// What an install may spend (the key service's `Allowance`): an invite's, the [starter]'s or the
/// [subscription]'s amount in USD, renewed each month (or each store period) or once only.
final class Allowance {
  const Allowance(
      {required this.kind,
      required this.limitUsd,
      required this.monthly,
      this.periodEnd});

  /// `invite`, `starter` or `subscription`; an id this app doesn't know is kept (ADR-0026).
  final String kind;

  /// The allowance in USD (a subscription's: per period).
  final double limitUsd;

  /// Renewed each month (an invite on the 1st, a subscription with each store period); false: a
  /// one-off amount.
  final bool monthly;

  /// The subscription period's last day (`YYYY-MM-DD`, UTC); null for other kinds.
  final String? periodEnd;

  bool get starter => kind == 'starter';
  bool get subscription => kind == 'subscription';
}

/// The store a subscription was bought in.
enum PurchaseStore { appStore, googlePlay }

/// What a registration returns once: the install's OpenRouter key and its install secret.
final class Registration {
  const Registration(
      {required this.key,
      required this.installSecret,
      required this.allowance});

  final String key;
  final String installSecret;
  final Allowance allowance;

  // Never prints the key or the secret.
  @override
  String toString() => 'Registration(${allowance.kind})';
}

/// The proof that the app runs unmodified on a real device, for a new registration.
sealed class AttestationProof {
  const AttestationProof();
}

/// Apple App Attest: the attested key's id and its attestation object (both base64) for
/// [challenge] (its clientDataHash is the SHA-256 of the challenge's UTF-8 bytes).
final class AppAttestProof extends AttestationProof {
  const AppAttestProof(
      {required this.keyId,
      required this.attestationObject,
      required this.challenge});

  final String keyId;
  final String attestationObject;
  final String challenge;
}

/// Google Play Integrity: a token whose nonce is the challenge.
final class PlayIntegrityProof extends AttestationProof {
  const PlayIntegrityProof(this.token);

  final String token;
}

/// No proof (a simulator, a device without App Attest or Play services, a failed check): the
/// starter is then refused; an invite code works without.
final class NoAttestation extends AttestationProof {
  const NoAttestation();
}

/// The device's attestation (App Attest on iOS, Play Integrity in the Play build).
abstract interface class InstallAttestation {
  /// `ios` or `android`.
  String get platform;

  /// The proof for [challenge]; [NoAttestation] when the device can't give one (never throws).
  Future<AttestationProof> attest(String challenge);
}

/// The key service failed: its HTTP [status] (0: no connection) and its error [code] (an open
/// string, ADR-0026; null when the answer had none).
final class KeyServiceFailure implements Exception {
  const KeyServiceFailure(this.status, [this.code]);

  final int status;
  final String? code;

  @override
  String toString() => 'KeyServiceFailure($status, $code)';
}

/// The Kritzel AI key service (ADR-0027), through the client generated from its spec. Throws
/// [KeyServiceFailure].
abstract interface class KeyService {
  /// A one-time challenge for the attestation.
  Future<String> challenge();

  /// Registers [installId] (with [attestation] and an optional [inviteCode]); with
  /// [installSecret] (a known install) the service rotates its key instead.
  Future<Registration> register({
    required InstallId installId,
    required String platform,
    required AttestationProof attestation,
    String? inviteCode,
    String? installSecret,
  });

  /// Redeems [inviteCode] for a registered install; returns its allowance afterwards.
  Future<Allowance> redeemInvite(
      {required InstallId installId,
      required String installSecret,
      required String inviteCode});

  /// Deletes the install's key at the service, which keeps what is left of the allowance for a
  /// later registration with [installSecret] (owner, 2026-12-25).
  Future<void> deleteKey(
      {required InstallId installId, required String installSecret});

  /// Confirms a store subscription purchase or restore ([verification]: StoreKit 2's signed
  /// transaction or Google Play's purchase token); returns the allowance with it.
  Future<Allowance> confirmPurchase(
      {required InstallId installId,
      required String installSecret,
      required PurchaseStore store,
      required String verification});
}

/// What the device keeps of Kritzel AI, all in its secure storage only.
final class KritzelAiCredentials {
  const KritzelAiCredentials(
      {this.installId,
      this.key,
      this.installSecret,
      this.monthly,
      this.periodEnd});

  final InstallId? installId;
  final String? key;
  final String? installSecret;

  /// Whether the allowance renews each month (null: not known yet).
  final bool? monthly;

  /// The subscription period's last day as the service last said (`YYYY-MM-DD`); null: none.
  final String? periodEnd;

  // Never prints the id, the key or the secret.
  @override
  String toString() => 'KritzelAiCredentials(id: ${installId != null}, '
      'key: ${key != null}, secret: ${installSecret != null})';
}

/// Where the install id, the key and the install secret are kept: the device's secure storage,
/// and nowhere else.
abstract interface class KritzelAiVault {
  Future<KritzelAiCredentials> read();
  Future<void> saveInstallId(InstallId id);
  Future<void> saveRegistration(
      {required String key,
      required String installSecret,
      required bool monthly});

  /// Keeps whether the allowance renews each month (after redeeming a code).
  Future<void> saveMonthly(bool monthly);

  /// Keeps the subscription period's last day (null: no subscription).
  Future<void> savePeriodEnd(String? periodEnd);

  /// Forgets the key (a disconnect) and what came with it, keeping the install id and the
  /// install secret, so a reconnect gets back what the service held (owner, 2026-12-25).
  Future<void> clearKey();

  /// Forgets everything (an install the service no longer knows).
  Future<void> clear();
}
