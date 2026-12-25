// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import '../domain/kritzel_ai_registration_use_case.dart';
import 'invite_code_dialog.dart';
import 'kritzel_ai_providers.dart';
import 'kritzel_ai_settings_section.dart';
import 'kritzel_ai_subscription_slot.dart';

/// Kritzel AI as the gateway's [ManagedAiAccess] (plan kritzel-ai-provider): wired only by the
/// store builds (`ai_access_store.dart`).
final class KritzelAiAccess implements ManagedAiAccess {
  KritzelAiAccess(this._ref);

  final Ref _ref;

  @override
  String get providerId => kritzelAiId;

  @override
  int get consentVersion => kritzelAiConsentVersion;

  @override
  Future<bool> isSetUp() async {
    try {
      return (await _ref.read(kritzelAiVaultProvider).read()).key != null;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> setUp(BuildContext context, {bool gatePassed = false}) =>
      setUpKritzelAi(context, gatePassed: gatePassed);

  @override
  Widget settingsSection() => const KritzelAiSettingsSection();

  @override
  Future<void> start() async {
    try {
      await _ref.read(kritzelAiSubscriptionSlotProvider)?.start();
    } on Object {
      // Never blocks or breaks the start; the next start tries again.
    }
  }

  @override
  Future<bool> offersSubscription() async {
    try {
      return await _ref.read(kritzelAiSubscriptionSlotProvider)?.offered() ??
          false;
    } on Object {
      return false;
    }
  }
}

/// Sets Kritzel AI up: the parent gate (unless [gatePassed]), its consent when not given yet, the
/// invite code for a new install (optional), then the registration with a progress dialog; a
/// failure is shown with its message. Returns whether Kritzel AI is ready.
Future<bool> setUpKritzelAi(BuildContext context,
    {bool gatePassed = false}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final l10n = AppLocalizations.of(context);
  if (!gatePassed &&
      !await confirmByParent(context, action: l10n.kritzelAiGateAction)) {
    return false;
  }
  if (!context.mounted) return false;
  if (!await container.read(consentStoreProvider).hasCurrentConsent()) {
    if (!context.mounted || !await askForAiConsent(context)) return false;
  }
  String? code;
  final vault = container.read(kritzelAiVaultProvider);
  final known = await vault
      .read()
      .then((c) => c.installSecret != null, onError: (Object _) => false);
  if (!known) {
    // A new install: the invite code is offered (a kept secret rotates; no code needed).
    if (!context.mounted) return false;
    final choice = await showInviteCodeDialog(context, setUp: true);
    if (choice == null) return false;
    code = choice;
  }
  if (!context.mounted) return false;
  final registration = container.read(kritzelAiRegistrationProvider);
  try {
    await runWithKritzelAiProgress(
        context, () => registration.register(inviteCode: code));
  } on KritzelAiFailure catch (failure) {
    if (context.mounted) await showKritzelAiProblem(context, failure.problem);
    return false;
  } finally {
    refreshKritzelAi(container);
  }
  return true;
}

/// Reads the connection, "AI available" and the allowance again after a change.
void refreshKritzelAi(ProviderContainer container) {
  container.invalidate(aiConnectionProvider);
  container
    ..invalidate(aiAccountConnectedProvider)
    ..invalidate(aiNeedsSetUpProvider);
  container
    ..invalidate(kritzelAiMonthlyProvider)
    ..invalidate(kritzelAiPeriodEndProvider)
    ..invalidate(aiSubscriptionOfferedProvider);
}

/// Runs [work] behind a dialog that can't be closed ("Setting up Kritzel AI…").
Future<T> runWithKritzelAiProgress<T>(
    BuildContext context, Future<T> Function() work) async {
  final l10n = AppLocalizations.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  var shown = true;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        key: const ValueKey('kritzelAiProgress'),
        content: Row(children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 20),
          Expanded(child: Text(l10n.kritzelAiSettingUp)),
        ]),
      ),
    ),
  ).whenComplete(() => shown = false);
  try {
    return await work();
  } finally {
    if (shown) navigator.pop();
  }
}

/// The family's message for [problem].
String kritzelAiProblemMessage(
        AppLocalizations l10n, KritzelAiProblem problem) =>
    switch (problem) {
      KritzelAiProblem.deviceNotChecked => l10n.kritzelAiErrorDevice,
      KritzelAiProblem.inviteRequired => l10n.kritzelAiErrorInviteRequired,
      KritzelAiProblem.purchaseInvalid => l10n.kritzelAiErrorPurchaseInvalid,
      KritzelAiProblem.purchaseNotAccepted =>
        l10n.kritzelAiErrorPurchaseNotAccepted,
      KritzelAiProblem.purchaseInactive => l10n.kritzelAiErrorPurchaseInactive,
      KritzelAiProblem.purchasesOff => l10n.kritzelAiErrorPurchasesOff,
      KritzelAiProblem.inviteNotValid => l10n.kritzelAiErrorInvite,
      KritzelAiProblem.allowanceSpent => l10n.kritzelAiErrorSpent,
      KritzelAiProblem.tooMany => l10n.kritzelAiErrorTooMany,
      KritzelAiProblem.unavailable => l10n.kritzelAiErrorUnavailable,
      KritzelAiProblem.offline => l10n.kritzelAiErrorOffline,
      KritzelAiProblem.notRegistered => l10n.kritzelAiErrorNotRegistered,
      KritzelAiProblem.failed => l10n.kritzelAiErrorFailed,
    };

/// Shows [problem]'s message in a dialog with OK.
Future<void> showKritzelAiProblem(
        BuildContext context, KritzelAiProblem problem) =>
    showDialog<void>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          key: ValueKey('kritzelAiError-${problem.name}'),
          title: Text(l10n.kritzelAiErrorTitle),
          content: Text(kritzelAiProblemMessage(l10n, problem)),
          actions: [
            FilledButton(
              key: const ValueKey('kritzelAiErrorOk'),
              style: FilledButton.styleFrom(minimumSize: const Size(120, 56)),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.ok),
            ),
          ],
        );
      },
    );
