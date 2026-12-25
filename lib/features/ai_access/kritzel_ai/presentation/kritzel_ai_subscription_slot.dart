// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Where the part `purchases` (→ `kritzel_ai`, plan subscription) plugs the Kritzel AI subscription
/// into this part's screens without this part knowing it: its row in the Kritzel AI settings, its
/// note in the "Disconnect" dialog, the start-up that finishes unconfirmed purchases. Wired by the
/// module's store entry (`ai_access_store.dart`); null in tests that don't need it.
abstract interface class KritzelAiSubscriptionSlot {
  /// Finishes store purchases the service hasn't confirmed yet (after the first frame).
  Future<void> start();

  /// Whether the subscription can be bought in this build now (purchases switched on, the
  /// store available).
  Future<bool> offered();

  /// The subscribe, restore and manage row of the Kritzel AI settings (empty while purchases
  /// are off).
  Widget settingsRow();

  /// The "Disconnect" dialog's note: disconnecting doesn't cancel a subscription, with the
  /// store's manage link (empty while purchases are off).
  Widget disconnectNote();
}

/// The subscription this build plugs in (null: none).
final kritzelAiSubscriptionSlotProvider =
    Provider<KritzelAiSubscriptionSlot?>((ref) => null);
