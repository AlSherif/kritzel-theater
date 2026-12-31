// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import 'specs.dart';
import 'surfaces.dart';

/// What the user chose when leaving a screen with unsaved changes.
enum LeaveChoice { save, discard, cancel }

/// Asks whether to save, discard or stay before leaving a screen with unsaved changes: the
/// look's dialog (usability U32), its three actions in one row when they fit, else all in one
/// column, never mixed, with the safe choice ("Save") last. Dismissing it (tapping outside,
/// system back) counts as [LeaveChoice.cancel].
///
/// The buttons get the keys `<keyPrefix>Cancel`, `<keyPrefix>Discard` and `<keyPrefix>Save`,
/// the dialog `<keyPrefix>Dialog`.
Future<LeaveChoice> askToLeave(
  BuildContext context, {
  required String title,
  required String message,
  required String keyPrefix,
}) async {
  final l10n = AppLocalizations.of(context);
  final choice = await showPaperDialog<LeaveChoice>(
    context,
    builder: (context) => PaperDialog(
      key: ValueKey('${keyPrefix}Dialog'),
      title: title,
      body: Text(message),
      actions: [
        ActionSpec(
          key: ValueKey('${keyPrefix}Cancel'),
          label: l10n.cancel,
          rank: ActionRank.secondary,
          onPressed: () => Navigator.of(context).pop(LeaveChoice.cancel),
        ),
        ActionSpec(
          key: ValueKey('${keyPrefix}Discard'),
          label: l10n.leaveDiscard,
          rank: ActionRank.secondary,
          onPressed: () => Navigator.of(context).pop(LeaveChoice.discard),
        ),
        ActionSpec(
          key: ValueKey('${keyPrefix}Save'),
          label: l10n.leaveSave,
          onPressed: () => Navigator.of(context).pop(LeaveChoice.save),
        ),
      ],
    ),
  );
  return choice ?? LeaveChoice.cancel;
}
