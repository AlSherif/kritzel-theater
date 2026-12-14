// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// What to do when leaving a screen with unsaved changes.
enum LeaveChoice { save, discard, cancel }

/// Asks whether to save the changes before leaving, discard them or stay. One dialog for every
/// editor (the review, the stage set editor). The dialog and its buttons are keyed
/// `<keyPrefix>Dialog`, `<keyPrefix>Cancel`, `<keyPrefix>Discard` and `<keyPrefix>Save`.
/// Closing the dialog counts as [LeaveChoice.cancel].
Future<LeaveChoice> askToLeave(
  BuildContext context, {
  required String title,
  required String message,
  required String keyPrefix,
}) async {
  final l10n = AppLocalizations.of(context);
  const size = Size(120, 56);
  final choice = await showDialog<LeaveChoice>(
    context: context,
    builder: (context) => AlertDialog(
      key: ValueKey('${keyPrefix}Dialog'),
      title: Text(title),
      content: Text(message),
      actionsOverflowButtonSpacing: 8,
      actions: [
        TextButton(
          key: ValueKey('${keyPrefix}Cancel'),
          onPressed: () => Navigator.of(context).pop(LeaveChoice.cancel),
          style: TextButton.styleFrom(minimumSize: size),
          child: Text(l10n.cancel),
        ),
        OutlinedButton(
          key: ValueKey('${keyPrefix}Discard'),
          onPressed: () => Navigator.of(context).pop(LeaveChoice.discard),
          style: OutlinedButton.styleFrom(minimumSize: size),
          child: Text(l10n.leaveDiscard),
        ),
        FilledButton(
          key: ValueKey('${keyPrefix}Save'),
          onPressed: () => Navigator.of(context).pop(LeaveChoice.save),
          style: FilledButton.styleFrom(minimumSize: size),
          child: Text(l10n.leaveSave),
        ),
      ],
    ),
  );
  return choice ?? LeaveChoice.cancel;
}
