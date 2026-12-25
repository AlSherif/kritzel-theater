// SPDX-License-Identifier: AGPL-3.0-or-later

import 'app/run_kritzel_theater.dart';
import 'app/store_build.dart';

/// Entry point of the F-Droid build (plan build-flavours; Android flavour `fdroid`:
/// `flutter build apk --flavor fdroid -t lib/main_fdroid.dart` on a tree prepared by
/// `scripts/fdroid_prepare.py`, see `fdroid/README.md`): the same app without the store-only
/// adapters. Nothing it reaches may import `lib/app/store_wiring.dart` or a package listed in
/// `fdroid/play_only_packages.txt` (`test/architecture/fdroid_closure_test.dart`).
Future<void> main() => runKritzelTheater(StoreBuild.fdroid);
