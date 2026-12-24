// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/ai_problem.dart';
import 'ai_limit_message.dart';

/// The friendly message for [problem] (plan ai-scan, Decision 8), the same for every consumer
/// (architecture review A5): the free models' daily limit ([dailyLimitResetsAt]) says when it
/// resets and the way out ([dailyLimitMessage]). [language] is the app's locale tag.
String aiProblemMessage(
        AppLocalizations l10n, AiProblem problem, String language,
        {DateTime? dailyLimitResetsAt}) =>
    switch (problem) {
      AiProblem.notConnected => l10n.aiScanErrorNotConnected,
      AiProblem.noConsent => l10n.aiScanErrorNoConsent,
      AiProblem.invalidKey => l10n.aiErrorInvalidKey,
      AiProblem.noCredit => l10n.aiErrorNoCredit,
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
