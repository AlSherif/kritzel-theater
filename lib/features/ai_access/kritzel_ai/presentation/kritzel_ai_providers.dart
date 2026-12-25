// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/generated_key_service.dart';
import '../data/kritzel_ai_config.dart';
import '../data/platform_attestation.dart';
import '../data/secure_kritzel_ai_vault.dart';
import '../domain/kritzel_ai_ports.dart';
import '../domain/kritzel_ai_registration_use_case.dart';

/// The `kritzel-ai` provider definition's id (`assets/ai_access/providers.json`).
const kritzelAiId = 'kritzel-ai';

/// The version of Kritzel AI's own consent text (the own account's has its own version). Raise
/// it when the text's content changes: every family using Kritzel AI is asked again.
const kritzelAiConsentVersion = 1;

/// Kritzel AI's settings (`assets/ai_access/kritzel_ai.json`; tests override it).
final kritzelAiConfigProvider =
    FutureProvider<KritzelAiConfig>((ref) => KritzelAiConfig.bundled());

/// Where the install id, the key and the secret are kept (tests override it).
final kritzelAiVaultProvider =
    Provider<KritzelAiVault>((ref) => SecureKritzelAiVault());

/// The key service, through the generated client (tests override it with a fake).
final keyServiceProvider = Provider<KeyService>((ref) => LazyKeyService(
    () async => GeneratedKeyService(
        (await ref.read(kritzelAiConfigProvider.future)).serviceUrl)));

/// The device's attestation (tests override it with a fake).
final installAttestationProvider = Provider<InstallAttestation>((ref) =>
    PlatformAttestation(
        cloudProjectNumber: () async =>
            (await ref.read(kritzelAiConfigProvider.future))
                .playCloudProjectNumber));

/// The registration use case.
final kritzelAiRegistrationProvider =
    Provider<KritzelAiRegistration>((ref) => KritzelAiRegistration(
          service: ref.watch(keyServiceProvider),
          attestation: ref.watch(installAttestationProvider),
          vault: ref.watch(kritzelAiVaultProvider),
        ));

/// Whether the allowance renews each month (null: not known), as the vault keeps it.
final kritzelAiMonthlyProvider = FutureProvider<bool?>((ref) async {
  try {
    return (await ref.watch(kritzelAiVaultProvider).read()).monthly;
  } on Object {
    return null;
  }
});

/// The subscription period's last day as the service last said (null: no subscription).
final kritzelAiPeriodEndProvider = FutureProvider<String?>((ref) async {
  try {
    return (await ref.watch(kritzelAiVaultProvider).read()).periodEnd;
  } on Object {
    return null;
  }
});
