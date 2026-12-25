// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'ai_providers.dart';
import 'managed_ai_access.dart';

/// Shows the parent consent (FIRST_DRAFT Q7, ADR-0016 item 5) and stores it when the grown-up
/// agrees. Returns whether they agreed; "Not now" or closing the dialog stores nothing. The
/// caller is behind the parent gate already (the AI settings, or `ensureAiConsent`). For a managed
/// way (Kritzel AI) the dialog shows that way's own text (plan kritzel-ai-provider).
Future<bool> askForAiConsent(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final managed = container.read(managedAiAccessProvider);
  final isManaged = managed != null &&
      await container.read(providerSettingsProvider).currentId() ==
          managed.providerId;
  if (!context.mounted) return false;
  final agreed = await showDialog<bool>(
    context: context,
    builder: (_) => AiConsentDialog(managed: isManaged),
  );
  if (agreed != true) return false;
  await container.read(aiConsentProvider.notifier).give();
  return true;
}

/// The consent in short points: what is sent, to whom, when, the cost, and how to withdraw it;
/// big "Agree" and "Not now" buttons after the points, in the scrolling content: where the
/// dialog can't show everything at once (a phone in landscape), a parent reaches them only past
/// the points (plan exploration-fixes, U23). Pops with true for "Agree".
///
/// [managed]: the managed way's text (Kritzel AI: the Kritzel-Theater project sends to OpenRouter,
/// its processor; no account, an anonymous install id; paid by the project within the allowance),
/// drafted in plan kritzel-ai-provider and finalised with the privacy policy (plan 8).
class AiConsentDialog extends StatelessWidget {
  const AiConsentDialog({super.key, this.managed = false});

  final bool managed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    Widget point(IconData icon, String title, String text) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 32),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(text, style: textTheme.bodyLarge),
                  ],
                ),
              ),
            ],
          ),
        );
    // Wide enough for a thumb, narrow enough to sit side by side in a phone's dialog.
    const buttonSize = Size(120, 64);
    return AlertDialog(
      key: ValueKey(managed ? 'aiConsentDialog-managed' : 'aiConsentDialog'),
      scrollable: true,
      title: Text(l10n.aiConsentTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(managed ? l10n.kritzelAiConsentIntro : l10n.aiConsentIntro,
                style: textTheme.bodyLarge),
            point(Icons.crop_original, l10n.aiConsentWhatTitle,
                l10n.aiConsentWhat),
            point(Icons.cloud_outlined, l10n.aiConsentWhoTitle,
                managed ? l10n.kritzelAiConsentWho : l10n.aiConsentWho),
            point(Icons.touch_app_outlined, l10n.aiConsentWhenTitle,
                l10n.aiConsentWhen),
            point(
                Icons.account_balance_wallet_outlined,
                l10n.aiConsentCostTitle,
                managed ? l10n.kritzelAiConsentCost : l10n.aiConsentCost),
            point(Icons.undo, l10n.aiConsentWithdrawTitle,
                l10n.aiConsentWithdraw),
            const SizedBox(height: 8),
            Text(l10n.aiConsentPolicy,
                key: const ValueKey('aiConsentPolicy'),
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 24),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                key: const ValueKey('aiConsentButtons'),
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    key: const ValueKey('aiConsentNotNow'),
                    style: OutlinedButton.styleFrom(minimumSize: buttonSize),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(l10n.aiConsentNotNow),
                  ),
                  FilledButton(
                    key: const ValueKey('aiConsentAgree'),
                    style: FilledButton.styleFrom(minimumSize: buttonSize),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(l10n.aiConsentAgree),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
