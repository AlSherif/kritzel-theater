// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import 'settings_common.dart';

/// The parent's consent: given on a date, or not; give it (the consent dialog) or withdraw it.
class ConsentCard extends ConsumerWidget {
  const ConsentCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final consent = ref.watch(aiConsentProvider);
    final given = consent.value;
    return Card(
      key: ValueKey(given == null ? 'aiConsent-none' : 'aiConsent-given'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(given == null ? Icons.shield_outlined : Icons.verified_user,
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
                    ? FilledButton.icon(
                        key: const ValueKey('aiConsentGive'),
                        style: bigButtonStyle,
                        onPressed: () => askForAiConsent(context),
                        icon: const Icon(Icons.fact_check_outlined),
                        label: Text(l10n.aiConsentGive),
                      )
                    : OutlinedButton.icon(
                        key: const ValueKey('aiConsentWithdraw'),
                        style: bigOutlinedStyle,
                        onPressed: () =>
                            ref.read(aiConsentProvider.notifier).withdraw(),
                        icon: const Icon(Icons.undo),
                        label: Text(l10n.aiConsentWithdrawButton),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
