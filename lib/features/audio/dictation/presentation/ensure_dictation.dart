// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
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
  final ask = await showPaperDialog<bool>(
    context,
    builder: (context) => PaperDialog(
      key: const ValueKey('dictationExplain'),
      title: l10n.dictationExplainTitle,
      body: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const DrawnIcon(KIcons.mic, size: 40),
        const SizedBox(width: 12),
        Expanded(child: Text(l10n.dictationExplainBody)),
      ]),
      actions: [
        ActionSpec(
          key: const ValueKey('dictationTypeInstead'),
          rank: ActionRank.secondary,
          label: l10n.dictationTypeInstead,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        ActionSpec(
          key: const ValueKey('dictationAskGrownUp'),
          label: l10n.dictationExplainAllow,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  return ask ?? false;
}

Future<void> _explainNone(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showPaperDialog<void>(
    context,
    builder: (context) => PaperDialog(
      key: const ValueKey('dictationNone'),
      title: l10n.dictationNoneTitle,
      body: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const DrawnIcon(KIcons.micOff, size: 40),
        const SizedBox(width: 12),
        Expanded(child: Text(l10n.dictationNoneBody)),
      ]),
      actions: [
        ActionSpec(
          key: const ValueKey('dictationNoneOk'),
          label: l10n.ok,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}
