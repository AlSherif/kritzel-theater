// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

import '../../kritzel_ai/kritzel_ai.dart';
import '../domain/subscribe_use_case.dart';
import '../domain/subscription_view.dart';
import 'purchases_providers.dart';

final _bigButton = FilledButton.styleFrom(
  minimumSize: const Size(240, 64),
  padding: const EdgeInsets.symmetric(horizontal: 24),
);

final _bigOutlined = OutlinedButton.styleFrom(
  minimumSize: const Size(240, 64),
  padding: const EdgeInsets.symmetric(horizontal: 24),
);

/// The Kritzel AI subscription in the Kritzel AI settings (plan subscription): "Subscribe: about
/// 150 stories a month for 1,99 €" (the store's price) behind the parent gate, or, while
/// subscribed, until when; "Restore purchases" and "Manage subscription" (the store's page).
/// Nothing while purchases are off (`purchases: false` in `kritzel_ai.json`).
class KritzelAiSubscriptionRow extends ConsumerWidget {
  const KritzelAiSubscriptionRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(purchasesOfferedProvider).value ?? false)) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(kritzelAiConfigProvider).value;
    final product = ref.watch(subscriptionProductProvider).value;
    final view = SubscriptionView.of(
      ref.watch(kritzelAiPeriodEndProvider).value,
      today: DateTime.now().toUtc(),
      allowanceUsd: config?.subscriptionUsd ?? 1.08,
      storyCostUsd: config?.storyCostUsd ?? 0.0072,
    );
    final language = Localizations.localeOf(context).toLanguageTag();

    final manage = OutlinedButton.icon(
      key: const ValueKey('kritzelAiManageSubscription'),
      style: _bigOutlined,
      onPressed: () => _manage(ref),
      icon: const Icon(Icons.open_in_new),
      label: Text(l10n.kritzelAiManageSubscription),
    );
    return Padding(
      key: const ValueKey('kritzelAiSubscription'),
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (view.active)
            Text(
              key: const ValueKey('kritzelAiSubscribed'),
              l10n.kritzelAiSubscribed(view.stories,
                  DateFormat.yMMMd(language).format(view.renewsOn!)),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: [
            if (!view.active)
              FilledButton.icon(
                key: const ValueKey('kritzelAiSubscribe'),
                style: _bigButton,
                onPressed: product == null ? null : () => _subscribe(context),
                icon: const Icon(Icons.star),
                label: Text(product == null
                    ? l10n.kritzelAiSubscribeUnavailable
                    : l10n.kritzelAiSubscribe(view.stories, product.price)),
              ),
            if (!view.active)
              OutlinedButton.icon(
                key: const ValueKey('kritzelAiRestore'),
                style: _bigOutlined,
                onPressed: () => _restore(context),
                icon: const Icon(Icons.restore),
                label: Text(l10n.kritzelAiRestore),
              ),
            manage,
          ]),
        ],
      ),
    );
  }

  Future<void> _subscribe(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    // The parent gate before the store's sheet, always: it spends money (decision 6).
    if (!await confirmByParent(context, action: l10n.kritzelAiSubscribeGate)) {
      return;
    }
    if (!context.mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final outcome =
        await container.read(subscriptionPurchasesProvider).subscribe();
    refreshKritzelAi(container);
    if (!context.mounted) return;
    await _tell(context, outcome, restored: false);
  }

  Future<void> _restore(BuildContext context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final outcome =
        await container.read(subscriptionPurchasesProvider).restore();
    refreshKritzelAi(container);
    if (!context.mounted) return;
    await _tell(context, outcome, restored: true);
  }

  Future<void> _manage(WidgetRef ref) async {
    final productId = ref.read(kritzelAiConfigProvider).value?.productId ??
        'kritzel_ai_monthly';
    await ref
        .read(manageSubscriptionLinkProvider)
        .open(ref.read(storePurchasesProvider).store, productId: productId);
  }

  static Future<void> _tell(BuildContext context, SubscribeOutcome? outcome,
      {required bool restored}) async {
    final l10n = AppLocalizations.of(context);
    final String? text = switch (outcome?.result) {
      null => l10n.kritzelAiRestoreNothing,
      SubscribeResult.subscribed =>
        restored ? l10n.kritzelAiRestoreDone : l10n.kritzelAiSubscribeDone,
      SubscribeResult.pending => l10n.kritzelAiSubscribePending,
      SubscribeResult.canceled => null,
      SubscribeResult.failed => l10n.kritzelAiSubscribeFailed,
      SubscribeResult.unavailable => l10n.kritzelAiSubscribeUnavailable,
      SubscribeResult.notConfirmed => null,
    };
    if (text != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          key: const ValueKey('kritzelAiSubscriptionNote'),
          content: Text(text)));
      return;
    }
    if (outcome?.result != SubscribeResult.notConfirmed) return;
    final problem = outcome!.problem;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('kritzelAiSubscriptionNotConfirmed'),
        title: Text(l10n.kritzelAiErrorTitle),
        content: Text([
          if (problem is KritzelAiProblem)
            kritzelAiProblemMessage(l10n, problem),
          l10n.kritzelAiSubscribeNotConfirmed,
        ].join('\n\n')),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 56)),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
  }
}

/// The "Disconnect" dialog's note while purchases are on: disconnecting doesn't cancel the
/// subscription, only the store can (owner, 2026-12-25), with the store's page.
class KritzelAiDisconnectSubscriptionNote extends ConsumerWidget {
  const KritzelAiDisconnectSubscriptionNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(purchasesOfferedProvider).value ?? false)) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    return Padding(
      key: const ValueKey('kritzelAiDisconnectSubscriptionNote'),
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.kritzelAiDisconnectSubscriptionNote),
          const SizedBox(height: 8),
          TextButton.icon(
            key: const ValueKey('kritzelAiDisconnectManage'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () {
              final productId =
                  ref.read(kritzelAiConfigProvider).value?.productId ??
                      'kritzel_ai_monthly';
              ref.read(manageSubscriptionLinkProvider).open(
                  ref.read(storePurchasesProvider).store,
                  productId: productId);
            },
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n.kritzelAiManageSubscription),
          ),
        ],
      ),
    );
  }
}
