// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

import 'ai_providers.dart';
import 'consent_dialog.dart';

/// For a consumer's send button: true at once when the parent's current consent is stored;
/// otherwise asks behind the parent gate, then shows the consent. Returns false when the gate
/// is closed or the grown-up chooses "Not now" (nothing is stored then). The gateway refuses
/// requests without consent anyway; this lets the family give it at the moment it is needed.
Future<bool> ensureAiConsent(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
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
