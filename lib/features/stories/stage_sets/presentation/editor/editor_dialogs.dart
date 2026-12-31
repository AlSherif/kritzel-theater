// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/app_localizations.dart';
import '../stage_set_users.dart';

/// "Stories play this stage set" before a save that changes what they play: true for "Save as a
/// new copy", false for "Overwrite (N stories play the change)", null for cancel. [uses] are
/// the stories (at least one).
Future<bool?> askOverwriteOrCopy(BuildContext context, List<ResourceUse> uses) {
  final l10n = AppLocalizations.of(context);
  return showPaperDialog<bool>(
    context,
    builder: (context) => PaperDialog(
      key: const ValueKey('stageSetUsedDialog'),
      title: l10n.stageSetUsedTitle,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.stageSetUsedMessage(uses.length)),
          const SizedBox(height: 8),
          Text(usedInDetail(l10n, uses)!,
              key: const ValueKey('stageSetUsedBy')),
        ],
      ),
      actions: [
        ActionSpec(
          key: const ValueKey('stageSetUsedCancel'),
          rank: ActionRank.secondary,
          onPressed: () => Navigator.of(context).pop(),
          label: MaterialLocalizations.of(context).cancelButtonLabel,
        ),
        ActionSpec(
          key: const ValueKey('stageSetSaveAsCopy'),
          rank: ActionRank.secondary,
          onPressed: () => Navigator.of(context).pop(true),
          label: l10n.stageSetSaveAsCopy,
        ),
        ActionSpec(
          key: const ValueKey('stageSetOverwrite'),
          onPressed: () => Navigator.of(context).pop(false),
          label: l10n.stageSetOverwrite(uses.length),
        ),
      ],
    ),
  );
}

/// "Delete this screen?" with the stories that play it ([usedBy], null: none); true to delete.
Future<bool?> askDeleteScreen(BuildContext context, {String? usedBy}) {
  final l10n = AppLocalizations.of(context);
  return showPaperDialog<bool>(
    context,
    builder: (context) => PaperDialog(
      title: l10n.stageSetDeleteScreenQuestion,
      body: usedBy == null
          ? null
          : Text(usedBy, key: const ValueKey('stageSetDeleteScreenUsedBy')),
      actions: [
        ActionSpec(
          key: const ValueKey('stageSetDeleteScreenCancel'),
          rank: ActionRank.secondary,
          onPressed: () => Navigator.of(context).pop(false),
          label: MaterialLocalizations.of(context).cancelButtonLabel,
        ),
        ActionSpec(
          key: const ValueKey('stageSetDeleteScreenConfirm'),
          onPressed: () => Navigator.of(context).pop(true),
          label: l10n.delete,
        ),
      ],
    ),
  );
}
