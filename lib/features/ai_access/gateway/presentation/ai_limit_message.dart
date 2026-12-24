// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:intl/intl.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';

import '../domain/ai_failure.dart';

/// The message for [failure], a rate limit: for the free models' daily limit when it resets (in
/// local time, "today at …" or the day) and the way out (a paid model, or 10 USD of credits for
/// 1,000 free requests a day); for a busy free model "try again in a few minutes or use the paid
/// model" (plan provider-port); for a short-term limit "try again in a moment". [language] is the
/// app's locale tag; [now] for tests.
String rateLimitMessage(
    AppLocalizations l10n, AiRateLimited failure, String language,
    {DateTime? now}) {
  final resets = failure.dailyLimitResetsAt;
  if (resets != null) {
    return dailyLimitMessage(l10n, resets, language, now: now);
  }
  return failure.freeModelBusy
      ? l10n.aiErrorFreeModelBusy
      : l10n.aiErrorRateLimited;
}

/// The message for the free models' daily limit, reset at [resetsAt]; for consumers that keep
/// the time in their own failure type.
String dailyLimitMessage(
    AppLocalizations l10n, DateTime resetsAt, String language,
    {DateTime? now}) {
  final local = resetsAt.toLocal();
  final today = (now ?? DateTime.now()).toLocal();
  final time = DateFormat.jm(language).format(local);
  final sameDay = local.year == today.year &&
      local.month == today.month &&
      local.day == today.day;
  return l10n.aiErrorDailyLimit(sameDay
      ? l10n.aiLimitResetToday(time)
      : l10n.aiLimitResetOn(DateFormat.MMMEd(language).format(local), time));
}
