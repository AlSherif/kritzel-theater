// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/app_localizations.dart';
import '../stage_set_users.dart';

/// "Stories play this stage set" before a save that changes what they play: true for "Save as a
/// new copy", false for "Overwrite (N stories play the change)", null for cancel. [uses] are
/// the stories (at least one).
Future<bool?> askOverwriteOrCopy(BuildContext context, List<ResourceUse> uses) {
  final l10n = AppLocalizations.of(context);
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('stageSetUsedDialog'),
      title: Text(l10n.stageSetUsedTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.stageSetUsedMessage(uses.length)),
            const SizedBox(height: 8),
            Text(usedInDetail(l10n, uses)!,
                key: const ValueKey('stageSetUsedBy')),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('stageSetUsedCancel'),
          style: TextButton.styleFrom(minimumSize: const Size(0, 56)),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        OutlinedButton(
          key: const ValueKey('stageSetSaveAsCopy'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.stageSetSaveAsCopy),
        ),
        FilledButton(
          key: const ValueKey('stageSetOverwrite'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.stageSetOverwrite(uses.length)),
        ),
      ],
    ),
  );
}

/// "Delete this screen?" with the stories that play it ([usedBy], null: none); true to delete.
Future<bool?> askDeleteScreen(BuildContext context, {String? usedBy}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.stageSetDeleteScreenQuestion),
          if (usedBy != null) ...[
            const SizedBox(height: 8),
            Text(usedBy, key: const ValueKey('stageSetDeleteScreenUsedBy')),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('stageSetDeleteScreenCancel'),
          style: TextButton.styleFrom(minimumSize: const Size(0, 56)),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          key: const ValueKey('stageSetDeleteScreenConfirm'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.delete),
        ),
      ],
    ),
  );
}
