// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `kritzel_ai` of `ai_access` (→ `gateway`, `safety`; plan kritzel-ai-provider, ADR-0027):
/// Kritzel AI, the per-install key from the project's key service: the anonymous install id, the
/// attestation (App Attest, Play Integrity), the registration through the client generated from
/// the service's spec, the key and install secret in the secure storage, its settings rows and
/// its first-use flow, as the gateway's `ManagedAiAccess`. Store builds only: reached solely
/// through the module's store entry `ai_access_store.dart`, which only `lib/app/store_wiring.dart`
/// imports (`storeParts` in `architecture-rules.json`); the F-Droid build compiles none of it. See
/// docs/modules/ai_access.md, "Structure (level 2)".
library;

export 'domain/kritzel_ai_ports.dart' show Allowance, PurchaseStore;
export 'domain/kritzel_ai_registration_use_case.dart'
    show KritzelAiFailure, KritzelAiProblem, KritzelAiRegistration;
export 'presentation/kritzel_ai_access.dart'
    show KritzelAiAccess, kritzelAiProblemMessage, refreshKritzelAi;
export 'presentation/kritzel_ai_providers.dart'
    show
        kritzelAiConfigProvider,
        kritzelAiPeriodEndProvider,
        kritzelAiRegistrationProvider;
export 'presentation/kritzel_ai_subscription_slot.dart'
    show KritzelAiSubscriptionSlot, kritzelAiSubscriptionSlotProvider;
