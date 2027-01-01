// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show PaperCard;
import 'package:material_ui/material_ui.dart';

import '../../safety/safety.dart';

/// "Words marked as fine" (plan language-check, Decision 10; behind the settings hub's parent
/// gate, like the whole AI settings): the words a parent marked as fine for the language check
/// on this device, each removable.
class FineWordsCard extends ConsumerWidget {
  const FineWordsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final words = ref.watch(fineWordListProvider).value ?? const <String>[];
    return PaperCard(
      key: const ValueKey('aiFineWords'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.aiFineWordsTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(l10n.aiFineWordsLine),
            const SizedBox(height: 8),
            if (words.isEmpty)
              Text(l10n.aiFineWordsEmpty,
                  key: const ValueKey('aiFineWordsEmpty'),
                  style: theme.textTheme.bodySmall)
            else
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final word in words)
                  InputChip(
                    key: ValueKey('aiFineWord-$word'),
                    label: Text(word),
                    deleteButtonTooltipMessage: l10n.aiFineWordsRemove(word),
                    onDeleted: () async {
                      await ref.read(fineWordsProvider).remove(word);
                      ref.invalidate(fineWordListProvider);
                    },
                  ),
              ]),
          ],
        ),
      ),
    );
  }
}
