// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:material_ui/material_ui.dart';

/// The rate-limit messages: the free models' daily limit with its reset time (local) and the way
/// out; a short-term limit as before.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('de');
  });

  final now = DateTime(2026, 12, 16, 10);

  for (final locale in const [Locale('en'), Locale('de')]) {
    final l10n = lookupAppLocalizations(locale);
    final language = locale.toLanguageTag();

    test('a short-term limit: try again in a moment ($language)', () {
      expect(rateLimitMessage(l10n, const AiRateLimited(), language, now: now),
          l10n.aiErrorRateLimited);
    });

    test(
        'a busy free model: try again in a few minutes or the paid one '
        '($language)', () {
      // A 429 from upstream on a `:free` model (plan provider-port, Decision 5).
      expect(
          rateLimitMessage(
              l10n, const AiRateLimited(freeModelBusy: true), language,
              now: now),
          l10n.aiErrorFreeModelBusy);
      expect(aiProblemMessage(l10n, AiProblem.freeModelBusy, language),
          l10n.aiErrorFreeModelBusy);
      expect(aiProblemNeedsSettings(AiProblem.freeModelBusy), isTrue);
      // The daily limit keeps its own message.
      expect(
          rateLimitMessage(
              l10n,
              AiRateLimited(
                  freeModelBusy: true,
                  dailyLimitResetsAt: DateTime(2026, 12, 16, 13).toUtc()),
              language,
              now: now),
          contains('10 USD'));
    });

    test('the daily limit resets later today ($language)', () {
      final resets = DateTime(2026, 12, 16, 13).toUtc();
      final message = rateLimitMessage(
          l10n, AiRateLimited(dailyLimitResetsAt: resets), language,
          now: now);
      expect(
          message,
          l10n.aiErrorDailyLimit(l10n.aiLimitResetToday(
              DateFormat.jm(language).format(resets.toLocal()))));
      expect(message, contains(language == 'de' ? '13:00' : '1:00'));
      expect(message, contains('10 USD'));
    });

    test('the daily limit resets on another day ($language)', () {
      final resets = DateTime(2026, 12, 17, 1);
      expect(
          dailyLimitMessage(l10n, resets, language, now: now),
          l10n.aiErrorDailyLimit(l10n.aiLimitResetOn(
              DateFormat.MMMEd(language).format(resets),
              DateFormat.jm(language).format(resets))));
    });
  }

  test('the busy message, English and German', () {
    expect(lookupAppLocalizations(const Locale('en')).aiErrorFreeModelBusy,
        'This free model is busy; try again in a few minutes or use the paid model.');
    expect(lookupAppLocalizations(const Locale('de')).aiErrorFreeModelBusy,
        allOf(contains('kostenlose Modell'), contains('kostenpflichtige')));
  });

  test('the English and German texts name the way out', () {
    expect(lookupAppLocalizations(const Locale('en')).aiErrorDailyLimit('x'),
        allOf(contains('paid model'), contains('1,000')));
    expect(lookupAppLocalizations(const Locale('de')).aiErrorDailyLimit('x'),
        allOf(contains('bezahltes Modell'), contains('1.000')));
  });
}
