// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/ai_problem.dart';
import 'ai_limit_message.dart';
import 'ai_providers.dart' show aiAllowanceInUseProvider;

/// The friendly message for [problem] (plan ai-scan, Decision 8), the same for every consumer
/// (architecture review A5): the free models' daily limit ([dailyLimitResetsAt]) says when it
/// resets and the way out ([dailyLimitMessage]). [language] is the app's locale tag. With
/// [allowance] (requests go through Kritzel AI's allowance: `aiAllowanceInUseProvider`) a used-up
/// credit reads as this month's allowance, with the ways out (plan kritzel-ai-provider).
String aiProblemMessage(
        AppLocalizations l10n, AiProblem problem, String language,
        {DateTime? dailyLimitResetsAt, bool allowance = false}) =>
    switch (problem) {
      AiProblem.notConnected => l10n.aiScanErrorNotConnected,
      AiProblem.noConsent => l10n.aiScanErrorNoConsent,
      AiProblem.invalidKey => l10n.aiErrorInvalidKey,
      AiProblem.noCredit =>
        allowance ? l10n.kritzelAiAllowanceUsedUp : l10n.aiErrorNoCredit,
      AiProblem.rateLimited => switch (dailyLimitResetsAt) {
          final resets? => dailyLimitMessage(l10n, resets, language),
          null => l10n.aiErrorRateLimited,
        },
      AiProblem.freeModelBusy => l10n.aiErrorFreeModelBusy,
      AiProblem.offline => l10n.aiErrorOffline,
      AiProblem.providerUnavailable => l10n.aiErrorProvider,
      AiProblem.modelUnsupported => l10n.aiScanErrorModel,
      AiProblem.invalidOutput => l10n.aiScanErrorAnswer,
      AiProblem.unsuitable => l10n.aiErrorUnsuitable,
    };

/// Whether requests go through Kritzel AI's allowance now ([aiAllowanceInUseProvider], read when
/// the send was prepared), for [aiProblemMessage]'s `allowance`; false while unknown.
bool aiUsesAllowance(BuildContext context) {
  try {
    return ProviderScope.containerOf(context, listen: false)
            .read(aiAllowanceInUseProvider)
            .value ??
        false;
  } on Object {
    return false;
  }
}

/// Whether the way out of [problem] is in the AI settings (connect, another key or model, or a
/// paid model when the free models' daily limit is used up or a free model is busy).
bool aiProblemNeedsSettings(AiProblem problem,
        {DateTime? dailyLimitResetsAt}) =>
    switch (problem) {
      AiProblem.notConnected ||
      AiProblem.invalidKey ||
      AiProblem.noCredit ||
      AiProblem.modelUnsupported ||
      AiProblem.freeModelBusy =>
        true,
      AiProblem.rateLimited => dailyLimitResetsAt != null,
      _ => false,
    };

/// The languages a model is asked to write its texts in.
const aiTextLanguages = {'de', 'en'};

/// The language the AI writes texts in: the app's ('de' or 'en'; any other: 'en').
String aiTextLanguageOf(BuildContext context) {
  final code = Localizations.localeOf(context).languageCode;
  return aiTextLanguages.contains(code) ? code : 'en';
}
