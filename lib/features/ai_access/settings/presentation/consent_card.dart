// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show ActionRank, DrawnIcon, KIcons, KritzelButton, PaperCard;
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';

/// The parent's consent: given on a date, or not; give it (the consent dialog) or withdraw it.
class ConsentCard extends ConsumerWidget {
  const ConsentCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final consent = ref.watch(aiConsentProvider);
    final given = consent.value;
    return PaperCard(
      key: ValueKey(given == null ? 'aiConsent-none' : 'aiConsent-given'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              DrawnIcon(given == null ? KIcons.privacy : KIcons.checked,
                  size: 36),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(l10n.aiConsentHeading,
                      style: textTheme.headlineSmall)),
            ]),
            const SizedBox(height: 12),
            if (consent.isLoading)
              const LinearProgressIndicator()
            else ...[
              Text(given == null
                  ? l10n.aiConsentNotGiven
                  : l10n.aiConsentGiven(given.givenAt.toLocal())),
              const SizedBox(height: 16),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: given == null
                    ? KritzelButton(
                        key: const ValueKey('aiConsentGive'),
                        label: l10n.aiConsentGive,
                        icon: KIcons.checked,
                        onPressed: () => askForAiConsent(context),
                      )
                    : KritzelButton(
                        key: const ValueKey('aiConsentWithdraw'),
                        label: l10n.aiConsentWithdrawButton,
                        icon: KIcons.undo,
                        rank: ActionRank.secondary,
                        onPressed: () =>
                            ref.read(aiConsentProvider.notifier).withdraw(),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
