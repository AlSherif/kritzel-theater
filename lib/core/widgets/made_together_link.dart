// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// The row "Made together" on a thing's page (ADR-0033, decision 5; plan made-together): it
/// opens the chain from picture to story this thing belongs to. One row for every page, so it
/// reads the same wherever it shows. At least 56 px high.
class MadeTogetherLink extends StatelessWidget {
  const MadeTogetherLink({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '${l10n.madeTogether}, ${l10n.madeTogetherLine}',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('madeTogetherLink'),
          borderRadius: BorderRadius.circular(12),
          onTap: onOpen,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Icon(Icons.account_tree_outlined,
                    size: 32, color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n.madeTogether,
                          style: theme.textTheme.titleMedium),
                      Text(l10n.madeTogetherLine,
                          style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 28),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
