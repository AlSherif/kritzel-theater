// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which store build the app was compiled as (plan build-flavours, ADR-0027 decision 6), chosen
/// by its entry point: `lib/main.dart` is the Play build on Android and the App Store build on
/// iOS ([ofStoreEntry]); `lib/main_fdroid.dart` is the F-Droid build. Only the store builds get the
/// store-only adapters (`lib/app/store_wiring.dart`: attestation, purchases), which the F-Droid
/// build's code never reaches (`test/architecture/fdroid_closure_test.dart`).
enum StoreBuild {
  /// Google Play (Android flavour `play`).
  play,

  /// Apple's App Store (iOS keeps one build).
  appStore,

  /// F-Droid (Android flavour `fdroid`): the own key and the own endpoint only, no Kritzel AI,
  /// purchases or Play Integrity.
  fdroid;

  /// The store build `lib/main.dart` starts on [platform].
  static StoreBuild ofStoreEntry(TargetPlatform platform) =>
      platform == TargetPlatform.iOS ? appStore : play;

  /// Whether this build carries the store-only adapters.
  bool get hasStoreServices => this != fdroid;
}

/// The build the app runs as, for screens that differ by build ("About and legal" shows the
/// allowance terms only in a store build; plan privacy-and-store-texts). [appOverrides] wires the
/// entry point's build; unwired, the store build of this platform.
final storeBuildProvider = Provider<StoreBuild>(
    (ref) => StoreBuild.ofStoreEntry(defaultTargetPlatform));
