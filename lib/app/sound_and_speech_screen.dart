// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../features/audio/audio.dart'
    show DictationSettingCard, HintSettingCard, VoiceSettingsSection;

/// "Sound and speech" in the settings hub (plan screen-hints, Decision 7; review D2): the
/// composition root puts `audio`'s settings on one page, so no part of `audio` hosts another's:
/// the voices (tempo, voice per language, Personal Voice; part `voices`), speaking instead of
/// typing (part `dictation`) and the spoken hints (part `hints`). Behind the hub's parent gate.
class SoundAndSpeechScreen extends StatelessWidget {
  const SoundAndSpeechScreen({super.key, this.voices});

  /// The voices section; null = this device's ([VoiceSettingsSection], tests pass one with fakes).
  final Widget? voices;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsSoundAndSpeech)),
      body: SafeArea(
        // A column, not a lazy list: a few dozen voices at most.
        child: SingleChildScrollView(
          key: const ValueKey('voiceSettingsScroll'),
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  voices ?? const VoiceSettingsSection(),
                  const SizedBox(height: 24),
                  const DictationSettingCard(),
                  const SizedBox(height: 16),
                  const HintSettingCard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
