// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import 'app/run_kritzel_theater.dart';
import 'app/store_build.dart';
import 'app/store_wiring.dart';

/// Entry point of the store builds (plan build-flavours): Google Play on Android (flavour `play`,
/// `flutter run --flavor play`) and the App Store on iOS (one build, no flavour). The only file
/// that brings the store-only adapters ([storeOverrides]); the F-Droid build starts from
/// `lib/main_fdroid.dart` instead.
Future<void> main() => runKritzelTheater(
      StoreBuild.ofStoreEntry(defaultTargetPlatform),
      storeWiring: storeOverrides(),
    );
