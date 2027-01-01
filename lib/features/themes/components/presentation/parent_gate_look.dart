// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/parent_gate.dart';
import 'basics.dart';
import 'specs.dart';
import 'surfaces.dart';

/// The parent gate in the look (`lib/core/widgets/parent_gate.dart`; plan
/// design-settings-theater, T2): its dialog is the look's paper dialog, opened in the look of
/// the place that asks (the parents' area keeps its look), "Cancel" is the look's action. Part of every `ThemeData` the look builds.
const parentGateLook =
    ParentGateLook(show: _show, frame: _frame, button: _button);

Future<bool?> _show(BuildContext context, WidgetBuilder builder) =>
    showPaperDialog<bool>(context, builder: builder);

Widget _frame(BuildContext context,
        {required Key key,
        required String title,
        required Widget child,
        required bool wide}) =>
    PaperDialog(
        key: key, title: title, body: child, maxWidth: wide ? 640 : 480);

Widget _button(BuildContext context,
        {required Key key,
        required String label,
        required VoidCallback? onPressed}) =>
    KritzelButton(
        key: key,
        label: label,
        rank: ActionRank.secondary,
        onPressed: onPressed);
