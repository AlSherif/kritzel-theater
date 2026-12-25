// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/ai_request.dart';
import '../domain/cost_gate.dart' show isFreeModel;
import 'ai_providers.dart';
import 'consent_dialog.dart';
import 'managed_ai_access.dart';

/// For a consumer's send button: true at once when the parent's current consent is stored;
/// otherwise asks behind the parent gate, then shows the consent. Returns false when the gate
/// is closed or the grown-up chooses "Not now" (nothing is stored then). The gateway refuses
/// requests without consent anyway; this lets the family give it at the moment it is needed.
///
/// When requests go through a managed way that isn't set up yet (Kritzel AI in a store build
/// without an own key, plan kritzel-ai-provider), its set-up runs instead: the parent gate, its
/// consent, an optional invite code and the registration.
Future<bool> ensureAiConsent(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final managed = container.read(managedAiAccessProvider);
  // Known before a failure needs it (a used-up allowance reads as the allowance's).
  container
    ..read(aiAllowanceInUseProvider)
    ..read(aiSubscriptionOfferedProvider);
  if (managed != null &&
      await container.read(providerSettingsProvider).currentId() ==
          managed.providerId &&
      !await managed.isSetUp()) {
    if (!context.mounted) return false;
    return managed.setUp(context);
  }
  // The store, not a cached state: the same check the gateway makes.
  if (await container.read(consentStoreProvider).hasCurrentConsent()) {
    return true;
  }
  if (!context.mounted) return false;
  final l10n = AppLocalizations.of(context);
  if (!await confirmByParent(context, action: l10n.aiConsentGateAction)) {
    return false;
  }
  if (!context.mounted) return false;
  return askForAiConsent(context);
}

/// For a consumer's send button, before every send ("Analyze", "try again", …): the consent
/// ([ensureAiConsent]), then the cost gate (owner, 2026-12-17; architecture review A7). When the
/// parent switched it on in the AI settings and the slot's model is paid, today's spend plus
/// [maxCostUsd] (the send's upper estimate) over the daily limit, or an unknown estimate (null),
/// asks for the parent gate; passing it allows this one send. Returns false when nothing
/// may be sent.
///
/// One tap that sends with several slots (the one-tap story: the scans with the vision slot,
/// then the story with the story slot; plan one-tap-story, ADR-0016 note) names the others in
/// [alsoSlots] and passes the sum of every send in [maxCostUsd]: the gate asks when any of the
/// slots' models is paid and the sum passes the limit, once for the whole tap.
Future<bool> ensureAiSend(BuildContext context,
    {required AiModelSlot slot,
    Set<AiModelSlot> alsoSlots = const {},
    required Future<double?> Function() maxCostUsd}) async {
  if (!await ensureAiConsent(context) || !context.mounted) return false;
  final container = ProviderScope.containerOf(context, listen: false);
  final costs = container.read(costGateStoreProvider);
  final gate = await costs.gate();
  if (!gate.enabled) return true;
  final settings = container.read(modelSettingsProvider);
  final models = [
    for (final s in {slot, ...alsoSlots}) await settings.modelFor(s),
  ];
  // A paid one decides (the gate lets free models through); all free: the first.
  final model =
      models.firstWhere((m) => !isFreeModel(m), orElse: () => models.first);
  double? estimate;
  try {
    estimate = await maxCostUsd();
  } on Object {
    estimate = null;
  }
  final spent = await costs.spentToday();
  if (!gate.needsParent(
      model: model, spentTodayUsd: spent, estimateUsd: estimate)) {
    return true;
  }
  if (!context.mounted) return false;
  final l10n = AppLocalizations.of(context);
  final language = Localizations.localeOf(context).toLanguageTag();
  return confirmByParent(context,
      action: l10n.aiCostGateAction(usdAmount(gate.dailyLimitUsd, language)));
}

/// [usd] with two decimals in [language]'s format ("0.50", "0,50").
String usdAmount(double usd, String language) =>
    NumberFormat.decimalPatternDigits(locale: language, decimalDigits: 2)
        .format(usd);
