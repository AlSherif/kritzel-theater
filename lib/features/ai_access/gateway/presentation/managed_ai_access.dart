// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A way to the AI that the app provides itself, with no account of the family's (Kritzel AI,
/// plan kritzel-ai-provider, ADR-0027): only the store builds wire one
/// (`lib/app/store_wiring.dart` → `ai_access_store.dart`); the F-Droid build has none and compiles
/// none of its code (`test/architecture/fdroid_closure_test.dart`). The gateway's part names only
/// this port; the way's provider definition is `managed` in `assets/ai_access/providers.json`.
abstract interface class ManagedAiAccess {
  /// Its provider definition's id.
  String get providerId;

  /// The version of its own consent text (the own account's is `consentVersion`).
  int get consentVersion;

  /// Whether it is set up on this device (its key is stored).
  Future<bool> isSetUp();

  /// Sets it up, at the first AI use or from the AI settings: the parent gate (unless
  /// [gatePassed]), its consent when not given yet, an optional invite code, the registration.
  /// Returns whether it is ready to send; every failure was shown to the family already.
  Future<bool> setUp(BuildContext context, {bool gatePassed = false});

  /// Its part of the AI settings while it is the chosen way: whether it is set up, the allowance
  /// left, the invite code, setting it up again or disconnecting.
  Widget settingsSection();

  /// Called once after the app's first frame: e.g. finishes store purchases the service hasn't
  /// confirmed yet (plan subscription). Never throws.
  Future<void> start();

  /// Whether a subscription for more allowance can be bought in this build now (plan
  /// subscription): the "allowance used up" message then names it.
  Future<bool> offersSubscription();
}

/// The managed way this build wires (null: none, as in the F-Droid build and most tests).
final managedAiAccessProvider = Provider<ManagedAiAccess?>((ref) => null);

/// The managed way's start-up after the app's first frame ([ManagedAiAccess.start]); nothing
/// without one. Never throws.
Future<void> startAiAccess(ProviderContainer container) async {
  try {
    await container.read(managedAiAccessProvider)?.start();
  } on Object {
    // Never breaks the start.
  }
}
