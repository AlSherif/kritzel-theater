// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../features/ai_access/ai_access.dart';
import '../features/stories/stories.dart' show AiWishesScreen;
import '../features/theater/theater.dart';
import 'app_language.dart';
import 'developer/developer_build.dart';
import 'developer/developer_screen.dart';
import 'sound_and_speech_screen.dart';

/// The settings hub (behind the parent gate of the start screen's settings button): the app's
/// language on top (no gate of its own: the hub is gated), the stage settings (theater), "Sound
/// and speech" (`audio`'s voices, dictation and spoken hints, composed here), the AI settings
/// (OpenRouter connection and models), "What the AI asked for" (`stories`' [AiWishesScreen]) and
/// the licences page (with the own voices' credits, ADR-0021); in a developer build only
/// (`KRITZEL_DEV`, ADR-0029) also "Developer" with "Load test stories".
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    Widget entry(String key, IconData icon, String title, String hint,
            Widget Function() screen) =>
        Card(
          child: ListTile(
            key: ValueKey(key),
            minTileHeight: 88,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            leading: Icon(icon, size: 40),
            title: Text(title, style: textTheme.titleLarge),
            subtitle: Text(hint),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => screen())),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _LanguageChoice(
                    language: ref.watch(appLanguageProvider),
                    onChanged: (language) => ref
                        .read(appLanguageProvider.notifier)
                        .choose(language)
                        .catchError((Object error) {
                      FlutterError.reportError(FlutterErrorDetails(
                        exception: error,
                        library: 'app',
                        context: ErrorDescription('while saving the language'),
                      ));
                    }),
                  ),
                  const SizedBox(height: 12),
                  entry(
                      'settingsStage',
                      Icons.theater_comedy,
                      l10n.settingsStage,
                      l10n.settingsStageHint,
                      () => const StageSettingsScreen()),
                  const SizedBox(height: 12),
                  entry(
                      'settingsSoundAndSpeech',
                      Icons.record_voice_over,
                      l10n.settingsSoundAndSpeech,
                      l10n.settingsSoundAndSpeechHint,
                      () => const SoundAndSpeechScreen()),
                  const SizedBox(height: 12),
                  entry('settingsAi', Icons.auto_awesome, l10n.settingsAi,
                      l10n.settingsAiHint, () => const AiSettingsScreen()),
                  const SizedBox(height: 12),
                  entry(
                      'settingsAiWishes',
                      Icons.lightbulb_outline,
                      l10n.settingsAiWishes,
                      l10n.settingsAiWishesHint,
                      () => const AiWishesScreen()),
                  if (kritzelDev) const DeveloperEntry(),
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      key: const ValueKey('settingsLicences'),
                      minTileHeight: 88,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 8),
                      leading: const Icon(Icons.description_outlined, size: 40),
                      title: Text(l10n.settingsLicences,
                          style: textTheme.titleLarge),
                      subtitle: Text(l10n.settingsLicencesHint),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showLicensePage(
                          context: context, applicationName: l10n.appTitle),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app's language: like the device, German or English, as big segments.
class _LanguageChoice extends StatelessWidget {
  const _LanguageChoice({required this.language, required this.onChanged});

  final AppLanguage language;
  final ValueChanged<AppLanguage> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Card(
      key: const ValueKey('settingsLanguage'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.language, size: 40),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.settingsLanguage, style: textTheme.titleLarge),
                      Text(l10n.settingsLanguageHint),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<AppLanguage>(
              key: const ValueKey('appLanguage'),
              segments: [
                for (final (value, label) in [
                  (AppLanguage.device, l10n.settingsLanguageDevice),
                  (AppLanguage.de, l10n.settingsLanguageGerman),
                  (AppLanguage.en, l10n.settingsLanguageEnglish),
                ])
                  ButtonSegment(
                    value: value,
                    label:
                        Text(label, key: ValueKey('appLanguage-${value.name}')),
                  ),
              ],
              selected: {language},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => onChanged(selection.single),
              style: SegmentedButton.styleFrom(
                minimumSize: const Size(0, 56),
                textStyle: textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
