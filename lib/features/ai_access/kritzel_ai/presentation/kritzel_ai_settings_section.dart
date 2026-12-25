// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import '../domain/allowance_view.dart';
import '../domain/kritzel_ai_registration_use_case.dart';
import 'invite_code_dialog.dart';
import 'kritzel_ai_access.dart';
import 'kritzel_ai_providers.dart';
import 'kritzel_ai_subscription_slot.dart';

final _bigButton = FilledButton.styleFrom(
  minimumSize: const Size(240, 64),
  padding: const EdgeInsets.symmetric(horizontal: 24),
);

final _bigOutlined = OutlinedButton.styleFrom(
  minimumSize: const Size(240, 64),
  padding: const EdgeInsets.symmetric(horizontal: 24),
);

/// Kritzel AI in the AI settings while it is the chosen way (behind the settings hub's parent
/// gate): not set up yet ("Set up Kritzel AI"), or ready with the allowance left as stories
/// ("About N stories left this month", decision 2) and what an AI background clean-up uses, the
/// invite code and "Disconnect Kritzel AI"; a key OpenRouter no longer takes can be set up again
/// (the install secret gets a new key). When the allowance is used up it offers the own account.
class KritzelAiSettingsSection extends ConsumerWidget {
  const KritzelAiSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final connection = ref.watch(aiConnectionProvider);
    final config = ref.watch(kritzelAiConfigProvider).value;
    final monthly = ref.watch(kritzelAiMonthlyProvider).value ?? true;
    final subscription = ref.watch(kritzelAiSubscriptionSlotProvider);

    final setUp = FilledButton.icon(
      key: const ValueKey('kritzelAiSetUp'),
      style: _bigButton,
      onPressed: () => setUpKritzelAi(context, gatePassed: true),
      icon: const Icon(Icons.auto_awesome),
      label: Text(l10n.kritzelAiSetUp),
    );
    final disconnect = OutlinedButton.icon(
      key: const ValueKey('kritzelAiDisconnect'),
      style: _bigOutlined,
      onPressed: () => _disconnect(context, ref),
      icon: const Icon(Icons.link_off),
      label: Text(l10n.kritzelAiDisconnect),
    );
    final useOwn = OutlinedButton.icon(
      key: const ValueKey('kritzelAiUseOwn'),
      style: _bigOutlined,
      onPressed: () => ref.read(aiWayProvider.notifier).choose(openRouterOwnId),
      icon: const Icon(Icons.key),
      label: Text(l10n.kritzelAiUseOwn),
    );

    final (IconData icon, String title, List<Widget> body) =
        switch (connection.value) {
      null => (
          Icons.hourglass_top,
          l10n.kritzelAiSettingUp,
          [const LinearProgressIndicator()],
        ),
      AiDisconnected() || AiWaitingForLogin() => (
          Icons.cloud_off,
          l10n.kritzelAiNotSetUp,
          [
            Text(l10n.kritzelAiNotSetUpHint),
            const SizedBox(height: 16),
            Align(alignment: AlignmentDirectional.centerStart, child: setUp),
          ],
        ),
      AiConnected(:final info) => () {
          final remaining = info == null
              ? null
              : info.remainingUsd ??
                  (info.limitUsd == null
                      ? null
                      : info.limitUsd! - info.usageUsd);
          final view = AllowanceView.of(remaining,
              storyCostUsd: config?.storyCostUsd ?? 0.0072, monthly: monthly);
          return (
            Icons.cloud_done,
            l10n.kritzelAiReady,
            [
              Text(
                key: const ValueKey('kritzelAiAllowance'),
                switch (view) {
                  null => l10n.kritzelAiAllowanceUnknown,
                  AllowanceView(usedUp: true, monthly: true) =>
                    l10n.kritzelAiUsedUpMonth,
                  AllowanceView(usedUp: true) => l10n.kritzelAiUsedUp,
                  AllowanceView(fewerThanTen: true, monthly: true) =>
                    l10n.kritzelAiFewStoriesLeftMonth,
                  AllowanceView(fewerThanTen: true) =>
                    l10n.kritzelAiFewStoriesLeft,
                  AllowanceView(:final aboutStories, monthly: true) =>
                    l10n.kritzelAiStoriesLeftMonth(aboutStories),
                  AllowanceView(:final aboutStories) =>
                    l10n.kritzelAiStoriesLeft(aboutStories),
                },
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(l10n.kritzelAiCleanUpNote(config?.cleanUpStories ?? 12)),
              if (subscription != null) subscription.settingsRow(),
              const SizedBox(height: 16),
              Wrap(spacing: 12, runSpacing: 12, children: [
                if (view?.usedUp ?? false) useOwn,
                OutlinedButton.icon(
                  key: const ValueKey('kritzelAiInvite'),
                  style: _bigOutlined,
                  onPressed: () => _redeem(context, ref),
                  icon: const Icon(Icons.confirmation_number_outlined),
                  label: Text(l10n.kritzelAiInviteButton),
                ),
                disconnect,
              ]),
            ],
          );
        }(),
      AiKeyRejected() => (
          Icons.key_off,
          l10n.kritzelAiKeyRejected,
          [
            Wrap(spacing: 12, runSpacing: 12, children: [
              FilledButton.icon(
                key: const ValueKey('kritzelAiSetUpAgain'),
                style: _bigButton,
                onPressed: () => setUpKritzelAi(context, gatePassed: true),
                icon: const Icon(Icons.refresh),
                label: Text(l10n.kritzelAiSetUpAgain),
              ),
              disconnect,
            ]),
          ],
        ),
    };

    return Card(
      key: ValueKey('kritzelAi-${connection.value.runtimeType}'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(icon, size: 36),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: textTheme.headlineSmall)),
            ]),
            const SizedBox(height: 12),
            ...body,
          ],
        ),
      ),
    );
  }

  Future<void> _redeem(BuildContext context, WidgetRef ref) async {
    final code = await showInviteCodeDialog(context, setUp: false);
    if (code == null || code.isEmpty || !context.mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final registration = container.read(kritzelAiRegistrationProvider);
    try {
      await runWithKritzelAiProgress(
          context, () => registration.redeemInvite(code));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(AppLocalizations.of(context).kritzelAiInviteRedeemed)));
      }
    } on KritzelAiFailure catch (failure) {
      if (context.mounted) await showKritzelAiProblem(context, failure.problem);
    } finally {
      refreshKritzelAi(container);
    }
  }

  Future<void> _disconnect(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('kritzelAiDisconnectDialog'),
        title: Text(l10n.kritzelAiDisconnectQuestion),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.kritzelAiDisconnectHint),
              if (container.read(kritzelAiSubscriptionSlotProvider)
                  case final slot?)
                slot.disconnectNote(),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('kritzelAiDisconnectConfirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.kritzelAiDisconnect),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await container.read(kritzelAiRegistrationProvider).disconnect();
    refreshKritzelAi(container);
  }
}
