// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/dictation.dart';
import 'dictation_providers.dart';

/// The parent's dictation setting on the settings hub's "Sound and speech" page (ADR-0024; plan
/// screen-hints): the switch "Allow the device's speech recognition" (off by default; "May send
/// the voice to Apple or Google") and, per app language, what can listen on this device. The
/// page sits behind the settings hub's parent gate, so the switch needs no gate of its own; off takes effect at the next
/// microphone tap.
class DictationSettingCard extends ConsumerStatefulWidget {
  const DictationSettingCard({super.key});

  @override
  ConsumerState<DictationSettingCard> createState() =>
      _DictationSettingCardState();
}

/// The app languages: code and the BCP 47 tag dictation listens in.
const _languages = [('de', 'de-DE'), ('en', 'en-US')];

class _DictationSettingCardState extends ConsumerState<DictationSettingCard> {
  bool? _allowed;
  final Map<String, DictationAvailability> _availability = {};

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    // Both read before the first await: `ref` may not be used once the card is gone.
    final preferences = ref.read(dictationPreferencesProvider);
    final dictation = ref.read(dictationProvider);
    final allowed = await preferences.allowDeviceService();
    final availability = {
      for (final (code, tag) in _languages)
        code: await dictation.availability(tag),
    };
    if (!mounted) return;
    setState(() {
      _allowed = allowed;
      _availability.addAll(availability);
    });
  }

  Future<void> _set(bool allowed) async {
    final preferences = ref.read(dictationPreferencesProvider);
    setState(() => _allowed = allowed);
    try {
      await preferences.setAllowDeviceService(allowed);
    } on Object {
      if (mounted) setState(() => _allowed = !allowed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final allowed = _allowed;
    final appLanguage = Localizations.localeOf(context).languageCode;
    final languages = [
      ..._languages.where((l) => l.$1 == appLanguage),
      ..._languages.where((l) => l.$1 != appLanguage),
    ];
    return Card(
      key: const ValueKey('dictationSetting'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Icon(Icons.mic, size: 32, color: theme.colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(l10n.dictationSettingTitle,
                        style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
            ),
            SwitchListTile(
              key: const ValueKey('dictationAllowDeviceService'),
              minTileHeight: 72,
              title: Text(l10n.dictationAllowDeviceService),
              subtitle: Text(l10n.dictationAllowDeviceServiceHint),
              value: allowed ?? false,
              onChanged:
                  allowed == null ? null : (value) => unawaited(_set(value)),
            ),
            for (final (code, _) in languages)
              if (_availability[code] case final availability?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      Icon(
                          switch (availability) {
                            DictationAvailability.onDevice =>
                              Icons.check_circle_outline,
                            DictationAvailability.deviceService =>
                              Icons.cloud_outlined,
                            DictationAvailability.none => Icons.mic_off,
                          },
                          size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _status(
                              l10n, availability, _languageName(l10n, code)),
                          key: ValueKey('dictationStatus-$code'),
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  static String _languageName(AppLocalizations l10n, String code) =>
      code == 'de'
          ? l10n.dictationLanguageGerman
          : l10n.dictationLanguageEnglish;

  static String _status(AppLocalizations l10n,
          DictationAvailability availability, String language) =>
      switch (availability) {
        DictationAvailability.onDevice =>
          l10n.dictationStatusOnDevice(language),
        DictationAvailability.deviceService =>
          l10n.dictationStatusDeviceService(language),
        DictationAvailability.none => l10n.dictationStatusNone(language),
      };
}
