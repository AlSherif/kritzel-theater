// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show
        ActionRank,
        ActionSpec,
        DrawnIcon,
        IconId,
        KIcons,
        KritzelButton,
        PaperCard,
        PaperDialog,
        showNote,
        showPaperDialog;
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import '../domain/allowance_view.dart';
import '../domain/kritzel_ai_registration_use_case.dart';
import 'invite_code_dialog.dart';
import 'kritzel_ai_access.dart';
import 'kritzel_ai_providers.dart';
import 'kritzel_ai_subscription_slot.dart';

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

    final setUp = KritzelButton(
      key: const ValueKey('kritzelAiSetUp'),
      label: l10n.kritzelAiSetUp,
      icon: KIcons.ai,
      onPressed: () => setUpKritzelAi(context, gatePassed: true),
    );
    final disconnect = KritzelButton(
      key: const ValueKey('kritzelAiDisconnect'),
      label: l10n.kritzelAiDisconnect,
      icon: KIcons.unlink,
      rank: ActionRank.secondary,
      onPressed: () => _disconnect(context, ref),
    );
    final useOwn = KritzelButton(
      key: const ValueKey('kritzelAiUseOwn'),
      label: l10n.kritzelAiUseOwn,
      icon: KIcons.key,
      rank: ActionRank.secondary,
      onPressed: () => ref.read(aiWayProvider.notifier).choose(openRouterOwnId),
    );

    final (IconId icon, String title, List<Widget> body) =
        switch (connection.value) {
      null => (
          KIcons.waiting,
          l10n.kritzelAiSettingUp,
          [const LinearProgressIndicator()],
        ),
      AiDisconnected() || AiWaitingForLogin() => (
          KIcons.cloudOff,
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
            KIcons.cloudDone,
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
                KritzelButton(
                  key: const ValueKey('kritzelAiInvite'),
                  label: l10n.kritzelAiInviteButton,
                  icon: KIcons.key,
                  rank: ActionRank.secondary,
                  onPressed: () => _redeem(context, ref),
                ),
                disconnect,
              ]),
            ],
          );
        }(),
      AiKeyRejected() => (
          KIcons.keyOff,
          l10n.kritzelAiKeyRejected,
          [
            Wrap(spacing: 12, runSpacing: 12, children: [
              KritzelButton(
                key: const ValueKey('kritzelAiSetUpAgain'),
                label: l10n.kritzelAiSetUpAgain,
                icon: KIcons.refresh,
                onPressed: () => setUpKritzelAi(context, gatePassed: true),
              ),
              disconnect,
            ]),
          ],
        ),
    };

    return PaperCard(
      key: ValueKey('kritzelAi-${connection.value.runtimeType}'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              DrawnIcon(icon, size: 36),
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
        showNote(context, AppLocalizations.of(context).kritzelAiInviteRedeemed);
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
    final confirmed = await showPaperDialog<bool>(
      context,
      builder: (context) => PaperDialog(
        key: const ValueKey('kritzelAiDisconnectDialog'),
        title: l10n.kritzelAiDisconnectQuestion,
        body: SingleChildScrollView(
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
          ActionSpec(
            label: l10n.cancel,
            rank: ActionRank.secondary,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          ActionSpec(
            key: const ValueKey('kritzelAiDisconnectConfirm'),
            label: l10n.kritzelAiDisconnect,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await container.read(kritzelAiRegistrationProvider).disconnect();
    refreshKritzelAi(container);
  }
}
