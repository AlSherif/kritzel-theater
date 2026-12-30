// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

/// Closes the route [context] is in, wherever it lies on the navigator: a page whose thing is
/// gone closes itself, also while another screen is open above it (popping would close that
/// screen instead). Nothing when [context] is in no route.
void closeOwnRoute(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  final navigator = Navigator.of(context);
  if (route.isCurrent) {
    navigator.pop();
  } else {
    navigator.removeRoute(route);
  }
}
