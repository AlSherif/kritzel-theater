// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/stories/stories.dart' show visitLibraryOverrides;
import 'library_home_screen.dart' show visitLibrary;

/// Wires the story maker's trip into the library (plan story-types-b-c, Decision 10): the
/// `writing` part's `VisitLibrary` door opens the shell's library screen in its trip form, so
/// the library's tabs don't know the writer. Part of `appOverrides()`.
List<Override> libraryTripOverrides() => visitLibraryOverrides(visitLibrary);
