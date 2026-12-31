// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show Redrawing;
import 'package:material_ui/material_ui.dart';

/// The screens' signs of being busy, wherever they are (offstage too): a spinner, or what the
/// look draws again while it waits (plan design-stories-editor: a `WaitingMark`, a busy
/// button). The device tests wait until none is left.
Finder busyMarks() => find.byWidgetPredicate(
    (w) => w is CircularProgressIndicator || w is Redrawing,
    description: 'spinner or waiting mark',
    skipOffstage: false);
