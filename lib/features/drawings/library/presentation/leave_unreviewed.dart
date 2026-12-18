// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';

/// "Stop here?" (plan exploration-fixes, Decision 3): asked before the review or the scan
/// session is left while [saved] pictures are saved but their figures aren't cut yet; with
/// [unsavedPhotos], the photos not saved yet that "Stop" drops. True: stop (leave); false or a
/// closed dialog: continue. The dialog and its buttons are keyed `leaveUnreviewedDialog`,
/// `leaveUnreviewedStop` and `leaveUnreviewedContinue`.
Future<bool> askToLeaveUnreviewed(BuildContext context,
    {required int saved, int unsavedPhotos = 0}) async {
  final l10n = AppLocalizations.of(context);
  const size = Size(120, 56);
  final stop = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('leaveUnreviewedDialog'),
      title: Text(l10n.leaveUnreviewedTitle),
      content: SingleChildScrollView(
        child: Text([
          l10n.leaveUnreviewedMessage(saved),
          if (unsavedPhotos > 0) l10n.leaveUnreviewedUnsaved(unsavedPhotos),
        ].join(' ')),
      ),
      actionsOverflowButtonSpacing: 8,
      actions: [
        OutlinedButton(
          key: const ValueKey('leaveUnreviewedStop'),
          onPressed: () => Navigator.of(context).pop(true),
          style: OutlinedButton.styleFrom(minimumSize: size),
          child: Text(l10n.leaveUnreviewedStop),
        ),
        FilledButton(
          key: const ValueKey('leaveUnreviewedContinue'),
          onPressed: () => Navigator.of(context).pop(false),
          style: FilledButton.styleFrom(minimumSize: size),
          child: Text(l10n.leaveUnreviewedContinue),
        ),
      ],
    ),
  );
  return stop ?? false;
}
