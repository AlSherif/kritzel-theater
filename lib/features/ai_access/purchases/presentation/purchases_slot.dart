// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../kritzel_ai/kritzel_ai.dart';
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
    await _ref.read(subscriptionPurchasesProvider).start();
  }

  @override
  Future<bool> offered() => _ref.read(purchasesOfferedProvider.future);

  @override
  Widget settingsRow() => const KritzelAiSubscriptionRow();

  @override
  Widget disconnectNote() => const KritzelAiDisconnectSubscriptionNote();
}
