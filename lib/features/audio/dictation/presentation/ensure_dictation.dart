// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/dictation.dart';
import 'dictation_providers.dart';

/// For a microphone tap (ADR-0024): how to listen for [language] now, or null when not.
///
/// Reads the availability and the parent's setting on every tap (switching it off takes effect
/// at the next tap) and follows [dictationRoute]:
/// - [DictationRoute.onDevice] and [DictationRoute.deviceService] are answered at once;
/// - [DictationRoute.explain]: a dialog says that only the device's service could listen and
///   may send the voice to Apple or Google; "Ask a grown-up" opens the parent gate, and passing
///   it saves the setting on and answers [DictationRoute.deviceService]; "Type instead" or a
///   closed gate answer null;
/// - [DictationRoute.none]: a dialog says this device can't listen and typing works; null.
Future<DictationRoute?> ensureDictation(
    BuildContext context, String language) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final dictation = container.read(dictationProvider);
  final preferences = container.read(dictationPreferencesProvider);
  final route = dictationRoute(await dictation.availability(language),
      allowDeviceService: await preferences.allowDeviceService());
  if (!context.mounted) return null;
  switch (route) {
    case DictationRoute.onDevice:
    case DictationRoute.deviceService:
      return route;
    case DictationRoute.none:
      await _explainNone(context);
      return null;
    case DictationRoute.explain:
      if (!await _explainDeviceService(context) || !context.mounted) {
        return null;
      }
      final l10n = AppLocalizations.of(context);
      if (!await confirmByParent(context, action: l10n.dictationGateAction)) {
        return null;
      }
      try {
        await preferences.setAllowDeviceService(true);
      } on Object {
        // Not saved: allowed for this tap only.
      }
      return DictationRoute.deviceService;
  }
}

/// True when the family wants to ask a grown-up.
Future<bool> _explainDeviceService(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final ask = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('dictationExplain'),
      icon: const Icon(Icons.mic, size: 40),
      title: Text(l10n.dictationExplainTitle),
      content: SingleChildScrollView(child: Text(l10n.dictationExplainBody)),
      actions: [
        TextButton(
          key: const ValueKey('dictationTypeInstead'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.dictationTypeInstead),
        ),
        FilledButton(
          key: const ValueKey('dictationAskGrownUp'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.dictationExplainAllow),
        ),
      ],
    ),
  );
  return ask ?? false;
}

Future<void> _explainNone(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('dictationNone'),
      icon: const Icon(Icons.mic_off, size: 40),
      title: Text(l10n.dictationNoneTitle),
      content: SingleChildScrollView(child: Text(l10n.dictationNoneBody)),
      actions: [
        FilledButton(
          key: const ValueKey('dictationNoneOk'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.ok),
        ),
      ],
    ),
  );
}
