// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show DrawnIcon, KIcons, PaperCard;
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';

/// "How the app reaches the AI" (store builds with Kritzel AI, plan kritzel-ai-provider): Kritzel
/// AI ("No account needed. Run by the Kritzel-Theater project with OpenRouter.") or the family's
/// own OpenRouter account. Each way keeps its own key and consent.
class WayCard extends ConsumerWidget {
  const WayCard({super.key, required this.managed, required this.way});

  final ManagedAiAccess managed;
  final String? way;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final way = this.way;
    return PaperCard(
      key: const ValueKey('aiWay'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const DrawnIcon(KIcons.send, size: 36),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(l10n.aiWayTitle, style: textTheme.headlineSmall)),
            ]),
            const SizedBox(height: 8),
            if (way == null)
              const LinearProgressIndicator()
            else
              RadioGroup<String>(
                groupValue: way,
                onChanged: (id) {
                  if (id == null || id == way) return;
                  ref.read(aiWayProvider.notifier).choose(id);
                },
                child: Column(children: [
                  RadioListTile<String>(
                    key: ValueKey('aiWay-${managed.providerId}'),
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 72,
                    value: managed.providerId,
                    title: Text(l10n.aiWayKritzel),
                    subtitle: Text(l10n.aiWayKritzelHint),
                  ),
                  RadioListTile<String>(
                    key: const ValueKey('aiWay-$openRouterOwnId'),
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 72,
                    value: openRouterOwnId,
                    title: Text(l10n.aiWayOwn),
                    subtitle: Text(l10n.aiWayOwnHint),
                  ),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
