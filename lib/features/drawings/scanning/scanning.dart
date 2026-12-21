// SPDX-License-Identifier: AGPL-3.0-or-later

/// `scanning`, a part of `drawings`: photo in, paper found and straightened, drawing stored.
///
/// The entry the other parts of `drawings` use (the module's own public entry is `drawings.dart`;
/// `scripts/check_boundaries.py` enforces both). See docs/modules/drawings.md, "Structure (level 2)".
library;

export 'presentation/find_figures_step.dart' show findFiguresIn;
export 'presentation/scan_screen.dart' show ScanScreen;
