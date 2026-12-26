// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';

// What the AI settings' cards share (review G5): the button sizes, the amounts, the failure
// messages, the snack bar and the consent right after connecting.

/// The size of the screen's buttons: big enough for a quick tap.
final bigButtonStyle = FilledButton.styleFrom(
  minimumSize: const Size(240, 64),
  padding: const EdgeInsets.symmetric(horizontal: 24),
);

final bigOutlinedStyle = OutlinedButton.styleFrom(
  minimumSize: const Size(240, 64),
  padding: const EdgeInsets.symmetric(horizontal: 24),
);

/// Right after connecting: the consent, unless the current one is stored already.
Future<void> askForConsentAfterConnecting(
    BuildContext context, WidgetRef ref) async {
  if (ref.read(aiConnectionProvider).value is! AiConnected) return;
  if (await ref.read(consentCheckProvider).hasCurrentConsent()) return;
  if (context.mounted) await askForAiConsent(context);
}

/// [amount] in USD for [language]: two decimals, more for small amounts (prices per picture).
String formatUsd(double amount, String language) {
  final digits = amount <= 0
      ? 2
      : (1 - (math.log(amount) / math.ln10).floor()).clamp(2, 6);
  return NumberFormat.currency(
          locale: language, name: 'USD', symbol: 'USD', decimalDigits: digits)
      .format(amount);
}

/// The message for a failed connect, paste or login ([language] for a daily limit's reset time).
String failureMessage(AppLocalizations l10n, Object failure,
        [String language = 'en']) =>
    switch (failure) {
      AiInvalidKey() || AiNotConnected() => l10n.aiErrorInvalidKey,
      AiNoCredit() => l10n.aiErrorNoCredit,
      AiRateLimited() => rateLimitMessage(l10n, failure, language),
      AiOffline() => l10n.aiErrorOffline,
      AiProviderUnavailable() => l10n.aiErrorProvider,
      LoginFailure(reason: LoginError.cancelled) => l10n.aiLoginCancelled,
      LoginFailure(reason: LoginError.timedOut) => l10n.aiLoginTimedOut,
      LoginFailure(reason: LoginError.denied) => l10n.aiLoginDenied,
      LoginFailure(reason: LoginError.noBrowser) => l10n.aiNoBrowser,
      LoginFailure() => l10n.aiLoginFailed,
      _ => l10n.aiErrorOther,
    };

void showSettingsMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
