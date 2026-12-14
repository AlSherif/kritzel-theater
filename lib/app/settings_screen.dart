// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../features/ai_access/ai_access.dart';
import '../features/theater/theater.dart';

/// The settings hub (behind the parent gate of the start screen's settings button): the theater
/// settings (stage and voices) and the AI settings (OpenRouter connection and models).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                  entry(
                      'settingsTheater',
                      Icons.theater_comedy,
                      l10n.settingsTheater,
                      l10n.settingsTheaterHint,
                      () => const VoiceSettingsScreen()),
                  const SizedBox(height: 12),
                  entry('settingsAi', Icons.auto_awesome, l10n.settingsAi,
                      l10n.settingsAiHint, () => const AiSettingsScreen()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
