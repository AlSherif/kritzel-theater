// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/themes/themes.dart';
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
  final stop = await showPaperDialog<bool>(
    context,
    builder: (context) => PaperDialog(
      key: const ValueKey('leaveUnreviewedDialog'),
      title: l10n.leaveUnreviewedTitle,
      body: Text([
        l10n.leaveUnreviewedMessage(saved),
        if (unsavedPhotos > 0) l10n.leaveUnreviewedUnsaved(unsavedPhotos),
      ].join(' ')),
      actions: [
        ActionSpec(
          key: const ValueKey('leaveUnreviewedStop'),
          label: l10n.leaveUnreviewedStop,
          rank: ActionRank.secondary,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        ActionSpec(
          key: const ValueKey('leaveUnreviewedContinue'),
          label: l10n.leaveUnreviewedContinue,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    ),
  );
  return stop ?? false;
}
