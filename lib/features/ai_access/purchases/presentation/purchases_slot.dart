// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../kritzel_ai/kritzel_ai.dart';
import '../domain/subscription_view.dart';
import 'purchases_providers.dart';
import 'subscription_row.dart';

/// The subscription plugged into Kritzel AI's screens ([KritzelAiSubscriptionSlot]): wired by the
/// module's store entry. While purchases are off it shows nothing and asks no store.
final class PurchasesSlot implements KritzelAiSubscriptionSlot {
  PurchasesSlot(this._ref);

  final Ref _ref;

  @override
  Future<void> start() async {
    if (!await offered()) return;
    final purchases = _ref.read(subscriptionPurchasesProvider);
    await purchases.start();
    final periodEnd = await _ref.read(kritzelAiPeriodEndProvider.future);
    final periodOver = periodEnd != null &&
        !SubscriptionView.of(periodEnd,
                today: DateTime.now().toUtc(), allowanceUsd: 1, storyCostUsd: 1)
            .active;
    await purchases.refreshRenewal(periodOver: periodOver);
    if (periodOver) _ref.invalidate(kritzelAiPeriodEndProvider);
  }

  @override
  Future<bool> offered() => _ref.read(purchasesOfferedProvider.future);

  @override
  Widget settingsRow() => const KritzelAiSubscriptionRow();

  @override
  Widget disconnectNote() => const KritzelAiDisconnectSubscriptionNote();
}
