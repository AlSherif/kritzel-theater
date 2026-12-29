// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';

/// Says whether the page below is the one on screen, for pages kept alive beside it (the
/// library's tabs): the screen that holds the pages sets it around each.
class ShownPage extends InheritedWidget {
  const ShownPage({super.key, required this.shown, required super.child});

  final bool shown;

  /// Whether the page [context] is in is on screen; true where nobody says otherwise.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShownPage>()?.shown ?? true;

  @override
  bool updateShouldNotify(ShownPage old) => shown != old.shown;
}

/// "Back leaves the picking, not the screen" around a list with a pick mode.
///
/// Always in the tree, picking or not, so the list below keeps its place and its state when
/// pick mode starts or ends. It holds the system's back only while [picking] and while its
/// page is the one on screen ([ShownPage]): a pick mode left open on a tab kept alive must
/// not swallow the back of the tab beside it.
class PickBack extends StatelessWidget {
  const PickBack({
    super.key,
    required this.picking,
    required this.onLeave,
    required this.child,
  });

  final bool picking;

  /// Ends pick mode.
  final VoidCallback onLeave;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !picking || !ShownPage.of(context),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onLeave();
      },
      child: child);
}
