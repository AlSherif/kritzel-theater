// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;

/// The store-only adapters of the Play and App Store builds (plan build-flavours): the
/// attestation (plan kritzel-ai-provider) and the purchases (plan subscription) join here, each
/// from its module's `data/`, and nowhere else. Imported only by `lib/main.dart` and the
/// integration tests' start helper, never by a file `lib/main_fdroid.dart` reaches
/// (`test/architecture/fdroid_closure_test.dart`), so the F-Droid build compiles none of them and
/// its tree can drop their packages (`fdroid/play_only_packages.txt`). Empty now.
List<Override> storeOverrides() => const [];
