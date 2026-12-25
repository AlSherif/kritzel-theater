// SPDX-License-Identifier: AGPL-3.0-or-later

/// The store entry of `ai_access` (plan kritzel-ai-provider): what only the store builds wire,
/// imported solely by `lib/app/store_wiring.dart` (`storeEntry` in `architecture-rules.json`), so
/// the F-Droid build reaches none of it (`test/architecture/fdroid_closure_test.dart`): Kritzel AI
/// as the gateway's managed way, and its subscription (plan subscription).
library;

import 'package:flutter_riverpod/misc.dart' show Override;

import 'gateway/gateway.dart' show managedAiAccessProvider;
import 'kritzel_ai/kritzel_ai.dart';
import 'purchases/purchases.dart';

/// The overrides that wire Kritzel AI into the gateway and its subscription into Kritzel AI.
List<Override> aiAccessStoreOverrides() => [
      managedAiAccessProvider.overrideWith((ref) => KritzelAiAccess(ref)),
      kritzelAiSubscriptionSlotProvider
          .overrideWith((ref) => PurchasesSlot(ref)),
    ];
