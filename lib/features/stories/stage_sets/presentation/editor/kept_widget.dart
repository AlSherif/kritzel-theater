// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';

/// A widget kept as built while what it shows is the same, so that a rebuild of its parent
/// passes it by (Flutter skips an identical widget; the theme, the texts and its own state
/// still reach it).
///
/// For the stage set editor's choosers: they hold a tile for every figure of the library, and
/// a figure dragged on the stage rebuilds the editor in every frame (plan design-speed-check).
class KeptWidget {
  Object? _shows;
  Widget? _widget;

  /// The widget made by [build], again only when [shows] (everything it reads, comparable with
  /// `==`) has changed.
  Widget of(Object shows, Widget Function() build) {
    final kept = _widget;
    if (kept != null && shows == _shows) return kept;
    _shows = shows;
    return _widget = build();
  }
}
