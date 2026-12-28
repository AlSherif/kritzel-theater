// SPDX-License-Identifier: AGPL-3.0-or-later

import 'look_catalog.dart';

/// Where the look's definitions come from (the bundled files; a test hands in its own). Never
/// throws: what can't be read is a problem on the catalog, and the catalog falls back to the
/// built-in default preset.
abstract interface class LookSource {
  Future<LookCatalog> load();
}
