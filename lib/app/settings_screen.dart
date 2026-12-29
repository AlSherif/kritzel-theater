// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../features/ai_access/ai_access.dart';
import '../features/stories/stories.dart' show AiWishesScreen;
import '../features/theater/theater.dart';
import '../features/themes/themes.dart' show lookChoiceProvider;
import 'about_screen.dart';
import 'app_language.dart';
import 'developer/developer_build.dart';
import 'developer/developer_screen.dart';
import 'look_offer.dart';
import 'look_settings_screen.dart';
import 'sound_and_speech_screen.dart';

/// The settings hub (behind the parent gate of the start screen's settings button): the app's
/// language on top (no gate of its own: the hub is gated), "Look" (`themes`' section on
/// [LookSettingsScreen], plan look-setting), the stage settings (theater), "Sound
/// and speech" (`audio`'s voices, dictation and spoken hints, composed here), the AI settings
/// (OpenRouter connection and models), "What the AI asked for" (`stories`' [AiWishesScreen]) and
/// "About and legal" ([AboutScreen]: the Impressum, privacy, the allowance terms, support, the
/// source code and the licences page with the own voices' credits, ADR-0021; plan
/// privacy-and-store-texts); in a developer build only
/// (`KRITZEL_DEV`, ADR-0029) also "Developer" with "Load test stories".
///
/// The look and the story audience are two settings (ADR-0031); the hub offers the partner of
/// the one a parent just changed, once they are back here (`look_offer.dart`): after "Look"
/// the matching story audience, after the AI settings the matching look. One sheet at a time,
/// each offer once.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  /// The story audience a parent changed to while the hub was open, until its look was
  /// offered.
  AiAudience? _changedTo;

  /// What it was before the first change since the last offer.
  AiAudience? _changedFrom;
  var _offering = false;

  /// Offers the look for the changed audience once the hub is the screen on top (a sheet in
  /// the middle of the AI settings would cover what the parent is doing there).
  Future<void> _offerLook() async {
    if (_offering || !mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final audience = _changedTo, from = _changedFrom;
    if (audience == null) return;
    _changedTo = null;
    _changedFrom = null;
    // tried one and went back to what it was: nothing changed, nothing to offer
    if (audience == from) return;
    _offering = true;
    try {
      await offerLookForAudience(context, ref, audience);
    } finally {
      _offering = false;
    }
  }

  /// Opens a settings screen and, once it is left, makes the offer its change calls for.
  Future<void> _open(Widget Function() screen) async {
    final look = ref.read(lookChoiceProvider).preset;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen()));
    if (!mounted) return;
    if (ref.read(lookChoiceProvider).preset != look && !_offering) {
      _offering = true;
      try {
        await offerAudienceForLook(context, ref, behindParentGate: true);
      } finally {
        _offering = false;
      }
    }
    await _offerLook();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    // a changed story audience (not its first reading) is remembered until its look was
    // offered; a change that is stored only after the AI settings were left is offered then
    ref.listen(currentAudienceProvider, (before, now) {
      final from = before?.value?.chosen, to = now.value?.chosen;
      if (from == null || to == null || from == to) return;
      _changedFrom ??= from;
      _changedTo = to;
      _offerLook();
    });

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
            onTap: () => _open(screen),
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
                      'settingsLook',
                      Icons.palette_outlined,
                      l10n.settingsLook,
                      l10n.settingsLookHint,
                      () => const LookSettingsScreen()),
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
                  entry('settingsAbout', Icons.info_outline, l10n.settingsAbout,
                      l10n.settingsAboutHint, () => const AboutScreen()),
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
