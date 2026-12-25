// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `purchases` of `ai_access` (→ `kritzel_ai`, `gateway`; plan subscription, ADR-0027): the
/// Kritzel AI subscription, one auto-renewing monthly product bought through the store
/// (`in_app_purchase`), confirmed by the key service before it is finished, restored and managed in
/// the store. Store builds only, like `kritzel_ai`: reached solely through the module's store entry
/// `ai_access_store.dart` (`storeParts` in `architecture-rules.json`); the F-Droid build compiles
/// none of it and its tree drops the plugin (`fdroid/play_only_packages.txt`). Switched off until
/// the public release (`purchases: false` in `kritzel_ai.json`). See docs/modules/ai_access.md,
/// "Structure (level 2)".
library;

export 'presentation/purchases_slot.dart' show PurchasesSlot;
